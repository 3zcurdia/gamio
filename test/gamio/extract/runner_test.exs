defmodule Gamio.Extract.RunnerTest do
  use ExUnit.Case, async: true

  alias Gamio.Extract.Runner
  alias Gamio.Test.Sandbox

  test "start/2 runs every extractor and returns the facts file paths" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)
    bin = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(bin) end)
    fixture = Sandbox.fixture("valid_v1.jsonl")
    body = "#!/bin/sh\ncat #{fixture} > \"$4\"\nexit 0\n"
    go_exe = Sandbox.write_executable(bin, "gamio-extract-go", body)
    elixir_exe = Sandbox.write_executable(bin, "gamio-extract-elixir", body)
    out_dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(out_dir) end)

    assert {:ok, %{paths: paths, dir: dir}} =
             Runner.start([{"go", go_exe}, {"elixir", elixir_exe}], root, dir: out_dir)

    assert dir == out_dir
    assert String.starts_with?(File.read!(paths["go"]), ~s({"record":"header"))
    assert String.starts_with?(File.read!(paths["elixir"]), ~s({"record":"header"))
  end

  test "start/2 fails with the captured output when an extractor exits non-zero and removes the directory" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)
    bin = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(bin) end)

    exe =
      Sandbox.write_executable(
        bin,
        "gamio-extract-go",
        "#!/bin/sh\necho boom: no such tool >&2\nexit 3\n"
      )

    out_dir = Sandbox.tmp_dir()

    assert Runner.start([{"go", exe}], root, dir: out_dir) ==
             {:error,
              "The extractor for \"go\" (#{exe}) exited with status 3: boom: no such tool"}

    refute File.dir?(out_dir)
  end

  test "start/2 keeps the whole captured output and replaces invalid UTF-8" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)
    bin = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(bin) end)

    exe =
      Sandbox.write_executable(
        bin,
        "gamio-extract-go",
        "#!/bin/sh\nhead -c 3000 /dev/zero | tr '\\000' x\nprintf '\\377'\nexit 2\n"
      )

    out_dir = Sandbox.tmp_dir()
    expected_output = String.duplicate("x", 3000) <> "\uFFFD"

    assert Runner.start([{"go", exe}], root, dir: out_dir) ==
             {:error,
              "The extractor for \"go\" (#{exe}) exited with status 2: #{expected_output}"}
  end

  test "start/2 times out after the given timeout" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)
    bin = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(bin) end)

    exe =
      Sandbox.write_executable(bin, "gamio-extract-go", "#!/bin/sh\nsleep 5\nexit 0\n")

    out_dir = Sandbox.tmp_dir()

    assert Runner.start([{"go", exe}], root, timeout: 1, dir: out_dir) ==
             {:error, "The extractor for \"go\" (#{exe}) timed out after 1 seconds."}
  end

  test "start/2 returns an error when the facts directory cannot be created" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    blocker = Path.join(dir, "file")
    File.write!(blocker, "x")
    out_dir = Path.join(blocker, "facts")

    assert Runner.start([{"go", "/bin/true"}], dir, dir: out_dir) ==
             {:error, "Cannot create the extractor directory #{out_dir}: not a directory."}
  end

  test "start/2 names an executable that cannot be found and removes its directory" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    out_dir = Path.join(dir, "facts")

    assert Runner.start([{"go", "gamio-no-such-program"}], dir, dir: out_dir) ==
             {:error, "The extractor for \"go\" (gamio-no-such-program) cannot be run."}

    refute File.exists?(out_dir)
  end

  test "cleanup/1 removes the temporary directory" do
    dir = Sandbox.tmp_dir()
    File.write!(Path.join(dir, "x.jsonl"), "x")

    Runner.cleanup(dir)
    refute File.dir?(dir)
  end
end
