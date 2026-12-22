defmodule Gamio.Analysis.HistoryMomentumTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.HistoryMomentum
  alias Gamio.Test.AnalysisData

  test "counts monthly commits in the window, empty months included, and all-time first and last dates" do
    assert {:ok, [read_first, finding]} = HistoryMomentum.run(AnalysisData.sample(), %{})

    assert finding == %{
             "id" => "history.momentum",
             "severity" => "low",
             "title" => "Project momentum",
             "subject" => "Commit activity",
             "metrics" => %{
               "monthly_commits" => [
                 %{"month" => "2025-12", "commits" => 0},
                 %{"month" => "2026-01", "commits" => 0},
                 %{"month" => "2026-02", "commits" => 0},
                 %{"month" => "2026-03", "commits" => 0},
                 %{"month" => "2026-04", "commits" => 0},
                 %{"month" => "2026-05", "commits" => 1},
                 %{"month" => "2026-06", "commits" => 0},
                 %{"month" => "2026-07", "commits" => 1},
                 %{"month" => "2026-08", "commits" => 1},
                 %{"month" => "2026-09", "commits" => 1},
                 %{"month" => "2026-10", "commits" => 1},
                 %{"month" => "2026-11", "commits" => 1},
                 %{"month" => "2026-12", "commits" => 2}
               ],
               "first_commit" => "2024-01-10",
               "last_commit" => "2026-12-10",
               "window_commits" => 8,
               "evidence_total" => 0
             },
             "evidence" => [],
             "rationale" =>
               "The window has 8 commits over 13 months, 6 of them without commits; the first commit is 2024-01-10 and the last is 2026-12-10."
           }

    assert read_first["id"] == "history.momentum:read_first"
  end

  test "adds the short-window caveat and validates parameters" do
    assert {:ok, [_, finding]} =
             HistoryMomentum.run(AnalysisData.sample(), %{
               "since" => "2026-11-01",
               "until" => "2026-12-15"
             })

    assert finding["metrics"]["monthly_commits"] == [
             %{"month" => "2026-11", "commits" => 1},
             %{"month" => "2026-12", "commits" => 2}
           ]

    assert finding["metrics"]["first_commit"] == "2024-01-10"
    assert finding["metrics"]["last_commit"] == "2026-12-10"

    assert finding["rationale"] =~
             "The window is shorter than three months, so momentum is noisy."

    assert HistoryMomentum.run(AnalysisData.sample(), %{"until" => "2026/12/15"}) ==
             {:error, ~s{Analysis "history.momentum" parameter "until" needs a YYYY-MM-DD date.}}

    assert HistoryMomentum.run(%{"history" => nil}, %{}) ==
             {:error,
              ~s{Analysis "history.momentum" needs git history, but the run has none. Run gamio collect in a git repository.}}
  end

  test "catalog metadata declares the question, parameters and languages" do
    assert HistoryMomentum.id() == "history.momentum"
    assert HistoryMomentum.languages() == ["*"]
    desc = HistoryMomentum.describe()
    assert desc["question"] == "How has commit activity changed over time?"
    assert Enum.map(desc["parameters"], & &1["name"]) == ["since", "until", "path"]
  end
end
