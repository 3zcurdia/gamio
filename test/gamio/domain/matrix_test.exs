defmodule Gamio.MatrixTest do
  use ExUnit.Case, async: true

  alias Gamio.Matrix
  alias Gamio.Render.MatrixText

  defp graph(names, edges) do
    %{
      "nodes" => Enum.map(names, &%{"language" => "elixir", "name" => &1}),
      "edges" =>
        Enum.map(edges, fn {from, to, count} ->
          %{"language" => "elixir", "from_unit" => from, "to_unit" => to, "count" => count}
        end)
    }
  end

  describe "build/2" do
    test "puts dependencies first, adds up the kinds and marks cycles above the diagonal" do
      edges = [{"A", "B", 1}, {"A", "B", 2}, {"B", "C", 1}, {"C", "B", 4}, {"A", "A", 9}]

      assert Matrix.build(graph(["A", "B", "C"], edges), 10) == %{
               "units" => ["B", "C", "A"],
               "cells" => [
                 %{"row" => 1, "column" => 2, "count" => 1},
                 %{"row" => 2, "column" => 1, "count" => 4},
                 %{"row" => 3, "column" => 1, "count" => 3}
               ],
               "cycles" => [["B", "C"]],
               "above_diagonal" => 1,
               "total" => 3,
               "truncated" => false
             }
    end

    test "keeps the names with the most dependencies when there are too many" do
      edges = [{"A", "D", 1}, {"B", "D", 1}, {"B", "A", 1}, {"C", "D", 1}]
      matrix = Matrix.build(graph(["A", "B", "C", "D", "E"], edges), 3)

      assert matrix["units"] == ["D", "A", "B"]
      assert {matrix["total"], matrix["truncated"]} == {5, true}
      assert length(matrix["cells"]) == 3
    end

    test "tells apart one name in two languages" do
      nodes = for language <- ["elixir", "go"], do: %{"language" => language, "name" => "api"}

      assert Matrix.build(%{"nodes" => nodes, "edges" => []}, 5)["units"] == [
               "api (elixir)",
               "api (go)"
             ]
    end

    test "accepts a graph without nodes" do
      matrix = Matrix.build(graph([], []), 5)
      assert {matrix["units"], matrix["cells"], matrix["total"]} == {[], [], 0}
      assert MatrixText.render(matrix) == "  "
    end
  end

  test "the text form aligns names and counts" do
    matrix = Matrix.build(graph(["Aa", "B"], [{"Aa", "B", 12}]), 10)

    assert String.split(MatrixText.render(matrix), "\n") ==
             ["      1  2", "1 B   #  .", "2 Aa 12  #"]
  end
end
