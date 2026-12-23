defmodule Gamio.Test.SandboxTest do
  use ExUnit.Case, async: true

  alias Gamio.Test.Sandbox

  test "tmp_dir/0 returns a fresh directory that exists" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)

    assert File.dir?(dir)
  end

  test "git_repo/0 returns a repository with one clean commit" do
    dir = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(dir) end)

    {out, 0} = System.cmd("git", ["rev-parse", "HEAD"], cd: dir)
    refute String.trim(out) == ""
    {out, 0} = System.cmd("git", ["status", "--porcelain"], cd: dir)
    assert out == ""
  end
end
