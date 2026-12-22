defmodule Gamio.Analysis.HistoryFirefighting do
  @moduledoc "The `history.firefighting` analysis: revert, hotfix, emergency and rollback commits in the window."

  @behaviour Gamio.Analysis

  alias Gamio.Analysis.{Finding, History}

  @impl true
  @spec id() :: String.t()
  def id, do: "history.firefighting"

  @impl true
  @spec languages() :: [String.t()]
  def languages, do: ["*"]

  @impl true
  @spec describe() :: map()
  def describe do
    %{
      "question" => "How many emergency or revert commits appear in the window?",
      "parameters" => [History.since_meta(), History.until_meta(), History.path_meta()]
    }
  end

  @impl true
  @spec run(map(), map()) :: {:ok, [Gamio.Analysis.finding()]} | {:error, String.t()}
  def run(data, params) do
    with {:ok, opts} <- History.prepare(data, params, id(), false) do
      history = opts["history"]
      matches = History.firefighting_commits(history, opts)

      window_commits =
        history
        |> History.in_path_commits(opts["path"])
        |> Enum.count(&History.in_window?(&1, opts))

      examples =
        matches
        |> Enum.take(15)
        |> Enum.map(&%{"hash" => &1["hash"], "date" => &1["date"], "subject" => &1["subject"]})

      metrics = %{
        "count" => length(matches),
        "examples" => examples,
        "window_commits" => window_commits
      }

      {:ok, [History.read_first_finding(id(), history, opts), finding(metrics)]}
    end
  end

  defp finding(metrics) do
    count = metrics["count"]

    rationale =
      if count <= 2 do
        "Only #{count} commits in the window match revert, hotfix, emergency or rollback; " <>
          "this signal is unreliable and does not prove the project is stable."
      else
        "#{count} commits in the window match revert, hotfix, emergency or rollback; " <>
          "commit-message-based signals depend on message discipline."
      end

    Finding.new(
      "history.firefighting",
      severity(count),
      "Firefighting commits",
      "Emergency and revert commits",
      metrics,
      [],
      rationale
    )
  end

  defp severity(count) when count >= 6, do: "high"
  defp severity(count) when count >= 3, do: "medium"
  defp severity(_count), do: "low"
end
