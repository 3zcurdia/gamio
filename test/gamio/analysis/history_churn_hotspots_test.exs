defmodule Gamio.Analysis.HistoryChurnHotspotsTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.HistoryChurnHotspots
  alias Gamio.Test.AnalysisData

  test "starts with read-first, then ranks every live file in the window" do
    assert {:ok, findings} = HistoryChurnHotspots.run(AnalysisData.sample(), %{})

    assert Enum.map(findings, & &1["subject"]) ==
             ["Read first", "lib/b.ex", "lib/a.ex", "lib/c.ex", "docs/guide.md"]

    assert Enum.map(findings, & &1["id"]) == [
             "history.churn_hotspots:read_first",
             "history.churn_hotspots:lib/b.ex",
             "history.churn_hotspots:lib/a.ex",
             "history.churn_hotspots:lib/c.ex",
             "history.churn_hotspots:docs/guide.md"
           ]

    assert Enum.at(findings, 1) == %{
             "id" => "history.churn_hotspots:lib/b.ex",
             "severity" => "low",
             "title" => "Churn hotspot",
             "subject" => "lib/b.ex",
             "metrics" => %{"commits" => 4, "evidence_total" => 1},
             "evidence" => [%{"file" => "lib/b.ex", "line" => nil}],
             "rationale" => "lib/b.ex was touched by 4 commits in the window."
           }

    assert List.last(findings)["rationale"] ==
             "docs/guide.md was touched by 1 commit in the window."

    assert length(hd(findings)["metrics"]["files"]) == 4
  end

  test "accepts limit but returns every finding, because analyze applies the limit" do
    assert HistoryChurnHotspots.run(AnalysisData.sample(), %{"limit" => 2}) ==
             HistoryChurnHotspots.run(AnalysisData.sample(), %{})
  end

  test "path and window parameters narrow the ranking" do
    assert {:ok, findings} = HistoryChurnHotspots.run(AnalysisData.sample(), %{"path" => "lib"})

    assert Enum.map(findings, & &1["subject"]) == [
             "Read first",
             "lib/b.ex",
             "lib/a.ex",
             "lib/c.ex"
           ]

    assert {:ok, windowed} =
             HistoryChurnHotspots.run(AnalysisData.sample(), %{
               "since" => "2026-09-01",
               "until" => "2026-10-31"
             })

    assert Enum.map(windowed, & &1["subject"]) == ["Read first", "lib/b.ex"]
    assert List.last(windowed)["metrics"] == %{"commits" => 2, "evidence_total" => 1}
  end

  test "invalid parameters and missing history are refused with exact messages" do
    assert HistoryChurnHotspots.run(AnalysisData.sample(), %{"nope" => 1}) ==
             {:error,
              ~s{Unknown parameter "nope" for analysis "history.churn_hotspots". Valid parameters: since, until, path, limit.}}

    assert HistoryChurnHotspots.run(%{"history" => nil}, %{}) ==
             {:error,
              ~s{Analysis "history.churn_hotspots" needs git history, but the run has none. Run gamio collect in a git repository.}}
  end

  test "catalog metadata declares the question, parameters and languages" do
    assert HistoryChurnHotspots.id() == "history.churn_hotspots"
    assert HistoryChurnHotspots.languages() == ["*"]
    desc = HistoryChurnHotspots.describe()
    assert desc["question"] == "Which files changed most in the window?"
    assert Enum.map(desc["parameters"], & &1["name"]) == ["since", "until", "path", "limit"]
  end
end
