defmodule Gamio.Test.ExtractHelpersTest do
  use ExUnit.Case, async: true

  alias Gamio.Test.{ExtractHelpers, Sandbox}

  test "assert_removed/2 passes once the directories are gone" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)

    task =
      Task.async(fn ->
        Process.sleep(50)
        File.rm_rf!(dir)
      end)

    assert ExtractHelpers.assert_removed([dir]) == :ok
    Task.await(task)
  end

  test "assert_removed/2 fails naming a directory that stays" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)

    error = assert_raise ExUnit.AssertionError, fn -> ExtractHelpers.assert_removed([dir], 0) end
    assert error.message == "extractor temp dirs left behind: #{inspect([dir])}"
  end
end
