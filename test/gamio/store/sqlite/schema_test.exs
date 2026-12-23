defmodule Gamio.Store.SQLite.SchemaTest do
  use ExUnit.Case, async: true

  alias Gamio.Store.SQLite
  alias Gamio.Test.Sandbox

  @tables ~w(meta runs run_sources phase_results phase_counts source_toolchains edge_kinds groups group_edges units unit_attributes symbols edges unresolved coverage issues history_runs history_commits history_commit_files history_files)

  defp table_names(db_path) do
    {:ok, conn} = Exqlite.Sqlite3.open(db_path)

    {:ok, stmt} =
      Exqlite.Sqlite3.prepare(conn, "SELECT name FROM sqlite_master WHERE type = 'table'")

    {:ok, rows} = Exqlite.Sqlite3.fetch_all(conn, stmt)
    Exqlite.Sqlite3.release(conn, stmt)
    Exqlite.Sqlite3.close(conn)

    Enum.map(rows, fn [name] -> name end)
  end

  defp execute(db_path, sql) do
    {:ok, conn} = Exqlite.Sqlite3.open(db_path)
    :ok = Exqlite.Sqlite3.execute(conn, sql)
    Exqlite.Sqlite3.close(conn)
  end

  defp meta_value(db_path) do
    {:ok, conn} = Exqlite.Sqlite3.open(db_path)

    {:ok, stmt} =
      Exqlite.Sqlite3.prepare(conn, "SELECT value FROM meta WHERE key = 'schema_version'")

    {:ok, [[value]]} = Exqlite.Sqlite3.fetch_all(conn, stmt)
    Exqlite.Sqlite3.release(conn, stmt)
    Exqlite.Sqlite3.close(conn)

    value
  end

  defp fresh_db do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)

    {dir, Path.join(dir, "facts.db")}
  end

  test "open_write creates the schema and records schema_version 3" do
    {_dir, db_path} = fresh_db()

    assert {:ok, conn} = SQLite.open_write(db_path)
    assert meta_value(db_path) == "3"

    tables = table_names(db_path)

    Enum.each(@tables, fn table ->
      assert table in tables, "expected the schema to create table #{table}"
    end)

    assert SQLite.close(conn) == :ok
  end

  test "open_write reopens an existing store without recreating the schema" do
    {_dir, db_path} = fresh_db()

    assert {:ok, conn} = SQLite.open_write(db_path)
    assert SQLite.close(conn) == :ok
    assert {:ok, conn} = SQLite.open_write(db_path)
    assert SQLite.close(conn) == :ok
  end

  test "open_write creates the parent directory and a self-ignoring .gitignore when it creates .gamio" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db_path = Path.join(dir, ".gamio/facts.db")

    assert {:ok, conn} = SQLite.open_write(db_path)
    assert SQLite.close(conn) == :ok

    assert File.read!(Path.join(dir, ".gamio/.gitignore")) == "*\n"
  end

  test "open_write refuses a file with tables but no meta table" do
    {_dir, db_path} = fresh_db()
    execute(db_path, "CREATE TABLE other (x)")

    assert SQLite.open_write(db_path) ==
             {:error, ~s(The file at #{db_path} is not a Gamio store.)}
  end

  test "open_readonly reports a newer schema version" do
    {_dir, db_path} = fresh_db()
    {:ok, conn} = SQLite.open_write(db_path)
    assert SQLite.close(conn) == :ok
    execute(db_path, "UPDATE meta SET value = '4' WHERE key = 'schema_version'")

    assert SQLite.open_readonly(db_path) ==
             {:error,
              ~s{The store at #{db_path} uses schema version 4, newer than this Gamio supports (3).}}
  end

  test "open_readonly reports the path when the file does not exist" do
    {dir, _db_path} = fresh_db()
    missing = Path.join(dir, "none.db")

    assert SQLite.open_readonly(missing) ==
             {:error, ~s(No store at #{missing}. Run gamio collect first.)}
  end

  test "open_write upgrades a version 1 store to version 3 keeping its rows" do
    {_dir, db_path} = fresh_db()

    assert {:ok, conn} = SQLite.open_write(db_path)

    for sql <- [
          "DROP TABLE history_commit_files",
          "DROP TABLE history_commits",
          "DROP TABLE history_files",
          "DROP TABLE history_runs",
          "DROP TABLE coverage",
          "DROP TABLE issues",
          "ALTER TABLE edge_kinds DROP COLUMN dependency",
          "UPDATE meta SET value = '1' WHERE key = 'schema_version'",
          "INSERT INTO runs (id, root, git_sha, started_at, finished_at) VALUES (1, '/r', 'abc', 't', 't')"
        ] do
      assert :ok = Exqlite.Sqlite3.execute(conn, sql)
    end

    assert SQLite.close(conn) == :ok
    assert {:ok, conn} = SQLite.open_write(db_path)
    assert SQLite.close(conn) == :ok

    assert meta_value(db_path) == "3"
    tables = table_names(db_path)
    assert "coverage" in tables
    assert "issues" in tables
    Enum.each(@tables, fn table -> assert table in tables end)

    {:ok, pragma_conn} = Exqlite.Sqlite3.open(db_path)
    {:ok, stmt} = Exqlite.Sqlite3.prepare(pragma_conn, "PRAGMA table_info(edge_kinds)")
    {:ok, rows} = Exqlite.Sqlite3.fetch_all(pragma_conn, stmt)
    Exqlite.Sqlite3.release(pragma_conn, stmt)

    {:ok, run_stmt} =
      Exqlite.Sqlite3.prepare(pragma_conn, "SELECT COUNT(*), root FROM runs")

    {:ok, run_rows} = Exqlite.Sqlite3.fetch_all(pragma_conn, run_stmt)
    Exqlite.Sqlite3.release(pragma_conn, run_stmt)
    Exqlite.Sqlite3.close(pragma_conn)

    assert Enum.any?(rows, fn row -> Enum.at(row, 1) == "dependency" end)
    assert run_rows == [[1, "/r"]]
  end

  test "open_write upgrades a version 2 store to version 3 keeping its rows" do
    {_dir, db_path} = fresh_db()

    assert {:ok, conn} = SQLite.open_write(db_path)

    for sql <- [
          "DROP TABLE history_commit_files",
          "DROP TABLE history_commits",
          "DROP TABLE history_files",
          "DROP TABLE history_runs",
          "UPDATE meta SET value = '2' WHERE key = 'schema_version'",
          "INSERT INTO runs (id, root, git_sha, started_at, finished_at) VALUES (1, '/r', 'abc', 't', 't')"
        ] do
      assert :ok = Exqlite.Sqlite3.execute(conn, sql)
    end

    assert SQLite.close(conn) == :ok
    assert {:ok, conn} = SQLite.open_write(db_path)
    assert SQLite.close(conn) == :ok

    assert meta_value(db_path) == "3"
    tables = table_names(db_path)
    assert "history_runs" in tables
    assert "history_commits" in tables
    assert "history_commit_files" in tables
    assert "history_files" in tables

    {:ok, run_conn} = Exqlite.Sqlite3.open(db_path)

    {:ok, run_stmt} =
      Exqlite.Sqlite3.prepare(run_conn, "SELECT COUNT(*), root FROM runs")

    {:ok, run_rows} = Exqlite.Sqlite3.fetch_all(run_conn, run_stmt)
    Exqlite.Sqlite3.release(run_conn, run_stmt)
    Exqlite.Sqlite3.close(run_conn)
    assert run_rows == [[1, "/r"]]
  end

  test "open_readonly rejects version 1 and version 2 stores with the upgrade message" do
    for version <- ["1", "2"] do
      {_dir, db_path} = fresh_db()
      execute(db_path, "CREATE TABLE meta (key TEXT NOT NULL PRIMARY KEY, value TEXT NOT NULL)")
      execute(db_path, "INSERT INTO meta VALUES ('schema_version', '#{version}')")

      assert SQLite.open_readonly(db_path) ==
               {:error,
                "The store at #{db_path} uses schema version #{version}; this Gamio needs schema version 3. Run gamio collect to upgrade."}
    end
  end

  test "open_readonly accepts a file with no tables as an empty store" do
    {_dir, db_path} = fresh_db()
    File.touch!(db_path)

    assert {:ok, conn} = SQLite.open_readonly(db_path)
    assert SQLite.close(conn) == :ok
  end
end
