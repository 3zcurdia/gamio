defmodule Gamio.Store.SQLite.WriterTest do
  use ExUnit.Case, async: true

  alias Gamio.Store.SQLite.Writer
  alias Gamio.Test.{Exploration, Sandbox}

  @fact_tables ~w(run_sources phase_results phase_counts source_toolchains edge_kinds groups group_edges units unit_attributes symbols edges unresolved)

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

  defp history_attrs do
    %{
      "status" => "ok",
      "message" => nil,
      "shallow" => false,
      "commits" => [
        %{
          "hash" => "c1",
          "author" => "Alice",
          "date" => "2026-01-02",
          "subject" => "fix",
          "merge" => false,
          "files" => ["lib/a.ex", "lib/b.ex"]
        },
        %{
          "hash" => "c2",
          "author" => "Bob",
          "date" => "2026-01-03",
          "subject" => "merge",
          "merge" => true,
          "files" => []
        }
      ],
      "files" => ["lib/a.ex", "lib/b.ex", "mix.lock"]
    }
  end

  defp write_history(db_path, history) do
    Writer.write_run(
      db_path,
      %{
        root: "/r",
        git_sha: "abc",
        started_at: "2026-12-11T10:00:00Z",
        finished_at: "2026-12-11T10:00:01Z",
        history: history
      },
      [parsed_file()]
    )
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

  defp fresh_db do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)

    Path.join(dir, "facts.db")
  end

  defp run_counts(db_path, run_id) do
    Enum.map(@fact_tables, fn table ->
      sql = "SELECT COUNT(*) FROM #{table} WHERE run_id = ?"
      [[count]] = rows(db_path, sql, [run_id])

      {table, count}
    end)
  end

  test "write_run stores every record type of a parsed file" do
    db_path = fresh_db()

    assert write(db_path, [parsed_file()]) == {:ok, %{run_id: 1}}

    assert rows(db_path, "SELECT COUNT(*) FROM runs", []) == [[1]]
    assert rows(db_path, "SELECT COUNT(*) FROM run_sources", []) == [[1]]
    assert rows(db_path, "SELECT COUNT(*) FROM source_toolchains", []) == [[2]]
    assert rows(db_path, "SELECT COUNT(*) FROM phase_results", []) == [[2]]
    assert rows(db_path, "SELECT COUNT(*) FROM phase_counts", []) == [[2]]
    assert rows(db_path, "SELECT COUNT(*) FROM edge_kinds", []) == [[2]]
    assert rows(db_path, "SELECT COUNT(*) FROM groups", []) == [[1]]
    assert rows(db_path, "SELECT COUNT(*) FROM group_edges", []) == [[1]]
    assert rows(db_path, "SELECT COUNT(*) FROM units", []) == [[2]]
    assert rows(db_path, "SELECT COUNT(*) FROM unit_attributes", []) == [[2]]
    assert rows(db_path, "SELECT COUNT(*) FROM symbols", []) == [[3]]
    assert rows(db_path, "SELECT COUNT(*) FROM edges", []) == [[2]]
    assert rows(db_path, "SELECT COUNT(*) FROM unresolved", []) == [[1]]
    assert rows(db_path, "SELECT root, git_sha FROM runs", []) == [["/r", "abc"]]
  end

  test "write_run stores attribute scalars, lists and objects per the hybrid encoding" do
    db_path = fresh_db()

    assert write(db_path, [parsed_file()]) == {:ok, %{run_id: 1}}

    accounts =
      rows(
        db_path,
        "SELECT key, position, value_type, value FROM unit_attributes WHERE unit_name = ? ORDER BY key",
        ["MyApp.Accounts"]
      )

    assert accounts == [
             ["behaviours", 0, "json", ~s(["GenServer"])],
             ["struct", 0, "boolean", "true"]
           ]

    assert rows(db_path, "SELECT COUNT(*) FROM unit_attributes WHERE unit_name = ?", [
             "MyApp.Repo"
           ]) ==
             [[0]]
  end

  test "write_run appends without touching earlier runs" do
    db_path = fresh_db()
    files = [parsed_file()]

    assert write(db_path, files) == {:ok, %{run_id: 1}}
    first = run_counts(db_path, 1)

    assert write(db_path, files) == {:ok, %{run_id: 2}}
    assert run_counts(db_path, 1) == first
    assert run_counts(db_path, 2) == first
    assert rows(db_path, "SELECT COUNT(*) FROM runs", []) == [[2]]
  end

  test "write_run rolls back on a constraint failure leaving the store unchanged" do
    db_path = fresh_db()

    file = %{
      header: %{
        schema_version: 1,
        language: "elixir",
        extractor: "e",
        extractor_version: "1",
        toolchain: %{},
        root: "/r",
        created_at: "t"
      },
      phases: [],
      edge_kinds: [],
      groups: [],
      group_edges: [],
      units: [
        %{
          name: "X",
          kind: "module",
          group: "ghost",
          file: nil,
          line: nil,
          loc: 1,
          documented: false,
          attributes: %{}
        }
      ],
      symbols: [],
      edges: [],
      unresolved: [],
      coverage: [],
      issues: [],
      counts: %{},
      warnings: []
    }

    assert {:error, message} = write(db_path, [file])
    assert message =~ "Cannot store the run"
    assert rows(db_path, "SELECT COUNT(*) FROM runs", []) == [[0]]
  end

  test "write_run returns an error when the store directory cannot be created" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    blocker = Path.join(dir, "file")
    File.write!(blocker, "x")
    db_path = Path.join([blocker, ".gamio", "facts.db"])

    assert write(db_path, [parsed_file()]) ==
             {:error, "Cannot open the store at #{db_path}: not a directory."}
  end

  test "write_run stores a one-item list as one json row and longer scalar lists as positioned rows" do
    db_path = fresh_db()

    lines = [
      ~s({"record":"header","schema_version":1,"language":"elixir","extractor":"gamio-extract-elixir","extractor_version":"0.1.0","toolchain":{"elixir":"1.20.3","otp":"29"},"root":"/r","created_at":"2026-12-22T10:00:00Z"}),
      ~s({"record":"phase","name":"source","status":"ok","message":null,"counts":{"unit":1}}),
      ~s({"record":"group","name":"g","kind":"otp_app","path":".","external":false}),
      ~s({"record":"unit","name":"M","kind":"module","group":"g","file":"lib/m.ex","line":1,"loc":1,"documented":false,"attributes":{"none":[],"one":["a"],"two":["a","b"]}})
    ]

    {:ok, parsed} = Gamio.Facts.parse(lines)
    assert write(db_path, [parsed]) == {:ok, %{run_id: 1}}

    assert rows(
             db_path,
             "SELECT key, position, value_type, value FROM unit_attributes WHERE unit_name = ? ORDER BY key, position",
             ["M"]
           ) == [
             ["none", 0, "json", "[]"],
             ["one", 0, "json", ~s(["a"])],
             ["two", 0, "string", "a"],
             ["two", 1, "string", "b"]
           ]
  end

  test "write_run stores coverage rows with sentinels for module rows" do
    db_path = fresh_db()
    assert write(db_path, [Exploration.imports_facts()]) == {:ok, %{run_id: 1}}

    rows =
      rows(
        db_path,
        "SELECT unit_name, symbol_name, symbol_arity, symbol_kind, covered_lines, relevant_lines FROM coverage ORDER BY unit_name, symbol_name, symbol_arity, symbol_kind",
        []
      )

    assert length(rows) == 7
    assert ["Shop.Accounts", "", -1, "", 3, 10] in rows
    assert ["Shop.Accounts", "create_user", 1, "def", 2, 8] in rows
  end

  test "write_run stores issues with null modules as empty strings" do
    db_path = fresh_db()
    assert write(db_path, [Exploration.imports_facts()]) == {:ok, %{run_id: 1}}

    rows =
      rows(
        db_path,
        "SELECT check_name, severity, module, file, line, message FROM issues ORDER BY file, line, check_name",
        []
      )

    assert length(rows) == 3

    assert Enum.find(rows, fn [check | _rest] -> check == "Credo.Check.Warning.IgnoredResult" end) ==
             [
               "Credo.Check.Warning.IgnoredResult",
               "warning",
               "",
               "lib/shop/accounts.ex",
               12,
               "Expression result is ignored."
             ]

    assert Enum.find(rows, fn [check | _rest] -> check == "Credo.Check.Readability.ModuleDoc" end) ==
             [
               "Credo.Check.Readability.ModuleDoc",
               "readability",
               "Shop.Billing",
               "lib/shop/billing.ex",
               1,
               "Modules should have a @moduledoc tag."
             ]
  end

  test "write_run with coverage and issues leaves earlier runs unchanged" do
    db_path = fresh_db()
    assert Exploration.seed_imports(db_path) == :ok
    assert Exploration.seed_imports_v2(db_path) == :ok

    assert rows(db_path, "SELECT COUNT(*) FROM coverage WHERE run_id = 1", []) == [[7]]
    assert rows(db_path, "SELECT COUNT(*) FROM issues WHERE run_id = 1", []) == [[3]]
    assert rows(db_path, "SELECT COUNT(*) FROM coverage WHERE run_id = 2", []) == [[8]]
    assert rows(db_path, "SELECT COUNT(*) FROM issues WHERE run_id = 2", []) == [[2]]
  end

  test "write_run stores the edge kind dependency flag" do
    db_path = fresh_db()
    assert write(db_path, [Exploration.imports_facts()]) == {:ok, %{run_id: 1}}

    assert rows(db_path, "SELECT name, dependency FROM edge_kinds ORDER BY name", []) ==
             [["ecto_assoc", 0], ["remote_call", 1]]
  end

  test "write_run stores history rows in the same transaction" do
    db_path = fresh_db()
    assert write_history(db_path, history_attrs()) == {:ok, %{run_id: 1}}

    assert rows(db_path, "SELECT COUNT(*) FROM history_runs", []) == [[1]]
    assert rows(db_path, "SELECT COUNT(*) FROM history_commits", []) == [[2]]
    assert rows(db_path, "SELECT COUNT(*) FROM history_commit_files", []) == [[2]]
    assert rows(db_path, "SELECT COUNT(*) FROM history_files", []) == [[3]]

    assert rows(
             db_path,
             "SELECT run_id, status, message, shallow, commit_count, file_count FROM history_runs",
             []
           ) == [[1, "ok", nil, 0, 2, 3]]

    assert rows(
             db_path,
             "SELECT run_id, commit_hash, author_name, authored_on, subject, is_merge FROM history_commits ORDER BY commit_hash",
             []
           ) == [
             [1, "c1", "Alice", "2026-01-02", "fix", 0],
             [1, "c2", "Bob", "2026-01-03", "merge", 1]
           ]

    assert rows(
             db_path,
             "SELECT run_id, commit_hash, path FROM history_commit_files ORDER BY path",
             []
           ) == [[1, "c1", "lib/a.ex"], [1, "c1", "lib/b.ex"]]

    assert rows(db_path, "SELECT path FROM history_files ORDER BY path", []) ==
             [["lib/a.ex"], ["lib/b.ex"], ["mix.lock"]]
  end

  test "write_run without history leaves the history tables empty" do
    db_path = fresh_db()
    assert write(db_path, [parsed_file()]) == {:ok, %{run_id: 1}}

    assert rows(db_path, "SELECT COUNT(*) FROM history_runs", []) == [[0]]
    assert rows(db_path, "SELECT COUNT(*) FROM history_commits", []) == [[0]]
    assert rows(db_path, "SELECT COUNT(*) FROM history_commit_files", []) == [[0]]
    assert rows(db_path, "SELECT COUNT(*) FROM history_files", []) == [[0]]
  end

  test "a failing history insert rolls back the whole run" do
    db_path = fresh_db()
    first = hd(history_attrs()["commits"])
    history = Map.put(history_attrs(), "commits", [first, first])

    assert {:error, "Cannot store the run: " <> _rest} = write_history(db_path, history)
    assert rows(db_path, "SELECT COUNT(*) FROM runs", []) == [[0]]
    assert rows(db_path, "SELECT COUNT(*) FROM history_runs", []) == [[0]]
    assert rows(db_path, "SELECT COUNT(*) FROM history_commits", []) == [[0]]
  end
end
