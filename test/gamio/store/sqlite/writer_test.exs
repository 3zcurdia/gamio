defmodule Gamio.Store.SQLite.WriterTest do
  use ExUnit.Case

  alias Gamio.Store.SQLite.Writer
  alias Gamio.Test.Sandbox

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
end
