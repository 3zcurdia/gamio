defmodule Gamio.Render.Mermaid do
  @moduledoc """
  Renders graph data (`nodes` and collapsed `edges`) as Mermaid flowchart
  text. Pure: it reads only its argument.
  """

  @behaviour Gamio.Renderer

  @impl true
  @spec render(map()) :: String.t()
  def render(data), do: graph(data)

  @doc """
  Returns the Mermaid text: a `flowchart LR` header, one node line per node
  sorted by language and name (ids `n0`, `n1`, ...), then one arrow per edge
  labelled with its kind, sorted by language, from, to and kind.
  """
  @spec graph(map()) :: String.t()
  def graph(%{"nodes" => nodes, "edges" => edges}) do
    sorted = Enum.sort_by(nodes, &{&1["language"], &1["name"]})

    ids =
      sorted
      |> Enum.with_index()
      |> Map.new(fn {node, index} -> {{node["language"], node["name"]}, "n#{index}"} end)

    node_lines =
      Enum.map(sorted, fn node ->
        id = Map.fetch!(ids, {node["language"], node["name"]})
        "  " <> id <> "[\"" <> escape(node["name"]) <> "\"]"
      end)

    edge_lines =
      edges
      |> Enum.sort_by(&{&1["language"], &1["from_unit"], &1["to_unit"], &1["kind"]})
      |> Enum.map(fn edge ->
        from = Map.fetch!(ids, {edge["language"], edge["from_unit"]})
        to = Map.fetch!(ids, {edge["language"], edge["to_unit"]})
        "  #{from} -->|#{escape(edge["kind"])}| #{to}"
      end)

    Enum.join(["flowchart LR" | node_lines ++ edge_lines], "\n")
  end

  defp escape(text), do: String.replace(text, ["\"", "|"], "'")
end
