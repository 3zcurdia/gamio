defmodule Gamio.Commands.CollectTest do
  use ExUnit.Case

  alias Gamio.Test.Sandbox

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

  defp call(root, opts \\ %{}) do
    Gamio.API.run("collect", [], Map.merge(%{"cwd" => root, "root" => root}, opts))
  end

  defp fixture_body(name) do
    fixture = Sandbox.fixture(name)

    "#!/bin/sh\ncat #{fixture} > \"$4\"\nexit 0\n"
  end

  defp track(root) do
    {_out, 0} = System.cmd("git", ["add", "-A"], cd: root)
    Sandbox.commit(root)
  end

  test "fails naming the executable when go.mod has no extractor" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)
    File.write!(Path.join(root, "go.mod"), "module x\n")
    track(root)

    assert with_path(nil, fn -> call(root) end) ==
             {:error, "No extractor for go: gamio-extract-go was not found on PATH."}
  end

  test "names the markers when the directory has none" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)

    assert call(root) ==
             {:error,
              "No supported language found in #{root}: looked for mix.exs (elixir) and go.mod (go)."}
  end

  test "fails whole when one language has no extractor" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)
    File.write!(Path.join(root, "mix.exs"), "defmodule Sample do end\n")
    File.write!(Path.join(root, "go.mod"), "module sample\n")
    track(root)

    bin = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(bin) end)
    Sandbox.write_executable(bin, "gamio-extract-elixir", "#!/bin/sh\nexit 0\n")

    with_path(bin, fn ->
      {:error, message} = call(root)
      assert message == "No extractor for go: gamio-extract-go was not found on PATH."
    end)
  end

  test "looks for gamio-extract-elixir for a mix.exs and stores the run when it exits 0" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)
    File.write!(Path.join(root, "mix.exs"), "defmodule Sample do end\n")
    track(root)

    bin = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(bin) end)

    Sandbox.write_executable(
      bin,
      "gamio-extract-elixir",
      fixture_body("valid_v1.jsonl")
    )

    with_path(bin, fn ->
      assert {:ok, %{data: data}} = call(root)
      assert data["run_id"] == 1
      assert data["counts"]["unit"] == 2
      assert File.exists?(Path.join(root, ".gamio/facts.db"))
    end)
  end

  test "records the start before the extractor runs and the finish after it" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)
    File.write!(Path.join(root, "mix.exs"), "defmodule Sample do end\n")
    track(root)

    bin = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(bin) end)
    fixture = Sandbox.fixture("valid_v1.jsonl")
    body = "#!/bin/sh\nsleep 1\ncat #{fixture} > \"$4\"\nexit 0\n"
    Sandbox.write_executable(bin, "gamio-extract-elixir", body)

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
    File.write!(Path.join(root, "mix.exs"), "defmodule Sample do end\n")
    track(root)

    bin = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(bin) end)

    exe =
      Sandbox.write_executable(
        bin,
        "gamio-extract-elixir",
        "#!/bin/sh\necho boom: no such tool >&2\nexit 3\n"
      )

    with_path(bin, fn ->
      assert {:error, message} = call(root)

      assert message ==
               "The extractor for \"elixir\" (#{exe}) exited with status 3: boom: no such tool"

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

  test "refuses a directory that is not a repository" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)

    assert call(dir) == {:error, "The root #{dir} is not a git repository."}
  end

  test "refuses a repository with no commit" do
    dir = Sandbox.git_repo_without_commit()
    on_exit(fn -> File.rm_rf!(dir) end)

    assert call(dir) == {:error, "The root #{dir} has no commit yet."}
  end

  test "writes the store under the root by default and honors --db" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)
    File.write!(Path.join(root, "mix.exs"), "defmodule Sample do end\n")
    track(root)

    bin = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(bin) end)

    Sandbox.write_executable(
      bin,
      "gamio-extract-elixir",
      fixture_body("valid_v1.jsonl")
    )

    with_path(bin, fn ->
      assert {:ok, _data} = call(root)
      assert File.exists?(Path.join(root, ".gamio/facts.db"))
    end)

    root_two = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root_two) end)
    File.write!(Path.join(root_two, "mix.exs"), "defmodule Sample do end\n")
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
    File.write!(Path.join(root, "mix.exs"), "defmodule Sample do end\n")
    track(root)

    bin = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(bin) end)

    Sandbox.write_executable(
      bin,
      "gamio-extract-elixir",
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
    File.write!(Path.join(root, "mix.exs"), "defmodule Sample do end\n")
    track(root)

    bin = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(bin) end)

    Sandbox.write_executable(
      bin,
      "gamio-extract-elixir",
      fixture_body("failed_phase.jsonl")
    )

    with_path(bin, fn ->
      assert {:error, message} = call(root)
      assert message == ~s(Cannot collect: phase "beam" failed: compiled files are missing)
      refute File.exists?(Path.join(root, ".gamio/facts.db"))
    end)
  end

  test "errors on an unknown option" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)

    assert call(root, %{"nope" => "1"}) ==
             {:error, ~s(Unknown option --nope for command "collect".)}
  end

  test "errors on an invalid --language" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)

    assert call(root, %{"language" => "Go!"}) ==
             {:error, ~s(Option --language needs a lower-case language id, got "Go!".)}
  end
end
