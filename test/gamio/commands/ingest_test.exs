defmodule Gamio.Commands.IngestTest do
  use ExUnit.Case, async: true

  alias Gamio.Git.CLI
  alias Gamio.Store.SQLite
  alias Gamio.Test.Sandbox

  @fact_tables ~w(run_sources phase_results phase_counts source_toolchains edge_kinds groups group_edges units unit_attributes symbols edges unresolved)

  setup do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)
    Process.put(:ingest_root, root)

    cwd = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(cwd) end)

    %{root: root, cwd: cwd}
  end

  defp call(fixture_name, cwd, extra_opts \\ %{}) do
    root = Process.get(:ingest_root)

    Gamio.API.run(
      "ingest",
      [Sandbox.fixture(fixture_name)],
      Map.merge(%{"cwd" => cwd, "root" => root}, extra_opts)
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

  defp create_store(db_path) do
    {:ok, conn} = SQLite.open_write(db_path)
    :ok = SQLite.close(conn)
  end

  test "ingest stores every record type and reports the run id and counts", %{
    root: root,
    cwd: cwd
  } do
    assert {:ok, %{data: data, warnings: []}} = call("valid_v1.jsonl", cwd)

    assert data["run_id"] == 1

    assert data["counts"] == %{
             "phase" => 2,
             "edge_kind" => 2,
             "group" => 1,
             "group_edge" => 1,
             "unit" => 2,
             "symbol" => 3,
             "edge" => 2,
             "unresolved" => 1,
             "coverage" => 0,
             "issue" => 0
           }

    assert data["root"] == root
    assert data["git_sha"] != ""

    db = Path.join(cwd, ".gamio/facts.db")

    assert rows(db, "SELECT COUNT(*) FROM runs", []) == [[1]]
    assert rows(db, "SELECT COUNT(*) FROM run_sources", []) == [[1]]
    assert rows(db, "SELECT COUNT(*) FROM source_toolchains", []) == [[2]]
    assert rows(db, "SELECT COUNT(*) FROM phase_results", []) == [[2]]
    assert rows(db, "SELECT COUNT(*) FROM phase_counts", []) == [[2]]
    assert rows(db, "SELECT COUNT(*) FROM edge_kinds", []) == [[2]]
    assert rows(db, "SELECT COUNT(*) FROM groups", []) == [[1]]
    assert rows(db, "SELECT COUNT(*) FROM group_edges", []) == [[1]]
    assert rows(db, "SELECT COUNT(*) FROM units", []) == [[2]]
    assert rows(db, "SELECT COUNT(*) FROM unit_attributes", []) == [[2]]
    assert rows(db, "SELECT COUNT(*) FROM symbols", []) == [[3]]
    assert rows(db, "SELECT COUNT(*) FROM edges", []) == [[2]]
    assert rows(db, "SELECT COUNT(*) FROM unresolved", []) == [[1]]
  end

  test "ingesting twice leaves run 1 unchanged", %{root: root, cwd: cwd} do
    assert {:ok, _data} = call("valid_v1.jsonl", cwd)
    assert {:ok, _data} = call("valid_v1.jsonl", cwd)

    db = Path.join(cwd, ".gamio/facts.db")
    assert rows(db, "SELECT COUNT(*) FROM runs", []) == [[2]]

    for table <- @fact_tables do
      run_one = Enum.map(rows(db, "SELECT * FROM #{table} WHERE run_id = 1", []), &tl/1)
      run_two = Enum.map(rows(db, "SELECT * FROM #{table} WHERE run_id = 2", []), &tl/1)

      assert run_one == run_two, "table #{table} differs between run 1 and run 2"
    end

    [sha_one, sha_two] = rows(db, "SELECT git_sha FROM runs ORDER BY id", [])
    assert sha_one == sha_two

    {:ok, head} = CLI.head(root)
    assert sha_one == [head]
  end

  test "rejects an unknown schema_version naming the version and leaves the store unchanged", %{
    cwd: cwd
  } do
    db = Path.join(cwd, ".gamio/facts.db")
    create_store(db)

    assert call("unknown_version.jsonl", cwd) ==
             {:error,
              ~s(facts file line 1: unknown schema_version 2; this Gamio reads schema_version 1.)}

    assert rows(db, "SELECT COUNT(*) FROM runs", []) == [[0]]
  end

  test "rejects a missing required field naming the line", %{cwd: cwd} do
    assert call("missing_field.jsonl", cwd) ==
             {:error, ~s(facts file line 2: record "unit" is missing the required field "kind".)}
  end

  test "rejects a reference to an undefined unit naming the line", %{cwd: cwd} do
    assert call("dangling_reference.jsonl", cwd) ==
             {:error,
              ~s(facts file line 2: symbol.unit refers to unit "Missing.Module" that the file does not define.)}
  end

  test "a phase reported failed rejects the whole file", %{cwd: cwd} do
    assert call("failed_phase.jsonl", cwd) ==
             {:error,
              ~s(Cannot ingest the facts file: phase "beam" failed: compiled files are missing)}

    refute File.exists?(Path.join(cwd, ".gamio/facts.db"))
  end

  test "a skipped phase is stored with ok: true", %{cwd: cwd} do
    assert {:ok, %{data: data}} = call("valid_v1.jsonl", cwd)

    assert [source] = data["sources"]

    assert %{
             "name" => "beam",
             "status" => "skipped",
             "message" => "no compiled files",
             "counts" => %{}
           } in source[
             "phases"
           ]
  end

  test "unknown record types and fields are stored with warnings", %{cwd: cwd} do
    assert {:ok, %{data: data, warnings: warnings}} = call("unknown_record_and_field.jsonl", cwd)

    assert warnings == [
             ~s{ignored 1 record(s) of unknown type "mystery".},
             ~s{ignored unknown field "unit.arity_hint" (1 records).}
           ]

    assert data["counts"]["unit"] == 1
  end

  test "refuses a root with uncommitted changes", %{root: root, cwd: cwd} do
    File.write!(Path.join(root, "scratch.ex"), "x")

    assert {:error, message} = call("valid_v1.jsonl", cwd)
    assert message =~ "has uncommitted changes"
  end

  test "refuses a root that is not a git repository", %{cwd: cwd} do
    plain = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(plain) end)

    assert call("valid_v1.jsonl", cwd, %{"root" => plain}) ==
             {:error, "The root #{plain} is not a git repository."}
  end

  test "refuses a repository with no commit yet", %{cwd: cwd} do
    no_commit = Sandbox.git_repo_without_commit()
    on_exit(fn -> File.rm_rf!(no_commit) end)

    assert call("valid_v1.jsonl", cwd, %{"root" => no_commit}) ==
             {:error, "The root #{no_commit} has no commit yet."}
  end

  test "writes the store to the current directory by default and to --db when given", %{cwd: cwd} do
    assert {:ok, _data} = call("valid_v1.jsonl", cwd)
    assert File.exists?(Path.join(cwd, ".gamio/facts.db"))

    cwd_two = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(cwd_two) end)
    root_two = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root_two) end)
    other_dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(other_dir) end)
    other = Path.join(other_dir, "other.db")

    assert {:ok, _data} = call("valid_v1.jsonl", cwd_two, %{"root" => root_two, "db" => other})

    assert File.exists?(other)
    refute File.exists?(Path.join(cwd_two, ".gamio/facts.db"))
  end

  test "creates .gamio/.gitignore and keeps git status clean", %{root: root} do
    assert {:ok, _data} = call("valid_v1.jsonl", root)

    assert File.read!(Path.join(root, ".gamio/.gitignore")) == "*\n"
    assert System.cmd("git", ["status", "--porcelain"], cd: root) == {"", 0}
  end

  test "errors on a missing facts file", %{root: root, cwd: cwd} do
    {:error, message} =
      Gamio.API.run("ingest", [Path.join(cwd, "nope.jsonl")], %{"cwd" => cwd, "root" => root})

    assert message =~ ": no such file or directory."
  end

  test "errors on an unknown option", %{cwd: cwd} do
    assert call("valid_v1.jsonl", cwd, %{"nope" => "1"}) ==
             {:error, ~s(Unknown option --nope for command "ingest". Valid options: db, root.)}
  end

  test "takes the header.root as the recorded root and --root overrides it", %{
    root: root,
    cwd: cwd
  } do
    fixture = Sandbox.fixture("valid_v1.jsonl")

    assert Gamio.API.run("ingest", [fixture], %{"cwd" => cwd}) ==
             {:error, "The root /tmp/gamio-fixture-root does not exist."}

    assert {:ok, _data} = call("valid_v1.jsonl", cwd)

    db = Path.join(cwd, ".gamio/facts.db")
    assert rows(db, "SELECT root FROM runs", []) == [[root]]
  end

  test "an integer that does not fit in 64 bits fails and stores nothing", %{root: root, cwd: cwd} do
    file = Path.join(cwd, "big.jsonl")
    fixture = File.read!(Sandbox.fixture("valid_v1.jsonl"))
    big = Regex.replace(~r/"loc": ?\d+/, fixture, ~s("loc":9223372036854775808))
    assert big != fixture
    File.write!(file, big)

    assert Gamio.API.run("ingest", [file], %{"cwd" => cwd, "root" => root}) ==
             {:error,
              "Cannot store the run: the integer 9223372036854775808 does not fit in 64 bits."}

    assert rows(Path.join(cwd, ".gamio/facts.db"), "SELECT id FROM runs", []) == []
  end
end
