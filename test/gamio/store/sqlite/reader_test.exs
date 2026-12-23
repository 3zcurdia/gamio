defmodule Gamio.Store.SQLite.ReaderTest do
  use ExUnit.Case, async: true

  alias Gamio.Store.SQLite.Reader
  alias Gamio.Store.SQLite.Writer
  alias Gamio.Test.{Exploration, HistoryData, Sandbox}

  defp parsed_file do
    "test/fixtures/facts/valid_v1.jsonl"
    |> File.read!()
    |> String.split("\n")
    |> Gamio.Facts.parse()
    |> elem(1)
  end

  defp write(db_path, files) do
    Writer.write_run(
      db_path,
      %{
        root: "/r",
        git_sha: "abc",
        started_at: "2026-12-11T10:00:00Z",
        finished_at: "2026-12-11T10:00:01Z"
      },
      files
    )
  end

  defp write_with_history(db_path, history) do
    attrs = %{
      root: "/r",
      git_sha: "abc",
      started_at: "2026-12-22T10:00:00Z",
      finished_at: "2026-12-22T10:00:01Z",
      history: history
    }

    Writer.write_run(db_path, attrs, [parsed_file()])
  end

  defp rows(db_path, sql, params) do
    {:ok, conn} = Exqlite.Sqlite3.open(db_path)
    {:ok, stmt} = Exqlite.Sqlite3.prepare(conn, sql)
    :ok = Exqlite.Sqlite3.bind(stmt, params)
    {:ok, rows} = Exqlite.Sqlite3.fetch_all(conn, stmt)
    Exqlite.Sqlite3.release(conn, stmt)
    Exqlite.Sqlite3.close(conn)

    rows
  end

  defp execute(db_path, sql) do
    {:ok, conn} = Exqlite.Sqlite3.open(db_path)
    :ok = Exqlite.Sqlite3.execute(conn, sql)
    Exqlite.Sqlite3.close(conn)
  end

  defp fresh_db do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)

    {dir, Path.join(dir, "facts.db")}
  end

  test "list_runs returns runs newest first with languages and total" do
    {_dir, db_path} = fresh_db()

    assert write(db_path, [parsed_file()]) == {:ok, %{run_id: 1}}
    assert write(db_path, [parsed_file()]) == {:ok, %{run_id: 2}}
    assert rows(db_path, "SELECT COUNT(*) FROM runs", []) == [[2]]

    assert {:ok, %{runs: runs, total: 2}} = Reader.list_runs(db_path, 20)
    assert length(runs) == 2

    [first, second] = runs

    assert first["id"] == 2
    assert first["root"] == "/r"
    assert first["git_sha"] == "abc"
    assert first["languages"] == ["elixir"]
    assert Map.has_key?(first, "started_at")
    assert Map.has_key?(first, "finished_at")

    assert second["id"] == 1
    assert second["languages"] == ["elixir"]
  end

  test "list_runs applies the limit" do
    {_dir, db_path} = fresh_db()

    write(db_path, [parsed_file()])
    write(db_path, [parsed_file()])

    assert {:ok, %{runs: runs, total: 2}} = Reader.list_runs(db_path, 1)
    assert length(runs) == 1
    assert hd(runs)["id"] == 2
  end

  test "list_runs errors when the file does not exist" do
    {dir, _db_path} = fresh_db()
    missing = Path.join(dir, "none.db")

    assert Reader.list_runs(missing, 20) ==
             {:error, ~s(No store at #{missing}. Run gamio collect first.)}
  end

  test "list_runs errors on a foreign file that is not a Gamio store" do
    {_dir, db_path} = fresh_db()
    execute(db_path, "CREATE TABLE other (x)")

    assert Reader.list_runs(db_path, 20) ==
             {:error, ~s(The file at #{db_path} is not a Gamio store.)}
  end

  test "list_runs errors on a newer schema version" do
    {_dir, db_path} = fresh_db()

    write(db_path, [parsed_file()])
    execute(db_path, "UPDATE meta SET value = '4' WHERE key = 'schema_version'")

    assert Reader.list_runs(db_path, 20) ==
             {:error,
              ~s{The store at #{db_path} uses schema version 4, newer than this Gamio supports (3).}}
  end

  test "list_runs returns an empty list for an empty store" do
    {_dir, db_path} = fresh_db()
    File.touch!(db_path)

    assert Reader.list_runs(db_path, 20) == {:ok, %{runs: [], total: 0}}
  end

  test "resolve_run returns the newest run by default and a requested run by id" do
    {_dir, db_path} = fresh_db()
    assert Exploration.seed(db_path) == :ok
    assert Exploration.seed_minimal(db_path) == :ok

    assert {:ok, newest} = Reader.resolve_run(db_path, nil)
    assert newest["id"] == 2
    assert newest["root"] == "/tmp/gamio-minimal-root"
    assert newest["git_sha"] == "def456"
    assert newest["languages"] == ["elixir"]
    assert Map.has_key?(newest, "started_at")
    assert Map.has_key?(newest, "finished_at")

    assert {:ok, older} = Reader.resolve_run(db_path, 1)
    assert older["id"] == 1
    assert older["root"] == "/tmp/gamio-exploration-root"
  end

  test "resolve_run errors when there are no runs or the id is missing" do
    {dir, _db_path} = fresh_db()
    empty = Path.join(dir, "empty.db")
    File.touch!(empty)

    assert Reader.resolve_run(empty, nil) ==
             {:error, "No runs in the store at #{empty}. Run gamio collect first."}

    {_dir2, db_path} = fresh_db()
    assert Exploration.seed(db_path) == :ok

    assert Reader.resolve_run(db_path, 9) ==
             {:error, "The store at #{db_path} has no run 9. Run gamio runs to list them."}
  end

  test "describe_run returns run languages and declared edge kinds sorted" do
    {_dir, db_path} = fresh_db()
    assert Exploration.seed(db_path) == :ok

    assert Reader.describe_run(db_path, 1) ==
             {:ok,
              %{
                "languages" => ["elixir"],
                "edge_kinds" => [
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
              }}
  end

  test "query scopes table names to the selected run and main reaches all runs" do
    {_dir, db_path} = fresh_db()
    write(db_path, [parsed_file()])
    assert Exploration.seed(db_path) == :ok

    assert {:ok, %{rows: [%{"n" => 2}], total: 1, truncated: false}} =
             Reader.query(db_path, 1, "SELECT COUNT(*) AS n FROM units", [], 100, 0)

    assert {:ok, %{rows: [%{"n" => 4}]}} =
             Reader.query(db_path, 2, "SELECT COUNT(*) AS n FROM units", [], 100, 0)

    assert {:ok, %{rows: [%{"n" => 6}]}} =
             Reader.query(db_path, 1, "SELECT COUNT(*) AS n FROM main.units", [], 100, 0)

    assert {:ok, %{rows: [%{"id" => 1}]}} =
             Reader.query(db_path, 1, "SELECT id FROM runs", [], 100, 0)
  end

  test "query paginates, counts with WITH queries and returns column-keyed rows" do
    {_dir, db_path} = fresh_db()
    assert Exploration.seed(db_path) == :ok

    assert {:ok, first} =
             Reader.query(db_path, 1, "SELECT name FROM units ORDER BY name", [], 2, 0)

    assert first.columns == ["name"]
    assert first.rows == [%{"name" => "Shop.Accounts"}, %{"name" => "Shop.Billing"}]
    assert first.total == 4
    assert first.truncated == true

    assert {:ok, second} =
             Reader.query(db_path, 1, "SELECT name FROM units ORDER BY name", [], 2, 2)

    assert second.rows == [%{"name" => "Shop.Inventory"}, %{"name" => "Shop.Ledger"}]
    assert second.total == 4
    assert second.truncated == false

    sql = "WITH u AS (SELECT name FROM units) SELECT name FROM u ORDER BY name DESC"

    assert {:ok, %{rows: [%{"name" => "Shop.Ledger"} | _], total: 4, truncated: false}} =
             Reader.query(db_path, 1, sql, [], 10, 0)
  end

  test "query rejects duplicate columns, wrong parameter counts and invalid SQL" do
    {_dir, db_path} = fresh_db()
    assert Exploration.seed(db_path) == :ok

    assert Reader.query(db_path, 1, "SELECT name AS x, kind AS x FROM units", [], 100, 0) ==
             {:error, ~s{The query returns duplicate column name "x".}}

    assert Reader.query(db_path, 1, "SELECT ? AS a, ? AS b", [1], 100, 0) ==
             {:error, "The query expects 2 parameter(s), got 1."}

    assert Reader.query(db_path, 1, "SELECT ? AS a, ? AS b", [1, 2, 3], 100, 0) ==
             {:error, "The query expects 2 parameter(s), got 3."}

    assert {:error, "The query failed: " <> _rest} =
             Reader.query(db_path, 1, "SELECT FROM units", [], 100, 0)
  end

  test "query replaces invalid UTF-8 with U+FFFD" do
    {_dir, db_path} = fresh_db()
    assert Exploration.seed(db_path) == :ok

    assert {:ok, %{rows: [%{"b" => "\uFFFD"}]}} =
             Reader.query(db_path, 1, "SELECT x'ff' AS b", [], 100, 0)
  end

  test "query leaves the store file unchanged" do
    {dir, db_path} = fresh_db()
    assert Exploration.seed(db_path) == :ok
    before = {File.read!(db_path), dir |> File.ls!() |> Enum.sort()}

    assert {:ok, _result} =
             Reader.query(db_path, 1, "SELECT name FROM units", [], 100, 0)

    assert {File.read!(db_path), dir |> File.ls!() |> Enum.sort()} == before
  end

  test "module_info returns unit facts, attributes, symbols, collapsed edges and unresolved references" do
    {_dir, db_path} = fresh_db()
    assert Exploration.seed(db_path) == :ok

    assert {:ok, dossier} =
             Reader.module_info(db_path, 1, "Shop.Accounts", %{depth: 1, language: nil})

    assert dossier["unit"] == %{
             "language" => "elixir",
             "name" => "Shop.Accounts",
             "kind" => "module",
             "group" => "shop",
             "file" => "lib/shop/accounts.ex",
             "line" => 1,
             "loc" => 20,
             "documented" => true,
             "attributes" => %{"behaviours" => ["GenServer"], "struct" => true}
           }

    assert Enum.map(dossier["symbols"], & &1["name"]) == ["create_user", "find_user", "validate"]

    assert dossier["outgoing"] == [
             %{
               "language" => "elixir",
               "kind" => "remote_call",
               "from_unit" => "Shop.Accounts",
               "to_unit" => "Shop.Billing",
               "count" => 1,
               "file" => "lib/shop/accounts.ex",
               "line" => 7
             }
           ]

    assert dossier["outgoing_total"] == 1
    assert Enum.map(dossier["incoming"], & &1["from_unit"]) == ["Shop.Billing", "Shop.Inventory"]
    assert dossier["incoming_total"] == 2

    assert [unresolved] = dossier["unresolved"]
    assert unresolved["ref"] == "Shop.Accounts.legacy/0"
    assert unresolved["reason"] == "function not found"
    assert unresolved["line"] == 18

    assert Enum.map(dossier["neighbors"], & &1["name"]) == ["Shop.Billing", "Shop.Inventory"]
    assert dossier["issues"] == []
    assert dossier["coverage"] == nil
  end

  test "module_info reconstructs nested attribute JSON" do
    {_dir, db_path} = fresh_db()
    assert Exploration.seed(db_path) == :ok

    assert {:ok, dossier} =
             Reader.module_info(db_path, 1, "Shop.Billing", %{depth: 1, language: nil})

    assert dossier["unit"]["attributes"] == %{
             "meta" => %{"owner" => "core"},
             "tags" => ["a", "b"]
           }
  end

  test "module_info errors instead of raising on a corrupt attribute value" do
    {_dir, db_path} = fresh_db()
    assert Exploration.seed(db_path) == :ok

    execute(
      db_path,
      "UPDATE unit_attributes SET value = 'not json{' WHERE unit_name = 'Shop.Accounts'"
    )

    assert Reader.module_info(db_path, 1, "Shop.Accounts", %{depth: 1, language: nil}) ==
             {:error,
              "The store holds an invalid unit attribute value. Run gamio collect to rebuild the store."}

    execute(
      db_path,
      "UPDATE unit_attributes SET value = 'abc', value_type = 'integer' WHERE unit_name = 'Shop.Accounts'"
    )

    assert {:error, message} =
             Reader.module_info(db_path, 1, "Shop.Accounts", %{depth: 1, language: nil})

    assert message ==
             "The store holds an invalid unit attribute value. Run gamio collect to rebuild the store."

    execute(
      db_path,
      "UPDATE unit_attributes SET value_type = 'bogus' WHERE unit_name = 'Shop.Accounts'"
    )

    assert {:error, ^message} =
             Reader.module_info(db_path, 1, "Shop.Accounts", %{depth: 1, language: nil})
  end

  test "module_info depth adds farther neighbours" do
    {_dir, db_path} = fresh_db()
    assert Exploration.seed(db_path) == :ok

    assert {:ok, one} =
             Reader.module_info(db_path, 1, "Shop.Accounts", %{depth: 1, language: nil})

    assert Enum.map(one["neighbors"], & &1["name"]) == ["Shop.Billing", "Shop.Inventory"]

    assert {:ok, two} =
             Reader.module_info(db_path, 1, "Shop.Accounts", %{depth: 2, language: nil})

    assert Enum.map(two["neighbors"], & &1["name"]) ==
             ["Shop.Billing", "Shop.Inventory", "Shop.Ledger"]
  end

  test "module_info adds coverage rows and matching issues from the imports fixture" do
    {_dir, db_path} = fresh_db()
    assert Exploration.seed_imports(db_path) == :ok

    assert {:ok, dossier} =
             Reader.module_info(db_path, 1, "Shop.Accounts", %{depth: 1, language: nil})

    assert dossier["coverage"] == %{
             "covered_lines" => 3,
             "relevant_lines" => 10,
             "symbols" => [
               %{
                 "name" => "create_user",
                 "arity" => 1,
                 "kind" => "def",
                 "covered_lines" => 2,
                 "relevant_lines" => 8
               },
               %{
                 "name" => "find_user",
                 "arity" => 1,
                 "kind" => "def",
                 "covered_lines" => 2,
                 "relevant_lines" => 2
               }
             ]
           }

    assert Enum.map(dossier["issues"], & &1["check"]) == [
             "Credo.Check.Refactor.CyclomaticComplexity",
             "Credo.Check.Warning.IgnoredResult"
           ]

    assert Enum.at(dossier["issues"], 1)["module"] == nil

    assert {:ok, post} =
             Reader.module_info(db_path, 1, "Shop.Post", %{depth: 1, language: nil})

    assert post["issues"] == []

    assert post["coverage"] == %{
             "covered_lines" => 1,
             "relevant_lines" => 5,
             "symbols" => []
           }
  end

  test "module_info returns coverage null for a unit with no coverage row" do
    {_dir, db_path} = fresh_db()
    assert Exploration.seed(db_path) == :ok

    assert {:ok, dossier} =
             Reader.module_info(db_path, 1, "Shop.Accounts", %{depth: 1, language: nil})

    assert dossier["coverage"] == nil
    assert dossier["issues"] == []

    {_dir2, db_two} = fresh_db()
    assert Exploration.seed_minimal(db_two) == :ok

    assert {:ok, solo} =
             Reader.module_info(db_two, 1, "Solo.Mod", %{depth: 1, language: nil})

    assert solo["coverage"] == nil
    assert solo["issues"] == []
  end

  test "module_info errors for an unknown unit naming it and the run" do
    {_dir, db_path} = fresh_db()
    assert Exploration.seed(db_path) == :ok

    assert Reader.module_info(db_path, 1, "Nope", %{depth: 1, language: nil}) ==
             {:error, ~s{Run 1 has no unit named "Nope".}}
  end

  test "module_info chooses a language and collapses repeated edges" do
    {_dir, db_path} = fresh_db()
    assert Exploration.seed_mixed(db_path) == :ok

    assert Reader.module_info(db_path, 1, "Shop.Accounts", %{depth: 1, language: nil}) ==
             {:error,
              ~s{Run 1 has units named "Shop.Accounts" in several languages: elixir, go. Pass --language to choose one.}}

    assert Reader.module_info(db_path, 1, "Shop.Accounts", %{depth: 1, language: "rust"}) ==
             {:error, ~s{Run 1 has no unit named "Shop.Accounts" in language "rust".}}

    assert {:ok, dossier} =
             Reader.module_info(db_path, 1, "Shop.Accounts", %{depth: 1, language: "go"})

    assert dossier["unit"]["language"] == "go"
    assert dossier["unit"]["file"] == nil

    assert dossier["outgoing"] == [
             %{
               "language" => "go",
               "kind" => "call",
               "from_unit" => "Shop.Accounts",
               "to_unit" => "Shop.Store",
               "count" => 2,
               "file" => "accounts.go",
               "line" => 9
             }
           ]

    assert dossier["incoming"] == []
    assert dossier["incoming_total"] == 0
    assert Enum.map(dossier["neighbors"], & &1["name"]) == ["Shop.Store"]
  end

  defp graph_opts(overrides) do
    Map.merge(
      %{scope: :all, direction: "both", depth: 1, edge_kinds: nil, language: nil, limit: 500},
      overrides
    )
  end

  test "graph returns all units and collapsed edges sorted for scope all" do
    {_dir, db_path} = fresh_db()
    assert Exploration.seed(db_path) == :ok

    assert {:ok, graph} = Reader.graph(db_path, 1, graph_opts(%{}))

    assert Enum.map(graph["nodes"], & &1["name"]) ==
             ["Shop.Accounts", "Shop.Billing", "Shop.Inventory", "Shop.Ledger"]

    assert length(graph["edges"]) == 5
    assert graph["total"] == 5
    assert graph["truncated"] == false

    assert hd(graph["edges"]) == %{
             "language" => "elixir",
             "kind" => "remote_call",
             "from_unit" => "Shop.Accounts",
             "to_unit" => "Shop.Billing",
             "count" => 1,
             "file" => "lib/shop/accounts.ex",
             "line" => 7
           }
  end

  test "graph scopes to a unit with direction and depth" do
    {_dir, db_path} = fresh_db()
    assert Exploration.seed(db_path) == :ok

    opts = graph_opts(%{scope: {:unit, "Shop.Inventory"}, direction: "out"})
    assert {:ok, graph} = Reader.graph(db_path, 1, opts)

    assert Enum.map(graph["nodes"], & &1["name"]) ==
             ["Shop.Accounts", "Shop.Inventory", "Shop.Ledger"]

    assert Enum.map(graph["edges"], &{&1["from_unit"], &1["to_unit"]}) ==
             [{"Shop.Inventory", "Shop.Accounts"}, {"Shop.Inventory", "Shop.Ledger"}]

    assert {:ok, deep} = Reader.graph(db_path, 1, %{opts | depth: 2})
    assert length(deep["nodes"]) == 4
    assert length(deep["edges"]) == 5

    assert {:ok, inc} = Reader.graph(db_path, 1, %{opts | direction: "in"})
    assert Enum.map(inc["nodes"], & &1["name"]) == ["Shop.Billing", "Shop.Inventory"]
    assert length(inc["edges"]) == 1
  end

  test "graph scopes to a group and filters edge kinds" do
    {_dir, db_path} = fresh_db()
    assert Exploration.seed(db_path) == :ok

    assert {:ok, graph} = Reader.graph(db_path, 1, graph_opts(%{scope: {:group, "shop"}}))
    assert length(graph["nodes"]) == 4
    assert length(graph["edges"]) == 5

    assert {:ok, %{"nodes" => [], "edges" => [], "total" => 0}} =
             Reader.graph(db_path, 1, graph_opts(%{scope: {:group, "dep"}}))

    assert {:ok, filtered} = Reader.graph(db_path, 1, graph_opts(%{edge_kinds: ["import"]}))
    assert length(filtered["nodes"]) == 4
    assert [edge] = filtered["edges"]
    assert edge["kind"] == "import"
  end

  test "graph errors name unknown units, groups and edge kinds" do
    {_dir, db_path} = fresh_db()
    assert Exploration.seed(db_path) == :ok

    assert Reader.graph(db_path, 1, graph_opts(%{scope: {:unit, "Nope"}})) ==
             {:error, ~s{Run 1 has no unit named "Nope".}}

    assert Reader.graph(db_path, 1, graph_opts(%{scope: {:group, "nope"}})) ==
             {:error, ~s{Run 1 has no group named "nope".}}

    assert Reader.graph(db_path, 1, graph_opts(%{scope: {:group, "shop"}, language: "go"})) ==
             {:error, ~s{Run 1 has no group named "shop" in language "go".}}

    assert Reader.graph(db_path, 1, graph_opts(%{edge_kinds: ["nope"]})) ==
             {:error,
              ~s{Unknown edge kind "nope" for run 1. Valid edge kinds: import, remote_call.}}
  end

  test "graph handles a run without edge kinds" do
    {_dir, db_path} = fresh_db()
    assert Exploration.seed_minimal(db_path) == :ok

    assert {:ok, %{"nodes" => [%{"name" => "Solo.Mod"}], "edges" => []}} =
             Reader.graph(db_path, 1, graph_opts(%{}))

    assert Reader.graph(db_path, 1, graph_opts(%{edge_kinds: ["import"]})) ==
             {:error, ~s{Unknown edge kind "import" for run 1. The run declares no edge kinds.}}
  end

  test "graph collapses repeated edges, caps them with a limit and filters by language" do
    {_dir, db_path} = fresh_db()
    assert Exploration.seed_mixed(db_path) == :ok

    assert {:ok, graph} = Reader.graph(db_path, 1, graph_opts(%{}))
    assert length(graph["nodes"]) == 6
    assert graph["total"] == 6
    assert graph["truncated"] == false

    assert List.last(graph["edges"]) == %{
             "language" => "go",
             "kind" => "call",
             "from_unit" => "Shop.Accounts",
             "to_unit" => "Shop.Store",
             "count" => 2,
             "file" => "accounts.go",
             "line" => 9
           }

    assert {:ok, capped} = Reader.graph(db_path, 1, graph_opts(%{limit: 2}))
    assert length(capped["edges"]) == 2
    assert capped["total"] == 6
    assert capped["truncated"] == true

    assert {:ok, go} = Reader.graph(db_path, 1, graph_opts(%{language: "go"}))
    assert Enum.map(go["nodes"], & &1["name"]) == ["Shop.Accounts", "Shop.Store"]
    assert length(go["edges"]) == 1

    assert Reader.graph(db_path, 1, graph_opts(%{scope: {:unit, "Shop.Accounts"}})) ==
             {:error,
              ~s{Run 1 has units named "Shop.Accounts" in several languages: elixir, go. Pass --language to choose one.}}

    assert {:ok, scoped} =
             Reader.graph(
               db_path,
               1,
               graph_opts(%{scope: {:unit, "Shop.Accounts"}, language: "go"})
             )

    assert Enum.map(scoped["nodes"], & &1["name"]) == ["Shop.Accounts", "Shop.Store"]
  end

  test "analysis_data returns the run's sorted snapshot with decoded booleans and symbols" do
    {_dir, db_path} = fresh_db()
    Exploration.seed(db_path)

    assert {:ok, data} = Reader.analysis_data(db_path, 1)
    assert data["languages"] == ["elixir"]
    assert length(data["edge_kinds"]) == 2
    assert length(data["groups"]) == 2
    assert length(data["group_edges"]) == 1
    assert length(data["units"]) == 4
    assert length(data["symbols"]) == 6
    assert length(data["edges"]) == 5

    assert Enum.find(data["edge_kinds"], &(&1["name"] == "import")) == %{
             "language" => "elixir",
             "name" => "import",
             "compile_time" => true,
             "meaning" => "an imported module",
             "dependency" => true
           }

    assert Enum.all?(data["edge_kinds"], &(&1["dependency"] == true))

    assert Enum.map(data["phases"], &{&1["name"], &1["status"]}) == [
             {"beam", "skipped"},
             {"source", "ok"}
           ]

    assert data["coverage"] == []
    assert data["issues"] == []
    assert length(data["unresolved"]) == 2

    assert Enum.find(data["groups"], &(&1["name"] == "dep"))["external"] == true
    assert Enum.find(data["groups"], &(&1["name"] == "shop"))["external"] == false

    accounts = Enum.find(data["units"], &(&1["name"] == "Shop.Accounts"))
    assert accounts["documented"] == true
    assert accounts["loc"] == 20
    assert accounts["file"] == "lib/shop/accounts.ex"
    assert accounts["group"] == "shop"
    assert accounts["kind"] == "module"

    create = Enum.find(data["symbols"], &(&1["name"] == "create_user"))
    assert create["unit"] == "Shop.Accounts"
    assert create["public"] == true
    assert create["specced"] == false
    assert create["documented"] == true
    assert create["complexity"] == 3
    assert create["arity"] == 1
    assert create["line_start"] == 4
    assert create["line_end"] == 9

    validate = Enum.find(data["symbols"], &(&1["name"] == "validate"))
    assert validate["public"] == false
    assert validate["specced"] == nil

    edge =
      Enum.find(data["edges"], fn edge ->
        edge["kind"] == "remote_call" and edge["from_unit"] == "Shop.Accounts"
      end)

    assert edge["to_unit"] == "Shop.Billing"
    assert edge["from_symbol"] == %{"name" => "create_user", "arity" => 1}
    assert edge["to_symbol"] == %{"name" => "charge", "arity" => 2}
    assert edge["file"] == "lib/shop/accounts.ex"
    assert edge["line"] == 7

    assert {:ok, ^data} = Reader.analysis_data(db_path, 1)
  end

  test "query reaches run-scoped coverage and issues views" do
    {_dir, db_path} = fresh_db()
    assert Exploration.seed_imports(db_path) == :ok

    assert {:ok, %{rows: [%{"n" => 7}]}} =
             Reader.query(db_path, 1, "SELECT COUNT(*) AS n FROM coverage", [], 100, 0)

    assert {:ok, %{rows: [%{"n" => 3}]}} =
             Reader.query(db_path, 1, "SELECT COUNT(*) AS n FROM issues", [], 100, 0)

    assert {:ok, %{rows: [%{"n" => 7}]}} =
             Reader.query(db_path, 1, "SELECT COUNT(*) AS n FROM main.coverage", [], 100, 0)
  end

  test "query on a version 1 store returns the upgrade message" do
    {_dir, db_path} = fresh_db()
    execute(db_path, "CREATE TABLE meta (key TEXT NOT NULL PRIMARY KEY, value TEXT NOT NULL)")
    execute(db_path, "INSERT INTO meta VALUES ('schema_version', '1')")

    assert Reader.query(db_path, 1, "SELECT 1", [], 100, 0) ==
             {:error,
              "The store at #{db_path} uses schema version 1; this Gamio needs schema version 3. Run gamio collect to upgrade."}
  end

  test "query on a version 2 store returns the upgrade message" do
    {_dir, db_path} = fresh_db()
    execute(db_path, "CREATE TABLE meta (key TEXT NOT NULL PRIMARY KEY, value TEXT NOT NULL)")
    execute(db_path, "INSERT INTO meta VALUES ('schema_version', '2')")

    assert Reader.query(db_path, 1, "SELECT 1", [], 100, 0) ==
             {:error,
              "The store at #{db_path} uses schema version 2; this Gamio needs schema version 3. Run gamio collect to upgrade."}
  end

  test "analysis_data returns phases, coverage, issues and unresolved from imports" do
    {_dir, db_path} = fresh_db()
    assert Exploration.seed_imports(db_path) == :ok

    assert {:ok, data} = Reader.analysis_data(db_path, 1)
    assert length(data["phases"]) == 7

    coverage_phase = Enum.find(data["phases"], &(&1["name"] == "coverage"))
    assert coverage_phase["status"] == "ok"
    assert length(data["coverage"]) == 7

    first = hd(data["coverage"])
    assert first["symbol"] == nil
    assert first["unit"] == "Shop.Accounts"

    create_user =
      Enum.find(data["coverage"], fn row ->
        row["symbol"] == %{"name" => "create_user", "arity" => 1, "kind" => "def"}
      end)

    assert create_user != nil

    assert length(data["issues"]) == 3
    first_issue = hd(data["issues"])
    assert first_issue["module"] == "Shop.Accounts"
    assert first_issue["check"] == "Credo.Check.Refactor.CyclomaticComplexity"

    assert data["unresolved"] == [
             %{
               "language" => "elixir",
               "phase" => "source",
               "file" => "lib/shop/accounts.ex",
               "line" => 16,
               "ref" => "Shop.Accounts.legacy/0",
               "reason" => "function not found"
             }
           ]

    assert Enum.map(data["edge_kinds"], &{&1["name"], &1["dependency"]}) == [
             {"ecto_assoc", false},
             {"remote_call", true}
           ]
  end

  test "analysis_data reports coverage absent without rows" do
    {_dir, db_path} = fresh_db()
    assert Exploration.seed(db_path) == :ok

    assert {:ok, data} = Reader.analysis_data(db_path, 1)
    assert data["coverage"] == []
    refute Enum.any?(data["phases"], &(&1["name"] == "coverage" and &1["status"] == "ok"))
    assert length(data["phases"]) == 2
  end

  test "analysis_data on a version 1 store returns the upgrade message" do
    {_dir, db_path} = fresh_db()
    execute(db_path, "CREATE TABLE meta (key TEXT NOT NULL PRIMARY KEY, value TEXT NOT NULL)")
    execute(db_path, "INSERT INTO meta VALUES ('schema_version', '1')")

    assert Reader.analysis_data(db_path, 1) ==
             {:error,
              "The store at #{db_path} uses schema version 1; this Gamio needs schema version 3. Run gamio collect to upgrade."}
  end

  test "analysis_data includes history status, commits with files and tracked files" do
    {_dir, db_path} = fresh_db()
    assert write_with_history(db_path, HistoryData.sample()) == {:ok, %{run_id: 1}}

    assert {:ok, data} = Reader.analysis_data(db_path, 1)
    history = data["history"]
    assert history["status"] == "ok"
    assert history["message"] == nil
    assert history["shallow"] == false
    assert length(history["commits"]) == 9

    c08 = Enum.find(history["commits"], &(&1["hash"] == "c08"))

    assert c08 == %{
             "hash" => "c08",
             "author" => "Bob",
             "date" => "2026-12-10",
             "subject" => "emergency patch",
             "merge" => false,
             "files" => ["lib/a.ex", "lib/b.ex", "lib/c.ex"]
           }

    c07 = Enum.find(history["commits"], &(&1["hash"] == "c07"))
    assert c07["merge"] == true
    assert c07["files"] == []
    assert history["files"] == HistoryData.sample()["files"]
    assert Reader.analysis_data(db_path, 1) == {:ok, data}
  end

  test "analysis_data history is nil without a history row and keeps skipped status" do
    {_dir, db_path} = fresh_db()
    assert write(db_path, [parsed_file()]) == {:ok, %{run_id: 1}}

    assert Reader.analysis_data(db_path, 1) |> elem(1) |> Map.get("history") == nil

    {_dir2, db_path2} = fresh_db()

    skipped = %{
      "status" => "skipped",
      "message" => "not a git repository",
      "shallow" => false,
      "commits" => [],
      "files" => []
    }

    assert write_with_history(db_path2, skipped) == {:ok, %{run_id: 1}}
    {:ok, data2} = Reader.analysis_data(db_path2, 1)
    assert data2["history"]["status"] == "skipped"
    assert data2["history"]["message"] == "not a git repository"
    assert data2["history"]["commits"] == []
    assert data2["history"]["files"] == []
  end

  test "query joins history commit files to unit file paths in the same run" do
    {_dir, db_path} = fresh_db()

    attrs = %{
      root: "/r",
      git_sha: "abc",
      started_at: "2026-12-22T10:00:00Z",
      finished_at: "2026-12-22T10:00:01Z",
      history: %{
        "status" => "ok",
        "message" => nil,
        "shallow" => false,
        "commits" => [
          %{
            "hash" => "c1",
            "author" => "Alice",
            "date" => "2026-12-10",
            "subject" => "fix",
            "merge" => false,
            "files" => ["lib/shop/accounts.ex"]
          }
        ],
        "files" => ["lib/shop/accounts.ex"]
      }
    }

    assert Writer.write_run(db_path, attrs, [Exploration.facts()]) == {:ok, %{run_id: 1}}

    assert {:ok, %{rows: rows, total: 1, truncated: false}} =
             Reader.query(
               db_path,
               1,
               "SELECT hcf.path AS path, u.name AS unit FROM history_commit_files hcf JOIN units u ON u.file = hcf.path ORDER BY hcf.path, u.name",
               [],
               100,
               0
             )

    assert rows == [%{"path" => "lib/shop/accounts.ex", "unit" => "Shop.Accounts"}]

    assert {:ok, %{rows: [%{"n" => 1}]}} =
             Reader.query(db_path, 1, "SELECT COUNT(*) AS n FROM history_commits", [], 100, 0)
  end

  test "analysis_data returns the missing-store error" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    missing = Path.join(dir, "missing.db")

    assert Reader.analysis_data(missing, 1) ==
             {:error, "No store at #{missing}. Run gamio collect first."}
  end
end
