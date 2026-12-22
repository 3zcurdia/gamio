defmodule Gamio.Analysis.SizeLargestModules do
  @moduledoc """
  Ranks units by lines of code.
  """

  @behaviour Gamio.Analysis

  alias Gamio.Analysis.{Finding, Params}

  @impl true
  @spec id() :: String.t()
  def id, do: "size.largest_modules"

  @impl true
  @spec languages() :: [String.t()]
  def languages, do: ["*"]

  @impl true
  @spec describe() :: map()
  def describe do
    %{
      "question" => "Where is the bulk of the code?",
      "parameters" => [Params.scope_meta(), Params.limit_meta(10)]
    }
  end

  @impl true
  @spec run(Gamio.Analysis.run_data(), map()) ::
          {:ok, [Gamio.Analysis.finding()]} | {:error, String.t()}
  def run(data, params) do
    with :ok <- Params.validate_keys(params, id(), ["scope", "limit"]),
         {:ok, scope} <- Params.scope(params, id()) do
      {:ok, findings(data, scope)}
    end
  end

  defp findings(data, scope) do
    counts = symbol_counts(data["symbols"])

    data["units"]
    |> Enum.filter(&Params.in_scope?(&1["name"], scope))
    |> Enum.sort_by(fn unit -> {-unit["loc"], unit["name"]} end)
    |> Enum.map(&finding(&1, Map.get(counts, &1["name"], 0)))
  end

  defp symbol_counts(symbols) do
    Enum.reduce(symbols, %{}, fn symbol, acc ->
      Map.update(acc, symbol["unit"], 1, &(&1 + 1))
    end)
  end

  defp finding(unit, symbol_count) do
    name = unit["name"]
    loc = unit["loc"]

    Finding.new(
      id() <> ":" <> name,
      severity(loc),
      "Large module",
      name,
      %{"loc" => loc, "symbols" => symbol_count},
      evidence(unit),
      "Ranked by lines of code; #{loc} lines across #{symbol_count} symbols."
    )
  end

  defp evidence(%{"file" => file} = unit) when is_binary(file) do
    [%{"file" => file, "line" => unit["line"]}]
  end

  defp evidence(_unit), do: []

  defp severity(loc) when loc >= 500, do: "high"
  defp severity(loc) when loc >= 200, do: "medium"
  defp severity(_loc), do: "low"
end
