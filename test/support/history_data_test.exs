defmodule Gamio.Test.HistoryDataTest do
  use ExUnit.Case, async: true

  alias Gamio.Test.HistoryData

  test "sample/0 carries commits, files and noise cases" do
    history = HistoryData.sample()

    assert history["status"] == "ok"
    assert history["message"] == nil
    assert history["shallow"] == false
    assert length(history["commits"]) == 9
    assert length(history["files"]) == 8
    assert Enum.any?(history["commits"], &(&1["merge"] and &1["files"] == []))
    assert Enum.any?(history["commits"], &(&1["subject"] == "fix crash in a"))
    assert "lib/gone.ex" not in history["files"]
    assert "mix.lock" in history["files"]
  end
end
