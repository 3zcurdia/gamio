defmodule Gamio.Analysis.HistoryChurnHotspots do
  @moduledoc """
  The `history.churn_hotspots` analysis: the shared read-first finding, then
  every live file ranked by the commits that touched it in the window. It
  returns every finding; `gamio analyze` applies the limit.
  """

  @behaviour Gamio.Analysis

  alias Gamio.Analysis.{Finding, History, Params}

  @impl true
  @spec id() :: String.t()
  def id, do: "history.churn_hotspots"

  @impl true
  @spec languages() :: [String.t()]
  def languages, do: ["*"]

  @impl true
  @spec describe() :: map()
  def describe do
    %{
      "question" => "Which files changed most in the window?",
      "parameters" => [
        History.since_meta(),
        History.until_meta(),
        History.path_meta(),
        Params.limit_meta(10)
      ]
    }
  end

  @impl true
  @spec run(map(), map()) :: {:ok, [Gamio.Analysis.finding()]} | {:error, String.t()}
  def run(data, params) do
    with {:ok, opts} <- History.prepare(data, params, id(), true) do
      history = opts["history"]

      ranked =
        history
        |> History.churn_counts(opts)
        |> Enum.sort_by(fn {file, count} -> {-count, file} end)
        |> Enum.map(&finding/1)

      {:ok, [History.read_first_finding(id(), history, opts) | ranked]}
    end
  end

  defp finding({file, count}) do
    Finding.new(
      "history.churn_hotspots:" <> file,
      severity(count),
      "Churn hotspot",
      file,
      %{"commits" => count},
      [%{"file" => file, "line" => nil}],
      "#{file} was touched by #{count} #{if count == 1, do: "commit", else: "commits"} in the window."
    )
  end

  defp severity(count) when count >= 20, do: "high"
  defp severity(count) when count >= 10, do: "medium"
  defp severity(_count), do: "low"
end
