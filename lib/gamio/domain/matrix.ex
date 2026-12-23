defmodule Gamio.Matrix do
  @moduledoc """
  The dependency structure matrix (DSM) of a graph: the same names as rows and
  columns, in an order that puts dependencies first. A row depends on the
  column. A mark above the diagonal therefore belongs to a cycle, because
  every other dependency points to an earlier name. Pure: it reads only its
  arguments.
  """

  alias Gamio.DSM

  @doc """
  Builds the matrix of a graph of `nodes` (`language`, `name`) and `edges`
  (`language`, `from_unit`, `to_unit`, `count`), with at most `cap` names.

  When the graph has more names, the ones with the most dependencies in and
  out are kept, and `total` and `truncated` say so. `cells` holds one entry
  per dependent pair with its 1-based `row` and `column` and the number of
  references; 0 means a dependency that is declared and not referenced.
  `cycles` lists the members shown of each cyclic group. A name that exists in
  several languages is followed by its language.
  """
  @spec build(map(), pos_integer()) :: %{String.t() => term()}
  def build(%{"nodes" => nodes, "edges" => edges}, cap) do
    labels = labels(nodes)
    counts = counts(edges, labels)
    names = Map.values(labels)
    %{order: order, groups: groups} = DSM.triangularize(names, Map.keys(counts))
    kept = kept(names, counts, cap)
    units = Enum.filter(order, &MapSet.member?(kept, &1))
    cells = cells(units, counts)

    %{
      "units" => units,
      "cells" => cells,
      "cycles" => shown_cycles(groups, kept),
      "above_diagonal" => Enum.count(cells, &(&1["column"] > &1["row"])),
      "total" => length(names),
      "truncated" => length(names) > cap
    }
  end

  defp labels(nodes) do
    shared = Enum.frequencies_by(nodes, & &1["name"])

    Map.new(nodes, fn %{"language" => language, "name" => name} ->
      {{language, name}, if(shared[name] > 1, do: "#{name} (#{language})", else: name)}
    end)
  end

  defp counts(edges, labels) do
    for edge <- edges,
        from = labels[{edge["language"], edge["from_unit"]}],
        to = labels[{edge["language"], edge["to_unit"]}],
        from != to,
        reduce: %{} do
      counts -> Map.update(counts, {from, to}, edge["count"], &(&1 + edge["count"]))
    end
  end

  defp kept(names, counts, cap) do
    touches = counts |> Map.keys() |> Enum.flat_map(&Tuple.to_list/1) |> Enum.frequencies()

    names
    |> Enum.sort_by(&{-Map.get(touches, &1, 0), &1})
    |> Enum.take(cap)
    |> MapSet.new()
  end

  defp cells(units, counts) do
    index = units |> Enum.with_index(1) |> Map.new()

    Enum.sort_by(
      for(
        {{from, to}, count} <- counts,
        row = index[from],
        column = index[to],
        do: %{"row" => row, "column" => column, "count" => count}
      ),
      &{&1["row"], &1["column"]}
    )
  end

  defp shown_cycles(groups, kept) do
    groups
    |> Enum.map(fn members -> Enum.filter(members, &MapSet.member?(kept, &1)) end)
    |> Enum.filter(&match?([_, _ | _], &1))
  end
end
