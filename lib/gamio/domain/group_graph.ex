defmodule Gamio.GroupGraph do
  @moduledoc """
  The dependency graph between the groups of a run (OTP applications, Go
  modules), built from a run snapshot. Pure: it reads only its argument.

  An edge joins what the build files declare (`kinds`) with what the code
  does (`references`, the recorded dependencies between units of the two
  groups). An edge without kinds is used but not declared; an edge without
  references is declared, and no recorded code uses it.
  """

  @doc """
  Returns the `nodes` (each group with its number of `units` and its `loc`)
  and the `edges` of the graph, both sorted.
  """
  @spec build(map()) :: %{String.t() => [map()]}
  def build(snapshot) do
    units = Enum.group_by(snapshot["units"], &{&1["language"], &1["group"]})
    declared = Enum.group_by(snapshot["group_edges"], &{&1["language"], &1["from"], &1["to"]})
    used = snapshot |> references() |> Enum.frequencies()

    %{
      "nodes" => Enum.map(snapshot["groups"], &node(&1, units)),
      "edges" =>
        (Map.keys(declared) ++ Map.keys(used))
        |> Enum.uniq()
        |> Enum.sort()
        |> Enum.map(&edge(&1, declared, used))
    }
  end

  @doc """
  Converts the graph to the shape the graph renderers read, with one label
  per edge.
  """
  @spec to_render(map()) :: map()
  def to_render(%{"nodes" => nodes, "edges" => edges}) do
    %{
      "nodes" => nodes,
      "edges" =>
        Enum.map(edges, fn edge ->
          %{
            "language" => edge["language"],
            "from_unit" => edge["from_group"],
            "to_unit" => edge["to_group"],
            "kind" => label(edge),
            "count" => edge["references"]
          }
        end)
    }
  end

  defp node(group, units) do
    own = Map.get(units, {group["language"], group["name"]}, [])

    group
    |> Map.take(["language", "name", "kind", "path", "external"])
    |> Map.merge(%{"units" => length(own), "loc" => own |> Enum.map(& &1["loc"]) |> Enum.sum()})
  end

  defp edge({language, from, to} = key, declared, used) do
    %{
      "language" => language,
      "from_group" => from,
      "to_group" => to,
      "kinds" => declared |> Map.get(key, []) |> Enum.map(& &1["kind"]) |> Enum.sort(),
      "references" => Map.get(used, key, 0)
    }
  end

  defp references(snapshot) do
    groups = Map.new(snapshot["units"], &{{&1["language"], &1["name"]}, &1["group"]})

    kinds =
      for kind <- snapshot["edge_kinds"],
          kind["dependency"] != false,
          into: MapSet.new(),
          do: {kind["language"], kind["name"]}

    for edge <- snapshot["edges"],
        MapSet.member?(kinds, {edge["language"], edge["kind"]}),
        from = groups[{edge["language"], edge["from_unit"]}],
        to = groups[{edge["language"], edge["to_unit"]}],
        from != to,
        do: {edge["language"], from, to}
  end

  defp label(%{"kinds" => [], "references" => count}), do: "undeclared, #{count} refs"

  defp label(%{"kinds" => kinds, "references" => count}),
    do: Enum.join(kinds, ", ") <> ", #{count} refs"
end
