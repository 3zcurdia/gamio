defmodule Gamio.Render.DotTest do
  use ExUnit.Case, async: true

  alias Gamio.Render.Dot

  defp vertex(name, extra \\ %{}), do: Map.merge(%{"language" => "elixir", "name" => name}, extra)

  defp edge(from, to, kind),
    do: %{"language" => "elixir", "from_unit" => from, "to_unit" => to, "kind" => kind}

  test "graph/1 draws one arrow for each pair with its kinds" do
    edges = [edge("B", "A", "struct"), edge("B", "A", "alias")]
    text = Dot.graph(%{"nodes" => [vertex("B"), vertex("A")], "edges" => edges})

    assert text =~ ~s(digraph gamio {)

    assert text =~
             ~s(  n0 [label="A"];\n  n1 [label="B"];\n  n1 -> n0 [label="alias\\nstruct"];\n})

    assert Dot.render(%{"nodes" => [vertex("B"), vertex("A")], "edges" => edges}) == text
  end

  test "graph/1 leaves the kinds out of a graph with many arrows" do
    names = Enum.map(1..42, &"M#{&1}")
    edges = Enum.map(tl(names), &edge("M1", &1, "remote_call"))
    text = Dot.graph(%{"nodes" => Enum.map(names, &vertex/1), "edges" => edges})

    refute text =~ "remote_call"
    assert length(String.split(text, " -> ")) == 42
  end

  test "graph/1 shows the size of a group and a dashed border for an external one" do
    nodes = [
      vertex("jason", %{"external" => true, "units" => 0, "loc" => 0}),
      vertex("shop", %{"external" => false, "units" => 4, "loc" => 67})
    ]

    text = Dot.graph(%{"nodes" => nodes, "edges" => []})
    assert text =~ ~s([label="jason", style="rounded,filled,dashed"];)
    assert text =~ ~s([label="shop\\n4 units, 67 lines"];)
  end

  test "graph/1 arranges nodes without arrows in rows and escapes names" do
    names = [~s(a"b), "c\\d", "e\nf", "g"]
    text = Dot.graph(%{"nodes" => Enum.map(names, &vertex/1), "edges" => []})

    assert text =~ ~S(label="a\"b")
    assert text =~ ~S(label="c\\d")
    assert text =~ ~s(label="e f")
    assert text =~ "  n0 -> n1 [style=invis];\n  n2 -> n3 [style=invis];"
  end

  test "matrix/1 colours dependencies and cycles and escapes names" do
    cells = [
      %{"row" => 1, "column" => 2, "count" => 7},
      %{"row" => 2, "column" => 1, "count" => 3}
    ]

    text = Dot.matrix(%{"units" => ["A<B>", "C&D"], "cells" => cells})

    assert text =~ ~s(<TD BGCOLOR="#f47230">7</TD>)
    assert text =~ ~s(<TD BGCOLOR="#84b9f3">3</TD>)
    assert text =~ "A&lt;B&gt;"
    assert text =~ "C&amp;D"
  end
end
