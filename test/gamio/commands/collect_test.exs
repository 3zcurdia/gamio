defmodule Gamio.Commands.CollectTest do
  use ExUnit.Case, async: true

  import Gamio.Test.CollectHelpers

  alias Gamio.Store.SQLite
  alias Gamio.Test.{ElixirProject, Sandbox}

  test "names the markers when the directory has none" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)

    assert call(root) ==
             {:error,
              "No supported language found in #{root}: looked for mix.exs (elixir) and go.mod (go)."}
  end

  test "collect runs the built-in elixir extractor on a generated project and stores the run" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)
    ElixirProject.single_project(root)
    ElixirProject.compile_project(root)
    ElixirProject.track(root)

    assert {:ok, %{data: data}} = call(root)
    assert data["run_id"] == 1

    assert data["counts"] == %{
             "phase" => 8,
             "edge_kind" => 8,
             "group" => 1,
             "group_edge" => 0,
             "unit" => 6,
             "symbol" => 9,
             "edge" => 0,
             "unresolved" => 0,
             "coverage" => 0,
             "issue" => 0
           }

    [source] = data["sources"]

    assert Enum.map(source["phases"], & &1["status"]) ==
             ["ok", "skipped", "skipped", "skipped", "ok", "ok", "ok", "ok"]

    assert File.exists?(Path.join(root, ".gamio/facts.db"))
  end

  test "errors on an unknown option" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)

    assert call(root, %{"nope" => "1"}) ==
             {:error,
              ~s(Unknown option --nope for command "collect". Valid options: coverage, credo-json, db, include-deps, language, phases, root.)}
  end

  test "errors on an invalid --language" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)

    assert call(root, %{"language" => "Go!"}) ==
             {:error, ~s(Option --language needs a lower-case language id, got "Go!".)}
  end

  test "collect stores an umbrella project's groups" do
    root = generated(:umbrella_project, true)

    assert {:ok, %{data: data}} = call(root)
    assert data["counts"]["group"] == 2
    assert data["counts"]["group_edge"] == 1
    assert data["counts"]["unit"] == 2
    assert data["counts"]["symbol"] == 2
  end

  test "an unknown or duplicate phase fails naming the valid phases" do
    root = generated(:single_project, false)

    for value <- ["bogus", "source,source", ""] do
      assert call(root, %{"phases" => value}) ==
               {:error,
                "Option --phases needs a comma-separated subset of " <>
                  ~s(source, beam, groups, xref, tests, coverage, credo, ecto, got "#{value}".)}
    end

    refute File.exists?(db_path(root))
  end

  test "a bad include-deps value fails naming true or false" do
    root = generated(:single_project, false)

    assert call(root, %{"include-deps" => "yes"}) ==
             {:error, ~s(Option --include-deps needs "true" or "false", got "yes".)}

    refute File.exists?(db_path(root))
  end

  test "phases on a mixed-language project fails naming the languages" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)
    File.write!(Path.join(root, "mix.exs"), "defmodule Sample do end\n")
    File.write!(Path.join(root, "go.mod"), "module sample\n")
    track(root)

    assert call(root, %{"phases" => "source"}) ==
             {:error,
              "Options --phases, --include-deps, --coverage and --credo-json apply only to elixir, but the detected languages are elixir, go."}

    refute File.exists?(db_path(root))
  end

  test "collect upgrades a version 1 store keeping its runs" do
    root = generated(:single_project, false)
    db = db_path(root)
    File.mkdir_p!(Path.dirname(db))

    {:ok, conn} = SQLite.open_write(db)

    for sql <- [
          "DROP TABLE history_commit_files",
          "DROP TABLE history_commits",
          "DROP TABLE history_files",
          "DROP TABLE history_runs",
          "DROP TABLE coverage",
          "DROP TABLE issues",
          "ALTER TABLE edge_kinds DROP COLUMN dependency",
          "UPDATE meta SET value = '1' WHERE key = 'schema_version'",
          "INSERT INTO runs (id, root, git_sha, started_at, finished_at) VALUES (1, '/old', 'oldsha', '2026-12-20T10:00:00Z', '2026-12-20T10:00:01Z')"
        ] do
      :ok = Exqlite.Sqlite3.execute(conn, sql)
    end

    :ok = Exqlite.Sqlite3.close(conn)

    assert {:ok, %{data: %{"run_id" => 2}}} = call(root)

    {:ok, read_conn} = Exqlite.Sqlite3.open(db, mode: :readonly)

    query_one = fn sql ->
      {:ok, stmt} = Exqlite.Sqlite3.prepare(read_conn, sql)
      {:ok, rows} = Exqlite.Sqlite3.fetch_all(read_conn, stmt)
      Exqlite.Sqlite3.release(read_conn, stmt)
      rows
    end

    assert query_one.("SELECT value FROM meta WHERE key = 'schema_version'") == [["3"]]

    tables =
      query_one.("SELECT name FROM sqlite_master WHERE type = 'table'")
      |> Enum.map(fn [name] -> name end)

    assert "coverage" in tables
    assert "issues" in tables
    assert "history_runs" in tables
    assert query_one.("SELECT root, git_sha FROM runs WHERE id = 1") == [["/old", "oldsha"]]

    Exqlite.Sqlite3.close(read_conn)
  end
end

# Sync: these tests replace PATH (and one deletes an env var), which is global to the VM.
defmodule Gamio.Commands.CollectPathTest do
  use ExUnit.Case

  import Gamio.Test.CollectHelpers

  alias Gamio.Commands.Collect
  alias Gamio.Store.SQLite.Reader
  alias Gamio.Test.Sandbox

  defmodule FailingHistoryGit do
    @moduledoc false
    @behaviour Gamio.Ports.Git

    alias Gamio.Git.CLI

    @impl true
    def ensure_clean(root), do: CLI.ensure_clean(root)

    @impl true
    def head(root), do: CLI.head(root)

    @impl true
    def history(_root),
      do:
        {:error, %{status: "failed", message: "git history failed: timed out after 120 seconds."}}
  end

  defp with_path(bin_dir, fun) do
    original = System.get_env("PATH")
    on_exit(fn -> System.put_env("PATH", original) end)

    system = Sandbox.path_with_git() <> ":/bin:/usr/bin"

    prefix =
      if bin_dir do
        bin_dir <> ":" <> system
      else
        system
      end

    System.put_env("PATH", prefix)
    fun.()
  end

  defp fixture_body(name) do
    fixture = Sandbox.fixture(name)

    "#!/bin/sh\ncat #{fixture} > \"$4\"\nexit 0\n"
  end

  test "fails naming the executable when go.mod has no extractor" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)
    File.write!(Path.join(root, "go.mod"), "module x\n")
    track(root)

    assert with_path(nil, fn -> call(root) end) ==
             {:error, "No extractor for go: gamio-extract-go was not found on PATH."}
  end

  test "fails whole when one language has no extractor" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)
    File.write!(Path.join(root, "mix.exs"), "defmodule Sample do end\n")
    File.write!(Path.join(root, "go.mod"), "module sample\n")
    track(root)

    with_path(nil, fn ->
      {:error, message} = call(root)
      assert message == "No extractor for go: gamio-extract-go was not found on PATH."
    end)
  end

  test "records the start before the extractor runs and the finish after it" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)
    File.write!(Path.join(root, "go.mod"), "module sample\n")
    track(root)

    bin = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(bin) end)
    fixture = Sandbox.fixture("valid_v1.jsonl")
    body = "#!/bin/sh\nsleep 1\ncat #{fixture} > \"$4\"\nexit 0\n"
    Sandbox.write_executable(bin, "gamio-extract-go", body)

    with_path(bin, fn ->
      assert {:ok, _result} = call(root)

      assert {:ok, %{data: %{"runs" => [run]}}} =
               Gamio.API.run("runs", [], %{"cwd" => root})

      {:ok, started, 0} = DateTime.from_iso8601(run["started_at"])
      {:ok, finished, 0} = DateTime.from_iso8601(run["finished_at"])
      assert DateTime.diff(finished, started, :millisecond) >= 1_000
    end)
  end

  test "fails with the captured output when the extractor exits non-zero and stores nothing" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)
    File.write!(Path.join(root, "go.mod"), "module sample\n")
    track(root)

    bin = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(bin) end)

    exe =
      Sandbox.write_executable(
        bin,
        "gamio-extract-go",
        "#!/bin/sh\necho boom: no such tool >&2\nexit 3\n"
      )

    with_path(bin, fn ->
      assert {:error, message} = call(root)

      assert message ==
               "The extractor for \"go\" (#{exe}) exited with status 3: boom: no such tool"

      refute File.exists?(Path.join(root, ".gamio/facts.db"))
    end)
  end

  test "refuses a dirty tree and runs no extractor" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)
    File.write!(Path.join(root, "mix.exs"), "defmodule Sample do end\n")
    track(root)
    File.write!(Path.join(root, "scratch.ex"), "x")

    bin = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(bin) end)
    Sandbox.write_executable(bin, "gamio-extract-elixir", "#!/bin/sh\nexit 0\n")

    with_path(bin, fn ->
      assert call(root) == {:error, "The root #{root} has uncommitted changes: scratch.ex."}
    end)
  end

  test "collect in a non-git directory skips history and still stores the run" do
    root = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(root) end)
    File.write!(Path.join(root, "go.mod"), "module sample\n")
    bin = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(bin) end)
    Sandbox.write_executable(bin, "gamio-extract-go", fixture_body("valid_v1.jsonl"))

    with_path(bin, fn ->
      assert {:ok, %{data: data, warnings: warnings}} = call(root)

      assert warnings == [
               "No coverage data was collected; coverage is stored as absent for this run."
             ]

      assert data["git_sha"] == ""

      assert data["history"] == %{
               "status" => "skipped",
               "message" => "not a git repository",
               "counts" => %{"commit" => 0, "file" => 0}
             }

      assert data["sources"] != []
      assert File.exists?(Path.join(root, ".gamio/facts.db"))
    end)
  end

  test "collect in a repository with no commit skips history and stores the run" do
    root = Sandbox.git_repo_without_commit()
    on_exit(fn -> File.rm_rf!(root) end)
    File.write!(Path.join(root, "go.mod"), "module sample\n")
    bin = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(bin) end)
    Sandbox.write_executable(bin, "gamio-extract-go", fixture_body("valid_v1.jsonl"))

    with_path(bin, fn ->
      assert {:ok, %{data: data}} = call(root)
      assert data["git_sha"] == ""
      assert data["history"]["status"] == "skipped"
      assert data["history"]["message"] == "has no commit yet"
      assert data["history"]["counts"] == %{"commit" => 0, "file" => 0}
    end)
  end

  test "collect stores history commits and touched files" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)
    File.write!(Path.join(root, "go.mod"), "module sample\n")
    File.mkdir_p!(Path.join(root, "lib"))
    File.write!(Path.join(root, "lib/sample.ex"), "x\n")
    track(root)
    bin = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(bin) end)
    Sandbox.write_executable(bin, "gamio-extract-go", fixture_body("valid_v1.jsonl"))

    with_path(bin, fn ->
      assert {:ok, %{data: data}} = call(root)
      assert data["history"]["status"] == "ok"
      assert data["history"]["message"] == nil
      assert data["history"]["counts"] == %{"commit" => 1, "file" => 2}
      db = Path.join(root, ".gamio/facts.db")
      assert {:ok, snapshot} = Reader.analysis_data(db, 1)
      assert snapshot["history"]["status"] == "ok"
      assert length(snapshot["history"]["commits"]) == 1
      latest = Enum.find(snapshot["history"]["commits"], &(&1["subject"] == "second"))
      assert latest["files"] == ["go.mod", "lib/sample.ex"]
    end)
  end

  test "collect in a shallow clone warns that history is incomplete" do
    parent = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(parent) end)
    source = Path.join(parent, "source")
    dest = Path.join(parent, "shallow")
    File.mkdir_p!(source)
    {_out, 0} = System.cmd("git", ["init", "-q", "-b", "main"], cd: source)
    File.write!(Path.join(source, "go.mod"), "module sample\n")
    {_out, 0} = System.cmd("git", ["add", "-A"], cd: source)

    {_out, 0} =
      System.cmd(
        "git",
        [
          "-c",
          "user.name=Test",
          "-c",
          "user.email=test@example.com",
          "commit",
          "-q",
          "-m",
          "initial"
        ],
        cd: source
      )

    {_out, 0} = System.cmd("git", ["clone", "-q", "--depth", "1", "file://#{source}", dest])
    bin = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(bin) end)
    Sandbox.write_executable(bin, "gamio-extract-go", fixture_body("valid_v1.jsonl"))

    with_path(bin, fn ->
      assert {:ok, %{data: data, warnings: warnings}} = call(dest)
      assert data["history"]["status"] == "ok"
      assert data["history"]["message"] == "shallow clone: history is incomplete"
      assert data["history"]["counts"] == %{"commit" => 1, "file" => 1}

      assert warnings == [
               "No coverage data was collected; coverage is stored as absent for this run.",
               "The git history in #{dest} is incomplete: the repository is a shallow clone."
             ]

      db = Path.join(dest, ".gamio/facts.db")
      assert {:ok, snapshot} = Reader.analysis_data(db, 1)
      assert snapshot["history"]["shallow"] == true
    end)
  end

  test "writes the store under the root by default and honors --db" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)
    File.write!(Path.join(root, "go.mod"), "module sample\n")
    track(root)

    bin = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(bin) end)

    Sandbox.write_executable(
      bin,
      "gamio-extract-go",
      fixture_body("valid_v1.jsonl")
    )

    with_path(bin, fn ->
      assert {:ok, _data} = call(root)
      assert File.exists?(Path.join(root, ".gamio/facts.db"))
    end)

    root_two = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root_two) end)
    File.write!(Path.join(root_two, "go.mod"), "module sample\n")
    track(root_two)

    other_dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(other_dir) end)
    other = Path.join(other_dir, "other.db")

    with_path(bin, fn ->
      assert {:ok, _data} = call(root_two, %{"db" => other})
      assert File.exists?(other)
      refute File.exists?(Path.join(root_two, ".gamio/facts.db"))
    end)
  end

  test "creates .gamio/.gitignore and keeps git status clean" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)
    File.write!(Path.join(root, "go.mod"), "module sample\n")
    track(root)

    bin = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(bin) end)

    Sandbox.write_executable(
      bin,
      "gamio-extract-go",
      fixture_body("valid_v1.jsonl")
    )

    with_path(bin, fn ->
      assert {:ok, _data} = call(root)
    end)

    assert File.read!(Path.join(root, ".gamio/.gitignore")) == "*\n"
    assert System.cmd("git", ["status", "--porcelain"], cd: root) == {"", 0}
  end

  test "a phase reported failed rejects the collect" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)
    File.write!(Path.join(root, "go.mod"), "module sample\n")
    track(root)

    bin = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(bin) end)

    Sandbox.write_executable(
      bin,
      "gamio-extract-go",
      fixture_body("failed_phase.jsonl")
    )

    with_path(bin, fn ->
      assert {:error, message} = call(root)
      assert message == ~s(Cannot collect: phase "beam" failed: compiled files are missing)
      refute File.exists?(Path.join(root, ".gamio/facts.db"))
    end)
  end

  test "a runtime.exs needing a missing env var fails naming the variable" do
    root = generated(:runtime_project, false)
    previous = System.get_env("GAMIO_TEST_MISSING_ENV")
    System.delete_env("GAMIO_TEST_MISSING_ENV")

    on_exit(fn ->
      if previous, do: System.put_env("GAMIO_TEST_MISSING_ENV", previous)
    end)

    assert {:error, message} = call(root)

    assert String.starts_with?(
             message,
             ~s{The extractor for "elixir" (mix) exited with status 1: }
           )

    assert String.contains?(message, "GAMIO_TEST_MISSING_ENV")
    refute File.exists?(db_path(root))
  end

  test "collect records a failed history phase and warns with its whole message" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)
    File.write!(Path.join(root, "go.mod"), "module sample\n")
    track(root)
    bin = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(bin) end)
    Sandbox.write_executable(bin, "gamio-extract-go", fixture_body("valid_v1.jsonl"))
    adapters = [store: Gamio.Store.SQLite, git: FailingHistoryGit]

    with_path(bin, fn ->
      assert {:ok, %{data: data, warnings: warnings}} =
               Collect.run([], %{"cwd" => root, "root" => root}, adapters)

      assert data["history"] == %{
               "status" => "failed",
               "message" => "git history failed: timed out after 120 seconds.",
               "counts" => %{"commit" => 0, "file" => 0}
             }

      assert warnings == [
               "No coverage data was collected; coverage is stored as absent for this run.",
               "The git history in #{root} could not be read: git history failed: timed out after 120 seconds."
             ]
    end)
  end
end
