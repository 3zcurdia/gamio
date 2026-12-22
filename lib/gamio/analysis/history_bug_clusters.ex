defmodule Gamio.Analysis.HistoryBugClusters do
  @moduledoc """
  The `history.bug_clusters` analysis: the shared read-first finding, then
  one finding with the files that collect bug-fix commits and their overlap
  with churn. Each list holds at most 20 files and carries its total.
  """

  @behaviour Gamio.Analysis

  alias Gamio.Analysis.{Finding, History}

  @list_cap 20

  @impl true
  @spec id() :: String.t()
  def id, do: "history.bug_clusters"

  @impl true
  @spec languages() :: [String.t()]
  def languages, do: ["*"]

  @impl true
  @spec describe() :: map()
  def describe do
    %{
      "question" => "Which files collect bug-fix commits and risk overlap?",
      "parameters" => [
        History.since_meta(),
        History.until_meta(),
        History.path_meta()
      ]
    }
  end

  @impl true
  @spec run(map(), map()) :: {:ok, [Gamio.Analysis.finding()]} | {:error, String.t()}
  def run(data, params) do
    with {:ok, opts} <- History.prepare(data, params, id(), false) do
      history = opts["history"]
      churn = History.churn_counts(history, opts)
      bugs = History.bugfix_counts(history, opts)

      bugfix =
        bugs
        |> Enum.sort_by(fn {file, count} -> {-count, file} end)
        |> Enum.map(fn {file, count} -> %{"file" => file, "bugfixes" => count} end)

      overlap =
        bugs
        |> Enum.filter(fn {file, _count} -> Map.has_key?(churn, file) end)
        |> Enum.map(fn {file, count} ->
          %{
            "file" => file,
            "churn" => churn[file],
            "bugfixes" => count,
            "score" => churn[file] * count
          }
        end)
        |> Enum.sort_by(&{-&1["score"], &1["file"]})

      {:ok, [History.read_first_finding(id(), history, opts), finding(bugfix, overlap)]}
    end
  end

  defp finding(bugfix, overlap) do
    max_score = overlap |> Enum.map(& &1["score"]) |> Enum.max(fn -> 0 end)
    bugfix_top = Enum.take(bugfix, @list_cap)
    overlap_top = Enum.take(overlap, @list_cap)
    evidence = Enum.map(bugfix_top ++ overlap_top, &%{"file" => &1["file"], "line" => nil})
    noun = if length(overlap) == 1, do: "file appears", else: "files appear"

    metrics = %{
      "bugfix_top" => bugfix_top,
      "bugfix_total" => length(bugfix),
      "risk_overlap" => overlap_top,
      "risk_overlap_total" => length(overlap)
    }

    Finding.new(
      "history.bug_clusters",
      severity(max_score),
      "Bug-fix clusters",
      "Bug-fix clusters",
      metrics,
      evidence,
      "#{length(overlap)} #{noun} in both the churn and bug-fix lists; " <>
        "bug-fix subjects match fix, bug, broken, hotfix or regression ignoring case."
    )
  end

  defp severity(score) when score >= 20, do: "high"
  defp severity(score) when score >= 5, do: "medium"
  defp severity(_score), do: "low"
end
