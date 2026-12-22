defmodule Gamio.Analysis.HistoryBugClustersTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.HistoryBugClusters
  alias Gamio.Test.AnalysisData

  test "lists bug-fix files and risk overlap ordered by churn times bug-fix commits" do
    assert {:ok, [read_first, finding]} = HistoryBugClusters.run(AnalysisData.sample(), %{})

    assert finding == %{
             "id" => "history.bug_clusters",
             "severity" => "medium",
             "title" => "Bug-fix clusters",
             "subject" => "Bug-fix clusters",
             "metrics" => %{
               "bugfix_top" => [
                 %{"file" => "lib/b.ex", "bugfixes" => 2},
                 %{"file" => "lib/a.ex", "bugfixes" => 1}
               ],
               "bugfix_total" => 2,
               "risk_overlap" => [
                 %{"file" => "lib/b.ex", "churn" => 4, "bugfixes" => 2, "score" => 8},
                 %{"file" => "lib/a.ex", "churn" => 3, "bugfixes" => 1, "score" => 3}
               ],
               "risk_overlap_total" => 2,
               "evidence_total" => 2
             },
             "evidence" => [
               %{"file" => "lib/a.ex", "line" => nil},
               %{"file" => "lib/b.ex", "line" => nil}
             ],
             "rationale" =>
               "2 files appear in both the churn and bug-fix lists; bug-fix subjects match fix, bug, broken, hotfix or regression ignoring case."
           }

    assert read_first["id"] == "history.bug_clusters:read_first"
    assert length(read_first["metrics"]["files"]) == 4
  end

  test "each list holds at most 20 files and carries its total" do
    files = for n <- 1..25, do: "lib/f#{String.pad_leading(Integer.to_string(n), 2, "0")}.ex"

    commits =
      Enum.map(files, fn file ->
        %{
          "hash" => "h-" <> file,
          "author" => "Dana",
          "date" => "2026-06-01",
          "subject" => "fix " <> file,
          "merge" => false,
          "files" => [file]
        }
      end)

    history = %{
      "status" => "ok",
      "message" => nil,
      "shallow" => false,
      "commits" => commits,
      "files" => files
    }

    assert {:ok, [_read_first, finding]} = HistoryBugClusters.run(%{"history" => history}, %{})
    assert length(finding["metrics"]["bugfix_top"]) == 20
    assert finding["metrics"]["bugfix_total"] == 25
    assert length(finding["metrics"]["risk_overlap"]) == 20
    assert finding["metrics"]["risk_overlap_total"] == 25
    assert hd(finding["metrics"]["bugfix_top"]) == %{"file" => "lib/f01.ex", "bugfixes" => 1}
    assert length(finding["evidence"]) == 20
    assert finding["metrics"]["evidence_total"] == 20
    assert finding["severity"] == "low"
  end

  test "invalid parameters and missing history fail" do
    assert HistoryBugClusters.run(AnalysisData.sample(), %{"limit" => 5}) ==
             {:error,
              ~s{Unknown parameter "limit" for analysis "history.bug_clusters". Valid parameters: since, until, path.}}

    assert HistoryBugClusters.run(AnalysisData.sample(), %{"until" => "nope"}) ==
             {:error,
              ~s{Analysis "history.bug_clusters" parameter "until" needs a YYYY-MM-DD date.}}

    assert HistoryBugClusters.run(%{"history" => nil}, %{}) ==
             {:error,
              ~s{Analysis "history.bug_clusters" needs git history, but the run has none. Run gamio collect in a git repository.}}
  end

  test "catalog metadata declares the question, parameters and languages" do
    assert HistoryBugClusters.id() == "history.bug_clusters"
    assert HistoryBugClusters.languages() == ["*"]
    desc = HistoryBugClusters.describe()
    assert desc["question"] == "Which files collect bug-fix commits and risk overlap?"
    assert Enum.map(desc["parameters"], & &1["name"]) == ["since", "until", "path"]
  end
end
