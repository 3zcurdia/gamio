defmodule Gamio.Analysis.CouplingCycles do
  @moduledoc """
  Lists every cyclic group, its suggested layering and the break edges
  whose removal breaks the cycle.
  """

  @behaviour Gamio.Analysis

  alias Gamio.Analysis.{Finding, Params}

  @impl true
  @spec id() :: String.t()
  def id, do: "coupling.cycles"

  @impl true
  @spec languages() :: [String.t()]
  def languages, do: ["*"]

  @impl true
  @spec describe() :: map()
  def describe do
    %{
      "question" => "Which modules form cycles, and what layering avoids them?",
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
    vertices = Enum.map(data["units"], & &1["name"])
    kept = kept_edges(data, vertices, kinds)
    pairs = Enum.map(kept, &{&1["from_unit"], &1["to_unit"]})
    %{order: order, groups: groups} = Gamio.DSM.triangularize(vertices, pairs)

    groups
    |> Enum.filter(&scoped_group?(&1, scope))
    |> Enum.map(&finding(&1, order, kept))
  end

  defp scoped_group?(group, scope), do: Enum.any?(group, &Params.in_scope?(&1, scope))

  defp kept_edges(data, vertices, kinds) do
    known = MapSet.new(vertices)
    kind_set = MapSet.new(kinds)

    Enum.filter(data["edges"], fn edge ->
      MapSet.member?(kind_set, edge["kind"]) and MapSet.member?(known, edge["from_unit"]) and
        MapSet.member?(known, edge["to_unit"]) and edge["from_unit"] != edge["to_unit"]
    end)
  end

  defp finding(members, order, kept) do
    member_set = MapSet.new(members)
    layering = Enum.filter(order, &MapSet.member?(member_set, &1))

    inner =
      Enum.filter(kept, fn edge ->
        MapSet.member?(member_set, edge["from_unit"]) and
          MapSet.member?(member_set, edge["to_unit"])
      end)

    evidence = Enum.map(inner, &%{"file" => &1["file"], "line" => &1["line"]})
    breaks = break_edges(inner, layering)

    Finding.new(
      id() <> ":" <> Enum.join(members, ","),
      severity(length(members)),
      "Dependency cycle",
      Enum.join(members, ", "),
      %{
        "size" => length(members),
        "members" => members,
        "layering" => layering,
        "break_edges" => Enum.take(breaks, 20),
        "break_edges_total" => length(breaks)
      },
      evidence,
      rationale(members, layering, length(breaks))
    )
  end

  defp break_edges(inner, layering) do
    positions = layering |> Enum.with_index() |> Map.new()

    inner
    |> Enum.filter(fn edge -> positions[edge["from_unit"]] < positions[edge["to_unit"]] end)
    |> Enum.map(fn edge ->
      %{
        "from" => edge["from_unit"],
        "to" => edge["to_unit"],
        "kind" => edge["kind"],
        "file" => edge["file"],
        "line" => edge["line"]
      }
    end)
    |> Enum.uniq()
    |> Enum.sort_by(fn edge ->
      {edge["from"], edge["to"], edge["kind"], edge["file"], line_sort(edge["line"])}
    end)
  end

  defp rationale(members, layering, total) do
    "These #{length(members)} modules form a cycle. Suggested layering (dependencies first): #{Enum.join(layering, ", ")}. Removing the #{total} reference(s) in break_edges, each from an earlier module to a later one, breaks the cycle."
  end

  defp line_sort(line) when is_integer(line), do: {0, line}
  defp line_sort(_line), do: {1, 0}

  defp severity(size) when size >= 5, do: "high"
  defp severity(size) when size >= 3, do: "medium"
  defp severity(_size), do: "low"
end
