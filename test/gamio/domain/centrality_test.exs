defmodule Gamio.CentralityTest do
  use ExUnit.Case, async: true

  doctest Gamio.Centrality

  alias Gamio.Centrality

  test "degree_centrality/2 counts distinct directed edges and is deterministic" do
    vertices = ["A", "B", "C"]
    edges = [{"A", "B"}, {"A", "B"}, {"B", "C"}, {"A", "A"}, {"A", "Missing"}]

    expected = %{
      "A" => %{in_degree: 0, out_degree: 1, degree: 1},
      "B" => %{in_degree: 1, out_degree: 1, degree: 2},
      "C" => %{in_degree: 1, out_degree: 0, degree: 1}
    }

    assert Centrality.degree_centrality(vertices, edges) == expected
    assert Centrality.degree_centrality(Enum.reverse(vertices), Enum.reverse(edges)) == expected
    assert Centrality.degree_centrality(Enum.shuffle(vertices), Enum.shuffle(edges)) == expected
  end

  test "degree_centrality/2 keeps vertices with zero degree" do
    assert Centrality.degree_centrality(["A", "B"], []) == %{
             "A" => %{in_degree: 0, out_degree: 0, degree: 0},
             "B" => %{in_degree: 0, out_degree: 0, degree: 0}
           }
  end
end
