defmodule Gamio.ExtractTest do
  use ExUnit.Case, async: true

  alias Gamio.Extract
  alias Gamio.Test.Sandbox

  test "detect/2 finds languages from marker files in order" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)

    File.write!(Path.join(dir, "mix.exs"), "")
    File.write!(Path.join(dir, "go.mod"), "")

    assert Extract.detect(dir, nil) == {:ok, ["elixir", "go"]}

    File.rm!(Path.join(dir, "mix.exs"))
    assert Extract.detect(dir, nil) == {:ok, ["go"]}

    File.rm!(Path.join(dir, "go.mod"))

    assert Extract.detect(dir, nil) ==
             {:error,
              "No supported language found in #{dir}: looked for mix.exs (elixir) and go.mod (go)."}
  end

  test "detect/2 honors --language and rejects a bad id" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)

    assert Extract.detect(dir, "go") == {:ok, ["go"]}

    assert Extract.detect(dir, "Go!") ==
             {:error, ~s(Option --language needs a lower-case language id, got "Go!".)}
  end
end

# Sync: this module replaces PATH, which is global to the VM.
defmodule Gamio.ExtractExecutableTest do
  use ExUnit.Case

  alias Gamio.Extract
  alias Gamio.Test.Sandbox

  test "executable/1 returns the path or an error naming the executable" do
    original = System.get_env("PATH")
    on_exit(fn -> System.put_env("PATH", original) end)

    System.put_env("PATH", Sandbox.path_with_git())

    assert Extract.executable("go") ==
             {:error, "No extractor for go: gamio-extract-go was not found on PATH."}

    bin = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(bin) end)
    Sandbox.write_executable(bin, "gamio-extract-go", "#!/bin/sh\nexit 0\n")
    System.put_env("PATH", bin <> ":" <> Sandbox.path_with_git())

    assert {:ok, path} = Extract.executable("go")
    assert String.ends_with?(path, "gamio-extract-go")
  end
end
