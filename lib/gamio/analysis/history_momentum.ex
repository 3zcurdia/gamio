defmodule Gamio.Analysis.HistoryMomentum do
  @moduledoc "The `history.momentum` analysis: commits per month in the window and the first and last commit dates."

  @behaviour Gamio.Analysis

  alias Gamio.Analysis.{Finding, History}

  @impl true
  @spec id() :: String.t()
  def id, do: "history.momentum"

  @impl true
  @spec languages() :: [String.t()]
  def languages, do: ["*"]

  @impl true
  @spec describe() :: map()
  def describe do
    %{
      "question" => "How has commit activity changed over time?",
      "parameters" => [History.since_meta(), History.until_meta(), History.path_meta()]
    }
  end

  @impl true
  @spec run(map(), map()) :: {:ok, [Gamio.Analysis.finding()]} | {:error, String.t()}
  def run(data, params) do
    with {:ok, opts} <- History.prepare(data, params, id(), false) do
      history = opts["history"]
      path_commits = History.in_path_commits(history, opts["path"])
      window_commits = Enum.filter(path_commits, &History.in_window?(&1, opts))
      counts = Enum.frequencies_by(window_commits, &String.slice(&1["date"], 0, 7))

      monthly =
        Enum.map(History.months(opts["since"], opts["until"]), fn month ->
          %{"month" => month, "commits" => Map.get(counts, month, 0)}
        end)

      dates = Enum.map(path_commits, & &1["date"])

      metrics = %{
        "monthly_commits" => monthly,
        "first_commit" => Enum.min(dates, fn -> nil end),
        "last_commit" => Enum.max(dates, fn -> nil end),
        "window_commits" => length(window_commits)
      }

      {:ok, [History.read_first_finding(id(), history, opts), finding(metrics, opts)]}
    end
  end

  defp finding(metrics, opts) do
    monthly = metrics["monthly_commits"]
    empty = Enum.count(monthly, &(&1["commits"] == 0))
    span = Date.diff(Date.from_iso8601!(opts["until"]), Date.from_iso8601!(opts["since"]))

    rationale =
      "The window has #{metrics["window_commits"]} commits over #{length(monthly)} months, " <>
        "#{empty} of them without commits; the first commit is #{metrics["first_commit"] || "unknown"} " <>
        "and the last is #{metrics["last_commit"] || "unknown"}." <>
        if(span < 90,
          do: " The window is shorter than three months, so momentum is noisy.",
          else: ""
        )

    Finding.new(
      "history.momentum",
      "low",
      "Project momentum",
      "Commit activity",
      metrics,
      [],
      rationale
    )
  end
end
