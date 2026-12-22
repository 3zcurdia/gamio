defmodule Gamio.Analysis.HygieneDeadCandidates do
  @moduledoc """
  Lists public symbols with no inbound reference from another unit.
  """

  @behaviour Gamio.Analysis

  alias Gamio.Analysis.{Finding, Params}

  @impl true
  @spec id() :: String.t()
  def id, do: "hygiene.dead_candidates"

  @impl true
  @spec languages() :: [String.t()]
  def languages, do: ["*"]

  @impl true
  @spec describe() :: map()
  def describe do
    %{
      "question" => "Which public functions have no inbound reference?",
      "parameters" => [
        Params.scope_meta(),
        Params.edge_kinds_meta("Edge kinds to include; default: every kind the run declares."),
        Params.limit_meta(100)
      ]
    }
  end

  @impl true
  @spec run(Gamio.Analysis.run_data(), map()) ::
          {:ok, [Gamio.Analysis.finding()]} | {:error, String.t()}
  def run(data, params) do
    with :ok <- Params.validate_keys(params, id(), ["scope", "edge_kinds", "limit"]),
         {:ok, scope} <- Params.scope(params, id()),
         {:ok, kinds} <- Params.edge_kinds(params, id(), declared_names(data)) do
      {:ok, findings(data, scope, kinds)}
    end
  end

  defp declared_names(data), do: Enum.map(data["edge_kinds"], & &1["name"])

  defp findings(data, scope, kinds) do
    referenced = referenced_symbols(data, kinds)

    data["symbols"]
    |> Enum.filter(&candidate?(&1, scope, referenced))
    |> Enum.sort_by(&sort_key/1)
    |> Enum.map(&finding/1)
  end

  defp referenced_symbols(data, kinds) do
    kind_set = MapSet.new(kinds)

    data["edges"]
    |> Enum.filter(&referenced_edge?(&1, kind_set))
    |> MapSet.new(fn edge ->
      {edge["to_unit"], edge["to_symbol"]["name"], edge["to_symbol"]["arity"]}
    end)
  end

  defp referenced_edge?(edge, kind_set) do
    MapSet.member?(kind_set, edge["kind"]) and edge["from_unit"] != edge["to_unit"] and
      is_map(edge["to_symbol"])
  end

  defp candidate?(symbol, scope, referenced) do
    symbol["public"] == true and Params.in_scope?(symbol["unit"], scope) and
      not MapSet.member?(referenced, {symbol["unit"], symbol["name"], symbol["arity"]})
  end

  defp sort_key(symbol) do
    {
      symbol["unit"],
      symbol["file"],
      symbol["line_start"],
      symbol["name"],
      arity_or_minus_one(symbol),
      symbol["kind"]
    }
  end

  defp finding(symbol) do
    label = label(symbol)

    Finding.new(
      id() <> ":" <> label,
      "low",
      "Public function with no inbound reference",
      label,
      %{"loc" => symbol["loc"], "complexity" => symbol["complexity"]},
      [%{"file" => symbol["file"], "line" => symbol["line_start"]}],
      "No recorded edge targets this public symbol from another unit."
    )
  end

  defp label(%{"arity" => arity} = symbol) when is_integer(arity) do
    "#{symbol["unit"]}.#{symbol["name"]}/#{arity}"
  end

  defp label(symbol), do: "#{symbol["unit"]}.#{symbol["name"]}"

  defp arity_or_minus_one(%{"arity" => arity}) when is_integer(arity), do: arity
  defp arity_or_minus_one(_symbol), do: -1
end
