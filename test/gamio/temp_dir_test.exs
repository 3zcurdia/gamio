defmodule Gamio.TempDirTest do
  use ExUnit.Case, async: true

  alias Gamio.TempDir
  alias Gamio.Test.Sandbox

  setup do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    %{dir: dir}
  end

  test "create/1 makes a new empty directory and its missing parents", %{dir: dir} do
    prefix = Path.join(dir, "missing/parent/x-")

    assert {:ok, first} = TempDir.create(prefix)
    assert {:ok, second} = TempDir.create(prefix)

    assert String.starts_with?(first, prefix)
    assert first != second
    assert File.ls!(first) == []
  end

  test "create/1 returns the reason when the parent cannot be created", %{dir: dir} do
    blocker = Path.join(dir, "file")
    File.write!(blocker, "x")

    assert {:error, _reason} = TempDir.create(Path.join(blocker, "x-"))
  end

  test "create/1 skips a name that another program already holds", %{dir: dir} do
    prefix = Path.join(dir, "x-")
    next = System.unique_integer([:positive, :monotonic])
    held = for n <- 1..5, do: "#{prefix}#{System.pid()}-#{next + n}"
    Enum.each(held, &File.mkdir!/1)

    assert {:ok, path} = TempDir.create(prefix)
    assert path not in held
  end

  test "extractor runs of separate gamio programs never share a directory", %{dir: dir} do
    elixir = System.find_executable("elixir")
    ebin = Application.app_dir(:gamio, "ebin")

    script =
      ~s|{:ok, %{dir: dir}} = Gamio.Extract.Runner.start([], "/"); IO.write(dir)|

    dirs =
      1..3
      |> Enum.map(fn _program ->
        Task.async(fn ->
          args = ["-pa", ebin, "-e", script]
          {path, 0} = System.cmd(elixir, args, env: [{"TMPDIR", dir}])
          path
        end)
      end)
      |> Task.await_many(30_000)

    assert length(Enum.uniq(dirs)) == 3
    assert Enum.all?(dirs, &File.dir?/1)
  end
end
