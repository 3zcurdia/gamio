defmodule Gamio.Commands.AnalyzeTest do
  use ExUnit.Case, async: true

  alias Gamio.Interface.CLI
  alias Gamio.Store.SQLite.Writer
  alias Gamio.Test.{CollectHelpers, ElixirProject, Exploration, HistoryData, Sandbox}

  defp seed do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "facts.db")
    :ok = Exploration.seed(db)
    {dir, db}
  end

  defp call(db, dir, args, extra \\ %{}) do
    Gamio.API.run("analyze", args, Map.merge(%{"cwd" => dir, "db" => db}, extra))
  end

  defp snapshot(db, dir), do: {File.read!(db), dir |> File.ls!() |> Enum.sort()}

  defp seed_go(db) do
    lines = File.read!("test/fixtures/facts/go_v1.jsonl") |> String.split("\n")
    {:ok, file} = Gamio.Facts.parse(lines)

    {:ok, %{run_id: 1}} =
      Writer.write_run(
        db,
        %{
          root: "/tmp/gamio-go-root",
          git_sha: "abc123",
          started_at: "2026-12-21T10:00:00Z",
          finished_at: "2026-12-21T10:00:01Z"
        },
        [file]
      )

    :ok
  end

  test "collect then analyze coupling.cycles succeeds on a generated app and an umbrella without Gamio" do
    for kind <- [:single, :umbrella] do
      root = Sandbox.git_repo()
      on_exit(fn -> File.rm_rf!(root) end)

      case kind do
        :single -> ElixirProject.single_project(root)
        :umbrella -> ElixirProject.umbrella_project(root)
      end

      ElixirProject.track(root)
      refute File.read!(Path.join(root, "mix.exs")) =~ "gamio"
      db = Path.join(root, ".gamio/facts.db")

      {collect_json, collect_status} = CLI.run(["collect", "--root", root, "--db", db])
      assert collect_status == 0

      assert %{"ok" => true, "data" => %{"run_id" => 1}} = Jason.decode!(collect_json)

      {json, status} = CLI.run(["analyze", "coupling.cycles", "--format", "json", "--db", db])

      assert status == 0

      assert %{
               "ok" => true,
               "data" => %{
                 "run_id" => 1,
                 "analysis" => "coupling.cycles",
                 "findings" => findings
               }
             } = Jason.decode!(json)

      assert is_list(findings)
    end
  end

  test "modules that only alias each other are no cycle, and real references are one" do
    root = CollectHelpers.generated(:single_project, false)

    write = fn name, other, body ->
      File.write!(Path.join(root, "lib/sample_app/#{String.downcase(name)}.ex"), """
      defmodule SampleApp.#{name} do
        alias SampleApp.#{other}, warn: false
        def other, do: #{body}
      end
      """)
    end

    subjects = fn ->
      :ok = CollectHelpers.track(root)
      assert {:ok, _collected} = CollectHelpers.call(root)
      opts = %{"cwd" => root}
      assert {:ok, %{data: data}} = Gamio.API.run("analyze", ["coupling.cycles"], opts)
      Enum.map(data["findings"], & &1["subject"])
    end

    write.("Left", "Right", ":none")
    write.("Right", "Left", ":none")
    assert subjects.() == []

    write.("Left", "Right", "[Right]")
    write.("Right", "Left", "[Left]")
    assert subjects.() == ["SampleApp.Left, SampleApp.Right"]
  end

  test "umbrella fixture coupling.cycles matches the golden file" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)
    ElixirProject.umbrella_project(root)
    ElixirProject.track(root)
    db = Path.join(root, ".gamio/facts.db")
    assert {:ok, _collect} = Gamio.API.run("collect", [], %{"cwd" => root})

    {json, status} =
      CLI.run(["analyze", "coupling.cycles", "--format", "json", "--db", db, "--run", "1"])

    assert status == 0
    assert Jason.decode!(json) == Exploration.golden("analyze_coupling_cycles")
  end

  test "coupling.cycles returns cycle findings with evidence on the exploration store" do
    {dir, db} = seed()

    assert {:ok, %{data: data, warnings: []}} =
             call(db, dir, ["coupling.cycles"], %{"run" => "1"})

    assert data["run_id"] == 1
    assert data["analysis"] == "coupling.cycles"

    assert data["findings"] == [
             %{
               "id" => "coupling.cycles:Shop.Accounts,Shop.Billing,Shop.Inventory",
               "severity" => "medium",
               "title" => "Dependency cycle",
               "subject" => "Shop.Accounts, Shop.Billing, Shop.Inventory",
               "metrics" => %{
                 "size" => 3,
                 "members" => ["Shop.Accounts", "Shop.Billing", "Shop.Inventory"],
                 "layering" => ["Shop.Accounts", "Shop.Inventory", "Shop.Billing"],
                 "break_edges" => [
                   %{
                     "from" => "Shop.Accounts",
                     "to" => "Shop.Billing",
                     "kind" => "remote_call",
                     "file" => "lib/shop/accounts.ex",
                     "line" => 7
                   }
                 ],
                 "break_edges_total" => 1,
                 "evidence_total" => 4
               },
               "evidence" => [
                 %{"file" => "lib/shop/accounts.ex", "line" => 7},
                 %{"file" => "lib/shop/billing.ex", "line" => 1},
                 %{"file" => "lib/shop/billing.ex", "line" => 6},
                 %{"file" => "lib/shop/inventory.ex", "line" => 5}
               ],
               "rationale" =>
                 "These 3 modules form a cycle. Suggested layering (dependencies first): Shop.Accounts, Shop.Inventory, Shop.Billing. Removing the 1 reference(s) in break_edges, each from an earlier module to a later one, breaks the cycle."
             }
           ]

    assert data["total"] == 1
    assert data["truncated"] == false
  end

  test "an unknown analysis id names the id and the valid analyses" do
    {dir, db} = seed()

    assert call(db, dir, ["nope"]) ==
             {:error,
              ~s{Unknown analysis "nope". Valid analyses: boundaries.cross_app, boundaries.namespace_leaks, complexity.hotspots, coupling.compile_time_chains, coupling.cycles, coupling.hubs, data.ecto_graph, history.bug_clusters, history.bus_factor, history.churn_hotspots, history.firefighting, history.momentum, hygiene.dead_candidates, hygiene.undocumented_public, risk.untested_complexity, size.largest_modules.}}
  end

  test "success answers contain only run_id, analysis and findings with the seven fields" do
    {dir, db} = seed()

    assert {:ok, %{data: data, warnings: []}} =
             call(db, dir, ["size.largest_modules"], %{"run" => "1"})

    assert Enum.sort(Map.keys(data)) == ["analysis", "findings", "run_id", "total", "truncated"]
    assert data["total"] == 4
    assert data["truncated"] == false
    assert data["findings"] != []

    for finding <- data["findings"] do
      assert Enum.sort(Map.keys(finding)) ==
               ["evidence", "id", "metrics", "rationale", "severity", "subject", "title"]

      assert is_integer(finding["metrics"]["evidence_total"])
    end
  end

  test "the limit parameter caps findings and reports total and truncated" do
    {dir, db} = seed()

    assert {:ok, %{data: data}} =
             call(db, dir, ["size.largest_modules"], %{"run" => "1", "params" => ~s({"limit":1})})

    assert Enum.map(data["findings"], & &1["subject"]) == ["Shop.Accounts"]
    assert data["total"] == 4
    assert data["truncated"] == true
  end

  test "input errors name the offending option, parameter, format or group" do
    {dir, db} = seed()

    assert call(db, dir, []) ==
             {:error, ~s{Command "analyze" takes one argument: the analysis id.}}

    assert call(db, dir, ["a", "b"]) ==
             {:error, ~s{Command "analyze" takes one argument: the analysis id.}}

    assert call(db, dir, ["coupling.cycles"], %{"format" => "xml"}) ==
             {:error, "Option --format expects json, md or table."}

    assert call(db, dir, ["coupling.cycles"], %{"params" => "{bad"}) ==
             {:error, "Option --params needs a JSON object."}

    assert call(db, dir, ["coupling.cycles"], %{"params" => "[]"}) ==
             {:error, "Option --params needs a JSON object."}

    assert call(db, dir, ["size.largest_modules"], %{"params" => ~s({"nope":1})}) ==
             {:error,
              ~s{Unknown parameter "nope" for analysis "size.largest_modules". Valid parameters: scope, limit.}}

    assert call(db, dir, ["size.largest_modules"], %{"params" => ~s({"limit":0})}) ==
             {:error,
              ~s{Analysis "size.largest_modules" parameter "limit" needs a positive integer no larger than 1000.}}

    assert call(db, dir, ["boundaries.cross_app"], %{"params" => ~s({"allowed":{"bogus":[]}})}) ==
             {:error,
              ~s{Analysis "boundaries.cross_app" parameter "allowed" names unknown group "bogus". Known groups: dep, shop.}}

    assert call(db, dir, ["size.largest_modules"], %{"bogus" => "1"}) ==
             {:error,
              ~s{Unknown option --bogus for command "analyze". Valid options: db, format, include-tests, params, run.}}
  end

  test "a language-specific analysis fails on a run of another language naming its languages" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "go.db")
    :ok = seed_go(db)

    assert call(db, dir, ["coupling.compile_time_chains"], %{"run" => "1"}) ==
             {:error,
              ~s{Analysis "coupling.compile_time_chains" supports languages: elixir; the run has languages: go.}}

    assert call(db, dir, ["boundaries.namespace_leaks"], %{"run" => "1"}) ==
             {:error,
              ~s{Analysis "boundaries.namespace_leaks" supports languages: elixir; the run has languages: go.}}

    assert {:ok, %{data: cycles}} = call(db, dir, ["coupling.cycles"], %{"run" => "1"})
    assert cycles["findings"] == []

    assert {:ok, %{data: size}} = call(db, dir, ["size.largest_modules"], %{"run" => "1"})
    assert Enum.map(size["findings"], & &1["subject"]) == ["example.com/shop/cart"]
  end

  test "analyze reads the newest run, honors --run and reports run errors" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "facts.db")
    :ok = Exploration.seed(db)
    :ok = Exploration.seed_minimal(db)

    assert {:ok, %{data: newest}} = call(db, dir, ["size.largest_modules"])
    assert newest["run_id"] == 2
    assert Enum.map(newest["findings"], & &1["subject"]) == ["Solo.Mod"]

    assert {:ok, %{data: older}} =
             call(db, dir, ["size.largest_modules"], %{"run" => "1"})

    assert older["run_id"] == 1

    assert call(db, dir, ["size.largest_modules"], %{"run" => "9"}) ==
             {:error, "The store at #{db} has no run 9. Run gamio runs to list them."}

    empty = Path.join(dir, "empty.db")
    File.touch!(empty)

    assert call(empty, dir, ["size.largest_modules"]) ==
             {:error, "No runs in the store at #{empty}. Run gamio collect first."}
  end

  test "the imported-data analyses fail with missing-data messages on the exploration run" do
    {dir, db} = seed()

    assert call(db, dir, ["risk.untested_complexity"], %{"run" => "1"}) ==
             {:error, "This run has no coverage data. Run gamio collect with --coverage PATH."}

    assert call(db, dir, ["data.ecto_graph"], %{"run" => "1"}) ==
             {:error,
              "This run has no Ecto association data. Run gamio collect with --phases ecto."}
  end

  test "risk.untested_complexity runs on the imports fixture" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "facts.db")
    :ok = Exploration.seed_imports(db)

    assert {:ok, %{data: data, warnings: []}} =
             call(db, dir, ["risk.untested_complexity"], %{"run" => "1"})

    assert data["run_id"] == 1
    assert data["analysis"] == "risk.untested_complexity"

    assert Enum.map(data["findings"], & &1["subject"]) == [
             "Shop.Accounts.create_user/1",
             "Shop.Billing.charge/2"
           ]
  end

  test "data.ecto_graph returns the association graph" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "facts.db")
    :ok = Exploration.seed_imports(db)

    assert {:ok, %{data: data, warnings: []}} =
             call(db, dir, ["data.ecto_graph"], %{"run" => "1"})

    assert data["findings"] == [
             %{
               "id" => "data.ecto_graph",
               "severity" => "low",
               "title" => "Ecto association graph",
               "subject" => "Ecto schema graph",
               "metrics" => %{
                 "nodes" => ["Shop.Comment", "Shop.Post"],
                 "nodes_total" => 2,
                 "edges_total" => 1,
                 "edges" => [
                   %{
                     "from_unit" => "Shop.Post",
                     "to_unit" => "Shop.Comment",
                     "kind" => "association",
                     "name" => nil,
                     "file" => "lib/shop/post.ex",
                     "line" => 6
                   }
                 ],
                 "evidence_total" => 1
               },
               "evidence" => [%{"file" => "lib/shop/post.ex", "line" => 6}],
               "rationale" =>
                 "2 Ecto schema modules with 1 associations between them; 0 schemas have none."
             }
           ]
  end

  test "analyze --format md prints a Markdown findings document" do
    {_dir, db} = seed()

    {text, status} =
      CLI.run(["analyze", "coupling.cycles", "--format", "md", "--db", db, "--run", "1"])

    assert status == 0

    assert String.starts_with?(
             text,
             "# Analysis: coupling.cycles\n\n- Run: 1\n\n## Dependency cycle: Shop.Accounts, Shop.Billing, Shop.Inventory"
           )

    assert text =~ "- Severity: medium"
    assert text =~ "- Evidence: lib/shop/accounts.ex:7"
    assert {:error, _reason} = Jason.decode(text)
  end

  test "analyze --format table prints the pipe table" do
    {_dir, db} = seed()

    {text, status} =
      CLI.run(["analyze", "coupling.cycles", "--format", "table", "--db", db, "--run", "1"])

    assert status == 0
    [first, second, third | _rest] = String.split(text, "\n")
    assert first == "SEVERITY | ID | SUBJECT | TITLE | RATIONALE"
    assert second == "--- | --- | --- | --- | ---"

    assert String.starts_with?(
             third,
             "medium | coupling.cycles:Shop.Accounts,Shop.Billing,Shop.Inventory | Shop.Accounts, Shop.Billing, Shop.Inventory | Dependency cycle | These 3 modules form a cycle."
           )

    assert {:error, _reason} = Jason.decode(text)
  end

  test "analyze md and table keep errors JSON" do
    {dir, db} = seed()

    expected =
      {:error,
       ~s{Unknown analysis "nope". Valid analyses: boundaries.cross_app, boundaries.namespace_leaks, complexity.hotspots, coupling.compile_time_chains, coupling.cycles, coupling.hubs, data.ecto_graph, history.bug_clusters, history.bus_factor, history.churn_hotspots, history.firefighting, history.momentum, hygiene.dead_candidates, hygiene.undocumented_public, risk.untested_complexity, size.largest_modules.}}

    assert call(db, dir, ["nope"], %{"format" => "md"}) == expected

    {json, status} =
      CLI.run(["analyze", "nope", "--format", "md", "--db", db, "--run", "1"])

    assert status == 1
    assert Jason.decode!(json) == %{"ok" => false, "error" => elem(expected, 1)}
  end

  test "analyze leaves the store unchanged" do
    {dir, db} = seed()
    before = snapshot(db, dir)
    assert {:ok, _result} = call(db, dir, ["coupling.cycles"], %{"run" => "1"})
    assert snapshot(db, dir) == before
  end

  test "history analyses fail with a missing-history message on a run without history" do
    {dir, db} = seed()

    for id <- [
          "history.bug_clusters",
          "history.bus_factor",
          "history.churn_hotspots",
          "history.firefighting",
          "history.momentum"
        ] do
      assert call(db, dir, [id], %{"run" => "1"}) ==
               {:error,
                ~s{Analysis "#{id}" needs git history, but the run has none. Run gamio collect in a git repository.}}
    end
  end

  test "analyze runs a history analysis on a stored history run" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "history.db")

    attrs = %{
      root: "/tmp/gamio-exploration-root",
      git_sha: "abc123",
      started_at: "2026-12-22T10:00:00Z",
      finished_at: "2026-12-22T10:00:01Z",
      history: HistoryData.sample()
    }

    assert {:ok, %{run_id: 1}} = Writer.write_run(db, attrs, [Exploration.facts()])

    before = {File.read!(db), dir |> File.ls!() |> Enum.sort()}

    assert {:ok, %{data: data, warnings: []}} =
             call(db, dir, ["history.churn_hotspots"], %{"run" => "1"})

    assert data["analysis"] == "history.churn_hotspots"
    assert hd(data["findings"])["id"] == "history.churn_hotspots:read_first"
    assert Enum.at(data["findings"], 1)["subject"] == "lib/b.ex"
    assert data["total"] == 5
    assert data["truncated"] == false

    assert {:ok, %{data: limited}} =
             call(db, dir, ["history.churn_hotspots"], %{
               "run" => "1",
               "params" => ~s({"limit":2})
             })

    assert Enum.map(limited["findings"], & &1["subject"]) == ["Read first", "lib/b.ex"]
    assert limited["total"] == 5
    assert limited["truncated"] == true
    assert {File.read!(db), dir |> File.ls!() |> Enum.sort()} == before
  end
end
