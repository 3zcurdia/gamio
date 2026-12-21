defmodule Gamio.Git.CLITest do
  use ExUnit.Case

  alias Gamio.Git.CLI
  alias Gamio.Test.Sandbox

  test "ensure_clean/1 accepts a clean repository and returns the sha" do
    dir = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(dir) end)

    {expected, 0} = System.cmd("git", ["rev-parse", "HEAD"], cd: dir)

    assert CLI.ensure_clean(dir) == {:ok, String.trim(expected)}
  end

  test "ensure_clean/1 reports a dirty tree naming the changed paths" do
    dir = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(dir) end)

    File.mkdir_p!(Path.join(dir, "lib"))
    File.write!(Path.join(dir, "lib/a.ex"), "x")
    File.write!(Path.join(dir, "lib/b.ex"), "x")

    assert CLI.ensure_clean(dir) ==
             {:error, "The root #{dir} has uncommitted changes: lib/a.ex, lib/b.ex."}
  end

  test "ensure_clean/1 reports a directory that is not a git repository" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)

    assert CLI.ensure_clean(dir) == {:error, "The root #{dir} is not a git repository."}
  end

  test "ensure_clean/1 reports a repository with no commit yet" do
    dir = Sandbox.git_repo_without_commit()
    on_exit(fn -> File.rm_rf!(dir) end)

    assert CLI.ensure_clean(dir) == {:error, "The root #{dir} has no commit yet."}
  end

  test "ensure_clean/1 reports a directory that does not exist" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    path = Path.join(dir, "missing")

    assert CLI.ensure_clean(path) == {:error, "The root #{path} does not exist."}
  end

  test "head/1 returns the commit hash of a repository" do
    dir = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(dir) end)

    {expected, 0} = System.cmd("git", ["rev-parse", "HEAD"], cd: dir)

    assert CLI.head(dir) == {:ok, String.trim(expected)}
  end

  test "head/1 reports the same reasons as ensure_clean/1" do
    plain = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(plain) end)
    no_commit = Sandbox.git_repo_without_commit()
    on_exit(fn -> File.rm_rf!(no_commit) end)

    assert CLI.head(plain) == {:error, "is not a git repository"}
    assert CLI.head(no_commit) == {:error, "has no commit yet"}
  end
end
