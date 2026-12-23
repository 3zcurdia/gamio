defmodule Gamio.Commands.RunsTest do
  use ExUnit.Case, async: true

  alias Gamio.Git.CLI
  alias Gamio.Store.SQLite.Writer
  alias Gamio.Test.Sandbox

  defp parsed_file do
    "test/fixtures/facts/valid_v1.jsonl"
    |> File.read!()
    |> String.split("\n")
    |> Gamio.Facts.parse()
    |> elem(1)
  end

  defp seed(
         db_path,
         root,
         git_sha,
         started \\ "2026-12-11T10:00:00Z",
         finished \\ "2026-12-11T10:00:01Z"
       ) do
    Writer.write_run(
      db_path,
      %{
        root: root,
        git_sha: git_sha,
        started_at: started,
        finished_at: finished
      },
      [parsed_file()]
    )
  end

  defp call(db, cwd) do
    Gamio.API.run("runs", [], %{"cwd" => cwd, "db" => db})
  end

  defp execute(db_path, sql) do
    {:ok, conn} = Exqlite.Sqlite3.open(db_path)
    :ok = Exqlite.Sqlite3.execute(conn, sql)
    Exqlite.Sqlite3.close(conn)
  end

  test "lists runs newest first with id, times, root, git sha, languages and stale" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)
    db_dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(db_dir) end)
    db = Path.join(db_dir, "facts.db")
    {:ok, sha} = CLI.head(root)

    seed(db, root, sha)
    seed(db, root, sha)

    assert {:ok, %{data: data, warnings: []}} = call(db, root)
    assert data["total"] == 2
    assert length(data["runs"]) == 2

    [first, second] = data["runs"]

    assert first["id"] == 2
    assert first["stale"] == false
    assert first["languages"] == ["elixir"]
    assert first["root"] == root
    assert first["git_sha"] == sha
    assert Map.has_key?(first, "started_at")
    assert Map.has_key?(first, "finished_at")
    assert second["id"] == 1
  end

  test "applies the limit and reports the total" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)
    db_dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(db_dir) end)
    db = Path.join(db_dir, "facts.db")
    {:ok, sha} = CLI.head(root)

    seed(db, root, sha)
    seed(db, root, sha)

    assert {:ok, %{data: data}} =
             Gamio.API.run("runs", [], %{"cwd" => root, "db" => db, "limit" => "1"})

    assert data["total"] == 2
    assert length(data["runs"]) == 1
  end

  test "marks a run stale after a new commit" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)
    db_dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(db_dir) end)
    db = Path.join(db_dir, "facts.db")
    {:ok, sha} = CLI.head(root)

    seed(db, root, sha)
    Sandbox.commit(root)

    assert {:ok, %{data: data}} = call(db, root)
    assert hd(data["runs"])["stale"] == true
  end

  test "sets stale to null and warns when the root cannot be read" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)
    db_dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(db_dir) end)
    db = Path.join(db_dir, "facts.db")
    {:ok, sha} = CLI.head(root)

    seed(db, root, sha)
    File.rm_rf!(root)

    assert {:ok, %{data: data, warnings: warnings}} = call(db, Sandbox.tmp_dir())
    assert hd(data["runs"])["stale"] == nil
    assert warnings == ["could not read HEAD in #{root}: the directory does not exist."]
  end

  test "errors when there is no store naming the path" do
    tmp = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(tmp) end)
    path = Path.join(tmp, "none.db")

    assert call(path, tmp) == {:error, "No store at #{path}. Run gamio collect first."}
  end

  test "errors when the file is not a Gamio store" do
    tmp = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(tmp) end)
    path = Path.join(tmp, "facts.db")
    execute(path, "CREATE TABLE other (x)")

    assert call(path, tmp) == {:error, "The file at #{path} is not a Gamio store."}
  end

  test "lists no runs for an empty store" do
    tmp = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(tmp) end)
    db = Path.join(tmp, "facts.db")
    File.touch!(db)

    assert {:ok, %{data: %{"runs" => [], "total" => 0}, warnings: []}} = call(db, tmp)
  end

  test "errors on an unknown option" do
    tmp = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(tmp) end)

    assert Gamio.API.run("runs", [], %{"cwd" => tmp, "verbose" => "1"}) ==
             {:error, ~s(Unknown option --verbose for command "runs". Valid options: db, limit.)}
  end
end
