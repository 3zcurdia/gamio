defmodule Gamio.Commands.DescribeTest do
  use ExUnit.Case, async: true

  alias Gamio.Interface.CLI
  alias Gamio.Test.{Exploration, Sandbox}

  defp seed do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "facts.db")
    :ok = Exploration.seed(db)
    {dir, db}
  end

  defp call(db, dir, args, extra \\ %{}) do
    Gamio.API.run("describe", args, Map.merge(%{"cwd" => dir, "db" => db}, extra))
  end

  defp snapshot(db, dir), do: {File.read!(db), dir |> File.ls!() |> Enum.sort()}

  test "plain describe lists every table, the run's edge kinds and the analysis catalog" do
    {dir, db} = seed()
    assert {:ok, %{data: data, warnings: []}} = call(db, dir, [], %{"run" => "1"})

    assert data["run_id"] == 1
    assert length(data["tables"]) == 20

    coverage = Enum.find(data["tables"], &(&1["name"] == "coverage"))
    covered = Enum.find(coverage["columns"], &(&1["name"] == "covered_lines"))
    assert covered["unit"] == "lines"

    units = Enum.find(data["tables"], &(&1["name"] == "units"))
    loc = Enum.find(units["columns"], &(&1["name"] == "loc"))
    assert loc["unit"] == "lines"
    assert loc["type"] == "INTEGER"
    assert loc["nullable"] == false
    assert is_binary(loc["meaning"])

    assert data["edge_kinds"] == [
             %{
               "language" => "elixir",
               "name" => "import",
               "compile_time" => true,
               "meaning" => "an imported module"
             },
             %{
               "language" => "elixir",
               "name" => "remote_call",
               "compile_time" => false,
               "meaning" => "a call to another module"
             }
           ]

    assert Enum.map(data["analyses"], & &1["id"]) == [
             "boundaries.cross_app",
             "boundaries.namespace_leaks",
             "complexity.hotspots",
             "coupling.compile_time_chains",
             "coupling.cycles",
             "coupling.hubs",
             "data.ecto_graph",
             "history.bug_clusters",
             "history.bus_factor",
             "history.churn_hotspots",
             "history.firefighting",
             "history.momentum",
             "hygiene.dead_candidates",
             "hygiene.undocumented_public",
             "risk.untested_complexity",
             "size.largest_modules"
           ]

    assert Enum.all?(data["analyses"], fn entry ->
             is_binary(entry["question"]) and is_list(entry["parameters"]) and
               is_list(entry["languages"])
           end)
  end

  test "describe --topic returns one section or one table" do
    {dir, db} = seed()

    assert {:ok, %{data: tables}} =
             call(db, dir, [], %{"run" => "1", "topic" => "tables"})

    assert Map.keys(tables) |> Enum.sort() == ["run_id", "tables"]
    assert length(tables["tables"]) == 20

    assert {:ok, %{data: kinds}} =
             call(db, dir, [], %{"run" => "1", "topic" => "edge_kinds"})

    assert Map.keys(kinds) |> Enum.sort() == ["edge_kinds", "run_id"]
    assert length(kinds["edge_kinds"]) == 2

    assert {:ok, %{data: analyses}} =
             call(db, dir, [], %{"run" => "1", "topic" => "analyses"})

    assert Map.keys(analyses) |> Enum.sort() == ["analyses", "run_id"]
    assert length(analyses["analyses"]) == 16

    assert {:ok, %{data: table}} =
             call(db, dir, [], %{"run" => "1", "topic" => "table:units"})

    assert Map.keys(table) |> Enum.sort() == ["run_id", "table"]
    assert table["table"]["name"] == "units"

    assert {:ok, %{data: issues_table}} =
             call(db, dir, [], %{"run" => "1", "topic" => "table:issues"})

    assert issues_table["table"]["name"] == "issues"

    assert {:ok, %{data: history_table}} =
             call(db, dir, [], %{"run" => "1", "topic" => "table:history_runs"})

    assert history_table["table"]["name"] == "history_runs"
  end

  test "an unknown topic names the valid topics" do
    {dir, db} = seed()

    assert call(db, dir, [], %{"run" => "1", "topic" => "nope"}) ==
             {:error,
              ~s{Unknown topic "nope". Valid topics: tables, edge_kinds, analyses, or table:<one of coverage, edge_kinds, edges, group_edges, groups, history_commit_files, history_commits, history_files, history_runs, issues, meta, phase_counts, phase_results, run_sources, runs, source_toolchains, symbols, unit_attributes, units, unresolved>.}}
  end

  test "describe reads the newest run by default and --run selects an older run" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "facts.db")
    :ok = Exploration.seed(db)
    :ok = Exploration.seed_minimal(db)

    assert {:ok, %{data: newest}} = call(db, dir, [])
    assert newest["run_id"] == 2

    assert {:ok, %{data: older}} = call(db, dir, [], %{"run" => "1"})
    assert older["run_id"] == 1
  end

  test "describe errors for an unknown run, a store with no runs and extra arguments" do
    {dir, db} = seed()

    assert call(db, dir, [], %{"run" => "9"}) ==
             {:error, "The store at #{db} has no run 9. Run gamio runs to list them."}

    empty = Path.join(dir, "empty.db")
    File.touch!(empty)

    assert call(empty, dir, []) ==
             {:error, "No runs in the store at #{empty}. Run gamio collect first."}

    assert call(db, dir, ["extra"], %{"run" => "1"}) ==
             {:error, ~s{Command "describe" takes no arguments.}}
  end

  test "describe matches the golden file" do
    {_dir, db} = seed()
    {json, status} = CLI.run(["describe", "--db", db, "--run", "1"])
    assert status == 0
    assert Jason.decode!(json) == Exploration.golden("describe")
  end

  test "describe leaves the store unchanged" do
    {dir, db} = seed()
    before = snapshot(db, dir)
    assert {:ok, _result} = call(db, dir, [], %{"run" => "1"})
    assert snapshot(db, dir) == before
  end
end
