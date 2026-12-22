defmodule Gamio.Analysis.HistoryFirefightingTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.HistoryFirefighting
  alias Gamio.Test.AnalysisData

  test "counts subject matches, caps examples at 15 and calls small counts unreliable" do
    assert {:ok, [read_first, finding]} = HistoryFirefighting.run(AnalysisData.sample(), %{})

    assert finding == %{
             "id" => "history.firefighting",
             "severity" => "low",
             "title" => "Firefighting commits",
             "subject" => "Emergency and revert commits",
             "metrics" => %{
               "count" => 2,
               "examples" => [
                 %{"hash" => "c08", "date" => "2026-12-10", "subject" => "emergency patch"},
                 %{"hash" => "c04", "date" => "2026-09-05", "subject" => "hotfix urgent rollback"}
               ],
               "window_commits" => 8,
               "evidence_total" => 0
             },
             "evidence" => [],
             "rationale" =>
               "Only 2 commits in the window match revert, hotfix, emergency or rollback; this signal is unreliable and does not prove the project is stable."
           }

    assert read_first["id"] == "history.firefighting:read_first"
  end

  test "reports a reliable count with at most 15 examples" do
    commits = AnalysisData.sample()["history"]["commits"]

    extra =
      for n <- 1..20 do
        day = String.pad_leading(Integer.to_string(n), 2, "0")

        %{
          "hash" => "x" <> day,
          "author" => "Dave",
          "date" => "2026-12-" <> day,
          "subject" => "revert change #{n}",
          "merge" => false,
          "files" => ["lib/a.ex"]
        }
      end

    data = put_in(AnalysisData.sample(), ["history", "commits"], commits ++ extra)
    assert {:ok, [_, finding]} = HistoryFirefighting.run(data, %{})
    assert finding["metrics"]["count"] == 22
    assert length(finding["metrics"]["examples"]) == 15
    assert hd(finding["metrics"]["examples"])["hash"] == "x20"
    assert finding["severity"] == "high"

    assert finding["rationale"] ==
             "22 commits in the window match revert, hotfix, emergency or rollback; commit-message-based signals depend on message discipline."
  end

  test "catalog metadata declares the question, parameters and languages" do
    assert HistoryFirefighting.id() == "history.firefighting"
    assert HistoryFirefighting.languages() == ["*"]
    desc = HistoryFirefighting.describe()
    assert desc["question"] == "How many emergency or revert commits appear in the window?"
    assert Enum.map(desc["parameters"], & &1["name"]) == ["since", "until", "path"]
  end
end
