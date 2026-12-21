defmodule Gamio.Store.SQLite.ReaderTest do
  use ExUnit.Case

  alias Gamio.Store.SQLite.Reader
  alias Gamio.Store.SQLite.Writer
  alias Gamio.Test.Sandbox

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
    execute(db_path, "UPDATE meta SET value = '2' WHERE key = 'schema_version'")

    assert Reader.list_runs(db_path, 20) ==
             {:error,
              ~s{The store at #{db_path} uses schema version 2, newer than this Gamio supports (1).}}
  end

  test "list_runs returns an empty list for an empty store" do
    {_dir, db_path} = fresh_db()
    File.touch!(db_path)

    assert Reader.list_runs(db_path, 20) == {:ok, %{runs: [], total: 0}}
  end
end
