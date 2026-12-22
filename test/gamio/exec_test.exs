defmodule Gamio.ExecTest do
  use ExUnit.Case, async: true

  alias Gamio.Exec
  alias Gamio.Test.Sandbox

  setup do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    %{dir: dir}
  end

  test "run/4 returns the combined output and the exit status", %{dir: dir} do
    exe = Sandbox.write_executable(dir, "prog", "#!/bin/sh\necho out\necho err >&2\nexit 3\n")

    assert {:ok, {output, 3}} = Exec.run(exe, [], dir, 5_000)
    assert output =~ "out"
    assert output =~ "err"
  end

  test "run/4 passes the arguments and the working directory", %{dir: dir} do
    exe = Sandbox.write_executable(dir, "prog", "#!/bin/sh\npwd\necho \"$1|$2\"\n")

    assert {:ok, {output, 0}} = Exec.run(exe, ["a b", "c"], dir, 5_000)
    assert output =~ "a b|c"
    assert output =~ Path.basename(dir)
  end

  test "run/4 replaces invalid UTF-8 in the output", %{dir: dir} do
    exe = Sandbox.write_executable(dir, "prog", "#!/bin/sh\nprintf 'a\\377b'\n")

    assert {:ok, {output, 0}} = Exec.run(exe, [], dir, 5_000)
    assert String.valid?(output)
    assert output == "a\uFFFDb"
  end

  test "run/4 kills the program and the programs it started on timeout", %{dir: dir} do
    marker = Path.join(dir, "child-survived")

    exe =
      Sandbox.write_executable(
        dir,
        "prog",
        "#!/bin/sh\n(sleep 1; touch #{marker}) &\nsleep 5\n"
      )

    assert Exec.run(exe, [], dir, 200) == {:error, :timeout}

    Process.sleep(1_300)
    refute File.exists?(marker)
  end

  test "run/4 reports a program that is not found", %{dir: dir} do
    assert Exec.run("gamio-no-such-program", [], dir, 1_000) == {:error, :not_found}
  end
end
