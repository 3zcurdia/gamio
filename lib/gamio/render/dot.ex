defmodule Gamio.Render.Dot do
  @moduledoc """
  Renders a graph or a dependency matrix as Graphviz DOT text. Pure: it
  composes text, and `Gamio.Image.Graphviz` turns it into a picture.

  Pictures have a white background of their own, so they stay readable on a
  dark page.
  """

  @behaviour Gamio.Renderer

  @ink "#191919"
  @muted "#666666"
  @grid "#c2c2c2"
  @dependency "#84b9f3"
  @cycle "#f47230"
  @label_cap 40

  @impl true
  @spec render(map()) :: String.t()
  def render(data), do: graph(data)

  @doc """
  Returns the DOT text of a graph of `nodes` and collapsed `edges`. Edges
  between the same two nodes become one arrow; the arrows carry their kinds
  while there are at most #{@label_cap} of them. A group node also shows its
  units and lines of code, and an external one has a dashed border.
  """
  @spec graph(map()) :: String.t()
  def graph(%{"nodes" => nodes, "edges" => edges}) do
    sorted = Enum.sort_by(nodes, &{&1["language"], &1["name"]})
    ids = sorted |> Enum.with_index() |> Map.new(fn {node, i} -> {key(node, "name"), "n#{i}"} end)

    arrows =
      edges
      |> Enum.group_by(&{ids[key(&1, "from_unit")], ids[key(&1, "to_unit")]}, & &1["kind"])
      |> Enum.sort()

    connected = arrows |> Enum.flat_map(fn {{from, to}, _kinds} -> [from, to] end) |> MapSet.new()
    alone = for node <- sorted, id = ids[key(node, "name")], id not in connected, do: id

    lines =
      Enum.map(sorted, &node_line(ids[key(&1, "name")], &1)) ++
        Enum.map(arrows, &arrow_line(&1, length(arrows) <= @label_cap)) ++ grid(alone)

    document(["  rankdir=LR;" | lines])
  end

  @doc """
  Returns the DOT text of a dependency matrix (`Gamio.Matrix`): one table with
  the number of references in each cell, dependencies in blue and the ones
  above the diagonal, which belong to cycles, in orange.
  """
  @spec matrix(map()) :: String.t()
  def matrix(%{"units" => units, "cells" => cells}) do
    counts = Map.new(cells, &{{&1["row"], &1["column"]}, &1["count"]})
    columns = Enum.take(1..max(length(units), 1), length(units))
    header = [~s(<TD COLSPAN="2" BORDER="0"></TD>) | Enum.map(columns, &heading/1)]

    rows =
      for {name, row} <- Enum.with_index(units, 1) do
        title = [heading(row), ~s(<TD ALIGN="LEFT" BORDER="0">#{html(name)} </TD>)]
        title ++ Enum.map(columns, &cell(counts, row, &1))
      end

    caption =
      "A row depends on the column. Blue: a dependency. " <>
        "Orange, above the diagonal: a dependency that closes a cycle."

    table =
      ~s(<TABLE BORDER="0" CELLBORDER="1" CELLSPACING="0" CELLPADDING="3" COLOR="#{@grid}">) <>
        Enum.map_join([header | rows], &"<TR>#{&1}</TR>") <> "</TABLE>"

    document([
      ~s(  label="#{caption}"; labelloc=b; labeljust=l; fontsize=11; fontcolor="#{@muted}";),
      ~s(  matrix [shape=plaintext, style="", label=<#{table}>];)
    ])
  end

  defp document(lines) do
    head = [
      "digraph gamio {",
      ~s(  graph [bgcolor="#ffffff", fontname="Helvetica", ranksep=0.7, nodesep=0.25];),
      ~s(  node [shape=box, style="rounded,filled", fillcolor="#f9f9f9", color="#{@grid}", fontcolor="#{@ink}", fontname="Helvetica", fontsize=11];),
      ~s(  edge [color="#{@muted}", fontcolor="#{@muted}", fontname="Helvetica", fontsize=9, arrowsize=0.7];)
    ]

    Enum.join(head ++ lines ++ ["}"], "\n")
  end

  defp key(row, field), do: {row["language"], row[field]}

  defp node_line(id, node) do
    border = if node["external"], do: ~s(, style="rounded,filled,dashed"), else: ""
    ~s(  #{id} [label="#{node_label(node)}"#{border}];)
  end

  defp node_label(%{"name" => name, "external" => true}), do: quoted(name)

  defp node_label(%{"name" => name, "units" => units, "loc" => loc}),
    do: quoted(name) <> "\\n#{units} units, #{loc} lines"

  defp node_label(%{"name" => name}), do: quoted(name)

  defp arrow_line({{from, to}, _kinds}, false), do: "  #{from} -> #{to};"

  defp arrow_line({{from, to}, kinds}, true) do
    label = kinds |> Enum.uniq() |> Enum.sort() |> Enum.map_join("\\n", &quoted/1)
    ~s(  #{from} -> #{to} [label="#{label}"];)
  end

  # Nodes without an edge would all land in one long line. Invisible edges put
  # them in rows that form a square block.
  defp grid(ids) do
    side = max(ceil(:math.sqrt(length(ids))), 1)

    for chain <- Enum.chunk_every(ids, side), match?([_, _ | _], chain) do
      "  " <> Enum.join(chain, " -> ") <> " [style=invis];"
    end
  end

  defp heading(number),
    do: ~s(<TD WIDTH="22" HEIGHT="20" BORDER="0"><FONT COLOR="#{@muted}">#{number}</FONT></TD>)

  defp cell(_counts, index, index), do: ~s(<TD BGCOLOR="#{@grid}"></TD>)

  defp cell(counts, row, column) do
    case counts do
      %{{^row, ^column} => count} ->
        color = if column > row, do: @cycle, else: @dependency
        ~s(<TD BGCOLOR="#{color}">#{count}</TD>)

      _none ->
        "<TD></TD>"
    end
  end

  defp quoted(text) do
    text
    |> String.replace("\\", "\\\\")
    |> String.replace("\"", "\\\"")
    |> String.replace(["\r", "\n"], " ")
  end

  defp html(text) do
    text
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
    |> String.replace("\"", "&quot;")
  end
end
