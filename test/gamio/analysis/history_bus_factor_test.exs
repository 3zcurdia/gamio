defmodule Gamio.Analysis.HistoryBusFactorTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.HistoryBusFactor
  alias Gamio.Test.AnalysisData

  test "reports window, all-time and recent six-month shares without ranking people" do
    assert {:ok, [read_first, finding]} = HistoryBusFactor.run(AnalysisData.sample(), %{})

    assert finding["id"] == "history.bus_factor"
    assert finding["severity"] == "medium"
    assert finding["title"] == "Bus factor"
    assert finding["subject"] == "Author concentration"
    assert finding["evidence"] == []

    assert finding["metrics"] == %{
             "window" => %{
               "commits" => 7,
               "authors_total" => 3,
               "authors_for_50pct" => 2,
               "authors" => [
                 %{"author" => "Alice", "commits" => 2, "share" => 0.286},
                 %{"author" => "Bob", "commits" => 3, "share" => 0.429},
                 %{"author" => "Carol", "commits" => 2, "share" => 0.286}
               ]
             },
             "all_time" => %{
               "commits" => 8,
               "authors_total" => 3,
               "authors_for_50pct" => 2,
               "authors" => [
                 %{"author" => "Alice", "commits" => 3, "share" => 0.375},
                 %{"author" => "Bob", "commits" => 3, "share" => 0.375},
                 %{"author" => "Carol", "commits" => 2, "share" => 0.25}
               ]
             },
             "recent_6mo" => %{
               "commits" => 6,
               "authors_total" => 3,
               "authors_for_50pct" => 1,
               "authors" => [
                 %{"author" => "Alice", "commits" => 2, "share" => 0.333},
                 %{"author" => "Bob", "commits" => 3, "share" => 0.5},
                 %{"author" => "Carol", "commits" => 1, "share" => 0.167}
               ]
             },
             "evidence_total" => 0
           }

    assert finding["rationale"] ==
             "The window has 7 non-merge commits by 3 authors; 2 of them account for at least half of the commits, and the largest single-author share is 42.9%. Author concentration is a risk to the project, not a ranking of people. Automated commits and mass refactors can skew shares. 1 of the newest 200 commit subjects end with a pull-request number; authorship may reflect whoever merged the pull request."

    refute finding["rationale"] =~ "Alice"
    assert read_first["id"] == "history.bus_factor:read_first"
  end

  test "adds the short-window caveat and handles a single-author window" do
    assert {:ok, [_read_first, finding]} =
             HistoryBusFactor.run(AnalysisData.sample(), %{
               "since" => "2026-12-01",
               "until" => "2026-12-15"
             })

    assert finding["severity"] == "high"

    assert finding["metrics"]["window"] == %{
             "commits" => 1,
             "authors_total" => 1,
             "authors_for_50pct" => 1,
             "authors" => [%{"author" => "Bob", "commits" => 1, "share" => 1.0}]
           }

    assert finding["rationale"] =~ "the largest single-author share is 100.0%."

    assert finding["rationale"] =~
             "The window is shorter than three months, so bus factor is noisy."
  end

  test "adds the pull-request caveat only when recent subjects end with a PR number" do
    history = AnalysisData.sample()["history"]

    commits =
      Enum.map(history["commits"], fn commit ->
        if commit["subject"] == "update docs (#42)",
          do: %{commit | "subject" => "update docs"},
          else: commit
      end)

    data = put_in(AnalysisData.sample(), ["history", "commits"], commits)
    assert {:ok, [_, finding]} = HistoryBusFactor.run(data, %{})
    refute finding["rationale"] =~ "pull-request number"
  end

  test "catalog metadata declares the question, parameters and languages" do
    assert HistoryBusFactor.id() == "history.bus_factor"
    assert HistoryBusFactor.languages() == ["*"]
    desc = HistoryBusFactor.describe()
    assert desc["question"] == "How concentrated is authorship, and what risk does it show?"
    assert Enum.map(desc["parameters"], & &1["name"]) == ["since", "until", "path"]
  end
end
