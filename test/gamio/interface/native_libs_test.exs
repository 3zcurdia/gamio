defmodule Gamio.Interface.NativeLibsTest do
  use ExUnit.Case, async: true

  alias Gamio.Interface.NativeLibs
  alias Gamio.Test.Sandbox

  test "ensure/0 is a no-op when exqlite is on disk" do
    assert NativeLibs.ensure() == :ok
  end

  test "target_dir/0 points under the user cache for this Gamio version" do
    expected =
      Path.join(
        to_string(:filename.basedir(:user_cache, "gamio")),
        "exqlite-" <> to_string(Mix.Project.config()[:version])
      )

    assert NativeLibs.target_dir() == expected
  end

  test "archive_section/1 picks the zip section" do
    {:ok, {_name, bin}} = :zip.create(~c"mem.zip", [{~c"a.ex", "x"}], [:memory])

    assert {:ok, bin2} =
             NativeLibs.archive_section([{~c"other", "not a zip"}, {~c"archive", bin}])

    assert bin2 == bin

    assert NativeLibs.archive_section([{~c"other", "not a zip"}]) ==
             {:error, "Cannot load exqlite: the escript has no archive section."}
  end

  test "extract/2 writes the exqlite tree with executable priv files and ignores other entries" do
    {:ok, {_name, bin}} =
      :zip.create(
        ~c"mem.zip",
        [
          {~c"exqlite/ebin/exqlite.app", "app"},
          {~c"exqlite/priv/sqlite3_nif.so", "nif"},
          {~c"other.ex", "y"}
        ],
        [:memory]
      )

    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    target = Path.join(dir, "out")

    assert :ok = NativeLibs.extract(bin, target)
    assert File.read!(Path.join(target, "exqlite/ebin/exqlite.app")) == "app"
    assert File.read!(Path.join(target, "exqlite/priv/sqlite3_nif.so")) == "nif"
    refute File.exists?(Path.join(target, "other.ex"))

    stat = File.stat!(Path.join(target, "exqlite/priv/sqlite3_nif.so"))
    assert Bitwise.band(stat.mode, 0o100) != 0

    assert :ok = NativeLibs.extract(bin, target)
  end

  test "extract/2 returns an error for an archive that is not a zip" do
    target = Path.join(Sandbox.tmp_dir(), "exqlite-test")
    on_exit(fn -> File.rm_rf!(Path.dirname(target)) end)

    assert {:error, "Cannot load exqlite: extraction failed: " <> _reason} =
             NativeLibs.extract("not a zip archive", target)
  end

  test "extract/2 returns an error when the target cannot be created" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    blocker = Path.join(dir, "file")
    File.write!(blocker, "x")
    {:ok, {_name, archive}} = :zip.create(~c"a.zip", [{~c"exqlite/priv/lib", "x"}], [:memory])

    assert {:error, "Cannot load exqlite: extraction failed: " <> _reason} =
             NativeLibs.extract(archive, Path.join(blocker, "exqlite-test"))
  end
end
