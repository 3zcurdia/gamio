defmodule Gamio.Store.SQLite.SchemaTest do
  use ExUnit.Case

  alias Gamio.Store.SQLite
  alias Gamio.Store.SQLite.Schema
  alias Gamio.Test.Sandbox

  @tables ~w(meta runs run_sources phase_results phase_counts source_toolchains edge_kinds groups group_edges units unit_attributes symbols edges unresolved)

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

  test "open_write creates the schema and records schema_version 1" do
    {_dir, db_path} = fresh_db()

    assert {:ok, conn} = SQLite.open_write(db_path)
    assert meta_value(db_path) == "1"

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
    execute(db_path, "UPDATE meta SET value = '2' WHERE key = 'schema_version'")

    assert SQLite.open_readonly(db_path) ==
             {:error,
              ~s{The store at #{db_path} uses schema version 2, newer than this Gamio supports (1).}}
  end

  test "open_readonly reports the path when the file does not exist" do
    {dir, _db_path} = fresh_db()
    missing = Path.join(dir, "none.db")

    assert SQLite.open_readonly(missing) ==
             {:error, ~s(No store at #{missing}. Run gamio collect first.)}
  end

  test "open_readonly accepts a file with no tables as an empty store" do
    {_dir, db_path} = fresh_db()
    File.touch!(db_path)

    assert {:ok, conn} = SQLite.open_readonly(db_path)
    assert SQLite.close(conn) == :ok
  end
end
