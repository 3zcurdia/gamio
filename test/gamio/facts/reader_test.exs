defmodule Gamio.Facts.ReaderTest do
  use ExUnit.Case, async: true

  alias Gamio.Facts.Reader
  alias Gamio.Test.Sandbox

  test "read/1 returns the lines of a file" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)

    path = Path.join(dir, "facts.jsonl")
    File.write!(path, "a\nb\n")

    assert Reader.read(path) == {:ok, ["a", "b", ""]}
  end

  test "read/1 returns an error naming the path when the file does not exist" do
    {:error, message} = Reader.read("/definitely/not/here.jsonl")

    assert message =~ "/definitely/not/here.jsonl"
    assert message =~ "no such file or directory"
  end
end
