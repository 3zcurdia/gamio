defmodule Gamio.Analysis.CouplingCompileTimeChains do
  @moduledoc """
  Ranks modules by the modules a change to them recompiles, following
  Mix's compile-connected rule.
  """

  @behaviour Gamio.Analysis

  alias Gamio.Analysis.{Finding, Params}

  @impl true
  @spec id() :: String.t()
  def id, do: "coupling.compile_time_chains"

  @impl true
  @spec languages() :: [String.t()]
  def languages, do: ["elixir"]

  @impl true
  @spec describe() :: map()
  def describe do
    %{
      "question" => "Which modules cause wide recompilations?",
      "parameters" => [
        Params.scope_meta(),
        Params.edge_kinds_meta(
          "Edge kinds to include; default: every kind the run declares. Only included kinds whose compile_time is true start a recompile; every included kind carries it on."
        ),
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
    compile_kinds = compile_kinds(data, kinds)
    kept = kept_edges(data, vertices, kinds)
    compile_edges = Enum.filter(kept, &(&1["kind"] in compile_kinds))
    incoming = incoming_map(kept)

    vertices
    |> Enum.map(&entry(&1, incoming, compile_edges))
    |> Enum.filter(fn entry -> entry.affected > 1 and Params.in_scope?(entry.name, scope) end)
    |> Enum.sort_by(fn entry -> {-entry.affected, entry.name} end)
    |> Enum.map(&finding/1)
  end

  defp compile_kinds(data, kinds) do
    kind_set = MapSet.new(kinds)

    data["edge_kinds"]
    |> Enum.filter(&(&1["compile_time"] == true and MapSet.member?(kind_set, &1["name"])))
    |> Enum.map(& &1["name"])
  end

  defp kept_edges(data, vertices, kinds) do
    known = MapSet.new(vertices)
    kind_set = MapSet.new(kinds)

    Enum.filter(data["edges"], fn edge ->
      MapSet.member?(kind_set, edge["kind"]) and MapSet.member?(known, edge["from_unit"]) and
        MapSet.member?(known, edge["to_unit"]) and edge["from_unit"] != edge["to_unit"]
    end)
  end

  defp incoming_map(kept) do
    Enum.group_by(kept, & &1["to_unit"], & &1["from_unit"])
  end

  defp entry(name, incoming, compile_edges) do
    reach = reach(name, incoming)
    chain_edges = Enum.filter(compile_edges, &MapSet.member?(reach, &1["to_unit"]))

    affected =
      chain_edges
      |> Enum.map(& &1["from_unit"])
      |> MapSet.new()
      |> MapSet.put(name)
      |> MapSet.size()

    direct =
      compile_edges
      |> Enum.filter(&(&1["to_unit"] == name))
      |> Enum.map(& &1["from_unit"])
      |> Enum.uniq()
      |> length()

    %{name: name, affected: affected, direct: direct, chain_edges: chain_edges}
  end

  defp reach(name, incoming) do
    visit([name], MapSet.new([name]), incoming)
  end

  defp visit([], seen, _incoming), do: seen

  defp visit([current | rest], seen, incoming) do
    next =
      incoming
      |> Map.get(current, [])
      |> Enum.reject(&MapSet.member?(seen, &1))

    visit(rest ++ next, Enum.reduce(next, seen, &MapSet.put(&2, &1)), incoming)
  end

  defp finding(entry) do
    evidence = Enum.map(entry.chain_edges, &%{"file" => &1["file"], "line" => &1["line"]})

    Finding.new(
      id() <> ":" <> entry.name,
      severity(entry.affected),
      "Wide compile-time dependency",
      entry.name,
      %{"affected" => entry.affected, "direct" => entry.direct},
      evidence,
      "Changing #{entry.name} recompiles #{entry.affected} modules, itself included; #{entry.direct} module(s) reference it directly at compile time."
    )
  end

  defp severity(affected) when affected >= 10, do: "high"
  defp severity(affected) when affected >= 5, do: "medium"
  defp severity(_affected), do: "low"
end
