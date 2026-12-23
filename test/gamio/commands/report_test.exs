defmodule Gamio.Commands.ReportTest do
  use ExUnit.Case, async: true

  alias Gamio.Commands.Options
  alias Gamio.Commands.Report
  alias Gamio.Interface.CLI
  alias Gamio.Test.{AnalysisData, Exploration, Sandbox}

  defp seed do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "facts.db")
    :ok = Exploration.seed_imports(db)
    {dir, db}
  end

  defp call(db, dir, args, extra \\ %{}) do
    Gamio.API.run("report", args, Map.merge(%{"cwd" => dir, "db" => db, "run" => "1"}, extra))
  end

  defp snapshot(db, dir), do: {File.read!(db), dir |> File.ls!() |> Enum.sort()}

  defp golden_markdown do
    "test/golden/report_boundaries.md" |> File.read!() |> String.trim_trailing("\n")
  end

  test "report answers JSON by default with the whole Markdown document" do
    {_dir, db} = seed()

    {json, status} = CLI.run(["report", "--profile", "boundaries", "--db", db, "--run", "1"])

    assert status == 0

    assert Jason.decode!(json) == %{
             "ok" => true,
             "data" => %{
               "run_id" => 1,
               "profile" => "boundaries",
               "markdown" => golden_markdown()
             }
           }
  end

  test "report --format md prints the raw Markdown" do
    {_dir, db} = seed()

    {text, status} =
      CLI.run(["report", "--profile", "boundaries", "--format", "md", "--db", db, "--run", "1"])

    assert status == 0
    assert text <> "\n" == File.read!("test/golden/report_boundaries.md")
    assert {:error, _reason} = Jason.decode(text)
  end

  test "report risk renders the untested-complexity section" do
    {dir, db} = seed()

    assert {:ok, %{text: text}} = call(db, dir, [], %{"profile" => "risk", "format" => "md"})

    headings = [
      "## risk.untested_complexity",
      "## complexity.hotspots",
      "## coupling.hubs",
      "## hygiene.undocumented_public",
      "## hygiene.dead_candidates"
    ]

    positions = Enum.map(headings, fn heading -> :binary.match(text, heading) end)
    assert positions == Enum.sort(positions)
    assert Enum.all?(positions, &(&1 != :nomatch))

    expected = """
    ## risk.untested_complexity

    Question: Which code is complex and poorly covered?

    ### Complex function with poor coverage: Shop.Accounts.create_user/1

    - Severity: medium
    - ID: risk.untested_complexity:Shop.Accounts.create_user/1
    - Metrics: complexity=8, covered_lines=2, evidence_total=1, relevant_lines=8, risk_score=48, uncovered_lines=6
    - Evidence: lib/shop/accounts.ex:4
    - Rationale: Cyclomatic complexity 8; 2 of 8 lines covered (6 uncovered); risk score 48.

    ### Complex function with poor coverage: Shop.Billing.charge/2

    - Severity: low
    - ID: risk.untested_complexity:Shop.Billing.charge/2
    - Metrics: complexity=6, covered_lines=5, evidence_total=1, relevant_lines=8, risk_score=18, uncovered_lines=3
    - Evidence: lib/shop/billing.ex:3
    - Rationale: Cyclomatic complexity 6; 5 of 8 lines covered (3 uncovered); risk score 18.

    ## complexity.hotspots
    """

    assert text =~ String.trim_trailing(expected, "\n")
  end

  test "report overview draws the Ecto graph and ends with its section" do
    {dir, db} = seed()

    assert {:ok, %{text: text}} = call(db, dir, [], %{"profile" => "overview", "format" => "md"})

    ecto_block = """
    ## Ecto association graph

    ```mermaid
    flowchart LR
      n0["Shop.Comment"]
      n1["Shop.Post"]
      n1 -->|association| n0
    ```
    """

    assert text =~ String.trim_trailing(ecto_block, "\n")

    ending = """
    ## data.ecto_graph

    Question: How are Ecto schemas associated?

    ### Ecto association graph: Ecto schema graph

    - Severity: low
    - ID: data.ecto_graph
    - Metrics: edges=[{file=lib/shop/post.ex, from_unit=Shop.Post, kind=association, line=6, name=null, to_unit=Shop.Comment}], edges_total=1, evidence_total=1, nodes=[Shop.Comment, Shop.Post], nodes_total=2
    - Evidence: lib/shop/post.ex:6
    - Rationale: 2 Ecto schema modules with 1 associations between them; 0 schemas have none.
    """

    assert String.ends_with?(text, String.trim_trailing(ending, "\n"))
  end

  test "sections/3 runs the profile analyses in fixed order and caps each at its default limit" do
    data = AnalysisData.sample_with_imports()

    overview = Report.sections("overview", nil, data)

    assert Enum.map(overview, & &1["id"]) == [
             "size.largest_modules",
             "complexity.hotspots",
             "coupling.hubs",
             "coupling.cycles",
             "coupling.compile_time_chains",
             "data.ecto_graph"
           ]

    assert Enum.all?(overview, &(&1["status"] == "ok"))

    for section <- overview do
      assert length(section["findings"]) <= 100
      assert section["total"] >= length(section["findings"])
    end

    boundaries = Report.sections("boundaries", nil, data)

    assert Enum.map(boundaries, & &1["id"]) == [
             "boundaries.cross_app",
             "boundaries.namespace_leaks",
             "coupling.cycles"
           ]

    risk = Report.sections("risk", nil, data)

    assert Enum.map(risk, & &1["id"]) == [
             "risk.untested_complexity",
             "complexity.hotspots",
             "coupling.hubs",
             "hygiene.undocumented_public",
             "hygiene.dead_candidates"
           ]
  end

  test "report applies scope and repeating it is deterministic" do
    {dir, db} = seed()
    extra = %{"profile" => "overview", "format" => "md", "scope" => "Shop.Accounts"}

    assert {:ok, %{text: first}} = call(db, dir, [], extra)
    assert first =~ "- Scope: Shop.Accounts"
    refute first =~ ~s{Shop.Billing"]}

    assert {:ok, %{text: second}} = call(db, dir, [], extra)
    assert second == first
  end

  test "missing imported data renders a not-collected note" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "facts.db")
    :ok = Exploration.seed(db)

    {risk_text, risk_status} =
      CLI.run(["report", "--profile", "risk", "--format", "md", "--db", db, "--run", "1"])

    assert risk_status == 0

    assert risk_text =~
             "Not collected: This run has no coverage data. Run gamio collect with --coverage PATH.\n\n## complexity.hotspots"

    {overview_text, overview_status} =
      CLI.run(["report", "--profile", "overview", "--format", "md", "--db", db, "--run", "1"])

    assert overview_status == 0

    assert overview_text =~
             "Not collected: This run has no Ecto association data. Run gamio collect with --phases ecto."

    refute overview_text =~ "## Ecto association graph"
  end

  test "invalid input returns the standard errors" do
    {dir, db} = seed()
    before = snapshot(db, dir)

    assert call(db, dir, []) ==
             {:error, "Option --profile is required; choose overview, boundaries or risk."}

    assert call(db, dir, [], %{"profile" => "nope"}) ==
             {:error, ~s{Option --profile must be overview, boundaries or risk, got "nope".}}

    assert call(db, dir, [], %{"profile" => "risk", "format" => "html"}) ==
             {:error, "Option --format expects json or md."}

    assert call(db, dir, ["extra"], %{"profile" => "risk"}) ==
             {:error, ~s{Command "report" takes no arguments.}}

    assert call(db, dir, [], %{"profile" => "risk", "scope" => ""}) ==
             {:error, "Option --scope needs a non-empty string."}

    assert call(db, dir, [], %{"profile" => "risk", "bogus" => "1"}) ==
             Options.validate(%{"bogus" => "1"}, "report", [
               "profile",
               "scope",
               "format",
               "image-format",
               "images",
               "include-tests",
               "run",
               "db"
             ])

    assert call(db, dir, [], %{"profile" => "risk", "run" => "9"}) ==
             {:error, "The store at #{db} has no run 9. Run gamio runs to list them."}

    missing = Path.join(dir, "missing.db")

    assert Gamio.API.run("report", [], %{"cwd" => dir, "db" => missing, "profile" => "risk"}) ==
             {:error, "No store at #{missing}. Run gamio collect first."}

    assert snapshot(db, dir) == before
  end

  test "report leaves the store unchanged and writes nothing" do
    {dir, db} = seed()
    before = snapshot(db, dir)

    assert {:ok, _result} = call(db, dir, [], %{"profile" => "overview"})
    assert {:ok, _result} = call(db, dir, [], %{"profile" => "risk", "format" => "md"})

    assert snapshot(db, dir) == before
  end
end
