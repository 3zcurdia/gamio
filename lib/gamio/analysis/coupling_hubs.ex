defmodule Gamio.Analysis.CouplingHubs do
  @moduledoc """
  Ranks units by degree centrality over the selected edge kinds.
  """

  @behaviour Gamio.Analysis

  alias Gamio.Analysis.{Finding, Params}

  @impl true
  @spec id() :: String.t()
  def id, do: "coupling.hubs"

  @impl true
  @spec languages() :: [String.t()]
  def languages, do: ["*"]

  @impl true
  @spec describe() :: map()
  def describe do
    %{
      "question" => "Which modules have the highest in and out degree?",
      "parameters" => [
        Params.scope_meta(),
        Params.edge_kinds_meta("Edge kinds to include; default: every kind the run declares."),
        Params.limit_meta(10)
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
    vertices = Enum.map(data["units"], & &1["name"])
    kept = kept_edges(data, vertices, kinds)
    pairs = Enum.map(kept, &{&1["from_unit"], &1["to_unit"]})
    centrality = Gamio.Centrality.degree_centrality(vertices, pairs)

    vertices
    |> Enum.filter(&hub?(&1, scope, centrality))
    |> Enum.sort_by(fn name -> {-centrality[name].degree, name} end)
    |> Enum.map(&finding(&1, centrality, kept))
  end

  defp hub?(name, scope, centrality) do
    Params.in_scope?(name, scope) and centrality[name].degree > 0
  end

  defp kept_edges(data, vertices, kinds) do
    known = MapSet.new(vertices)
    kind_set = MapSet.new(kinds)

    Enum.filter(data["edges"], fn edge ->
      MapSet.member?(kind_set, edge["kind"]) and MapSet.member?(known, edge["from_unit"]) and
        MapSet.member?(known, edge["to_unit"]) and edge["from_unit"] != edge["to_unit"]
    end)
  end

  defp finding(name, centrality, kept) do
    entry = centrality[name]

    evidence =
      kept
      |> Enum.filter(&(&1["from_unit"] == name or &1["to_unit"] == name))
      |> Enum.map(&%{"file" => &1["file"], "line" => &1["line"]})

    Finding.new(
      id() <> ":" <> name,
      severity(entry.degree),
      "Hub module",
      name,
      %{
        "in_degree" => entry.in_degree,
        "out_degree" => entry.out_degree,
        "degree" => entry.degree
      },
      evidence,
      "#{entry.in_degree} inbound and #{entry.out_degree} outbound unit dependencies (#{entry.degree} distinct edges)."
    )
  end

  defp severity(degree) when degree >= 10, do: "high"
  defp severity(degree) when degree >= 5, do: "medium"
  defp severity(_degree), do: "low"
end
