defmodule Gamio.Image.GraphvizTest do
  # The tests replace PATH, which the whole VM shares.
  use ExUnit.Case, async: false

  alias Gamio.Image.Graphviz
  alias Gamio.Test.Sandbox

  @source "digraph { a -> b; }"

  setup do
    dir = Sandbox.tmp_dir()
    path = System.get_env("PATH")

    on_exit(fn ->
      System.put_env("PATH", path)
      File.rm_rf!(dir)
    end)

    %{dir: dir, target: Path.join(dir, "new/picture.svg")}
  end

  # Puts a program named dot in front of PATH.
  defp fake_dot(dir, script) do
    bin = Path.join(dir, "bin")
    File.mkdir_p!(bin)
    File.write!(Path.join(bin, "dot"), "#!/bin/sh\n" <> script)
    File.chmod!(Path.join(bin, "dot"), 0o755)
    System.put_env("PATH", bin <> ":" <> System.get_env("PATH"))
  end

  test "dot writes the source without any program", %{dir: dir} do
    System.put_env("PATH", dir)
    target = Path.join(dir, "new/graph.dot")

    assert Graphviz.write(@source, target, "dot") == :ok
    assert File.read!(target) == @source
  end

  test "svg and png store what the program drew", %{dir: dir, target: target} do
    fake_dot(dir, ~S(echo "$@" > picture; cat graph.dot >> picture))

    assert Graphviz.write(@source, target, "svg") == :ok
    assert File.read!(target) == "-Tsvg -o picture graph.dot\n" <> @source
    assert Graphviz.write(@source, target, "png") == :ok
    assert File.read!(target) =~ "-Tpng -Gdpi=144"
  end

  test "a failing program is an error and leaves an older picture alone", context do
    fake_dot(context.dir, "echo 'syntax error'; echo more; exit 3")
    File.mkdir_p!(Path.dirname(context.target))
    File.write!(context.target, "old")

    assert Graphviz.write(@source, context.target, "svg") ==
             {:error, "Graphviz failed with status 3: syntax error"}

    assert File.read!(context.target) == "old"
  end

  test "a missing program is an error that names the way out", %{dir: dir, target: target} do
    System.put_env("PATH", dir)

    assert Graphviz.write(@source, target, "svg") ==
             {:error,
              "The Graphviz program dot was not found on PATH. Install Graphviz, or write a dot file, which does not need it."}

    refute File.exists?(target)
  end

  test "an unwritable target is an error", %{dir: dir} do
    File.write!(Path.join(dir, "file"), "")
    target = Path.join(dir, "file/graph.dot")
    assert {:error, "Cannot write " <> _reason} = Graphviz.write(@source, target, "dot")
  end
end
