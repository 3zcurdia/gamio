defmodule Gamio.AnalysisTest do
  use ExUnit.Case, async: true

  test "declares the four analysis callbacks" do
    assert Enum.sort(Gamio.Analysis.behaviour_info(:callbacks)) ==
             [describe: 0, id: 0, languages: 0, run: 2]
  end
end
