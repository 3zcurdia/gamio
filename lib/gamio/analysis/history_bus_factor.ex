defmodule Gamio.Analysis.HistoryBusFactor do
  @moduledoc """
  The `history.bus_factor` analysis: how concentrated authorship is, as a
  risk to the project. Authors are listed by name, never ranked.
  """

  @behaviour Gamio.Analysis

  alias Gamio.Analysis.{Finding, History}

  @impl true
  @spec id() :: String.t()
  def id, do: "history.bus_factor"

  @impl true
  @spec languages() :: [String.t()]
  def languages, do: ["*"]

  @impl true
  @spec describe() :: map()
  def describe do
    %{
      "question" => "How concentrated is authorship, and what risk does it show?",
      "parameters" => [History.since_meta(), History.until_meta(), History.path_meta()]
    }
  end

  @impl true
  @spec run(map(), map()) :: {:ok, [Gamio.Analysis.finding()]} | {:error, String.t()}
  def run(data, params) do
    with {:ok, opts} <- History.prepare(data, params, id(), false) do
      history = opts["history"]
      all = history |> History.in_path_commits(opts["path"]) |> Enum.reject(& &1["merge"])
      recent_since = opts["until"] |> Date.from_iso8601!() |> Date.add(-182) |> Date.to_iso8601()

      metrics = %{
        "window" => History.author_slice(Enum.filter(all, &History.in_window?(&1, opts))),
        "all_time" => History.author_slice(all),
        "recent_6mo" =>
          History.author_slice(
            Enum.filter(all, &(&1["date"] >= recent_since and &1["date"] <= opts["until"]))
          )
      }

      {:ok, [History.read_first_finding(id(), history, opts), finding(metrics, history, opts)]}
    end
  end

  defp finding(metrics, history, opts) do
    window = metrics["window"]
    max_share = window["authors"] |> Enum.map(& &1["share"]) |> Enum.max(fn -> 0.0 end)

    Finding.new(
      "history.bus_factor",
      severity(max_share),
      "Bus factor",
      "Author concentration",
      metrics,
      [],
      rationale(window, max_share, history, opts)
    )
  end

  defp rationale(window, max_share, history, opts) do
    span = Date.diff(Date.from_iso8601!(opts["until"]), Date.from_iso8601!(opts["since"]))
    hint = History.squash_hint(history)

    [
      "The window has #{window["commits"]} non-merge commits by #{window["authors_total"]} authors; " <>
        "#{window["authors_for_50pct"]} of them account for at least half of the commits, " <>
        "and the largest single-author share is #{Float.round(max_share * 100, 1)}%.",
      "Author concentration is a risk to the project, not a ranking of people.",
      if(span < 90, do: "The window is shorter than three months, so bus factor is noisy."),
      "Automated commits and mass refactors can skew shares.",
      if(hint > 0,
        do:
          "#{hint} of the newest 200 commit subjects end with a pull-request number; " <>
            "authorship may reflect whoever merged the pull request."
      )
    ]
    |> Enum.reject(&is_nil/1)
    |> Enum.join(" ")
  end

  defp severity(share) when share >= 0.6, do: "high"
  defp severity(share) when share >= 0.4, do: "medium"
  defp severity(_share), do: "low"
end
