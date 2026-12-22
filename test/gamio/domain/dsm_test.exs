defmodule Gamio.DSMTest do
  use ExUnit.Case, async: true

  doctest Gamio.DSM

  alias Gamio.DSM

  test "triangularize/2 is deterministic and orders dependencies before dependents" do
    vertices = ["C", "A", "B"]
    edges = [{"A", "B"}, {"B", "C"}, {"A", "B"}, {"A", "A"}, {"A", "Missing"}]

    expected = %{order: ["C", "B", "A"], groups: []}

    assert DSM.triangularize(vertices, edges) == expected
    assert DSM.triangularize(Enum.reverse(vertices), Enum.reverse(edges)) == expected
    assert DSM.triangularize(Enum.shuffle(vertices), Enum.shuffle(edges)) == expected
  end

  test "triangularize/2 returns sorted cyclic groups and orders condensation components" do
    assert DSM.triangularize(["A", "B"], [{"A", "B"}, {"B", "A"}]) ==
             %{order: ["A", "B"], groups: [["A", "B"]]}

    assert DSM.triangularize(
             ["C", "B", "A"],
             [{"A", "B"}, {"B", "A"}, {"C", "A"}]
           ) == %{order: ["A", "B", "C"], groups: [["A", "B"]]}

    assert DSM.triangularize(
             ["D", "C", "B", "A"],
             [{"B", "A"}, {"A", "B"}, {"D", "C"}, {"C", "D"}]
           ) == %{order: ["A", "B", "C", "D"], groups: [["A", "B"], ["C", "D"]]}
  end

  test "triangularize/2 orders the members of a cycle by in-group out-degree minus in-degree" do
    assert DSM.triangularize(
             ["A", "B", "C"],
             [{"A", "B"}, {"B", "A"}, {"B", "C"}, {"C", "A"}]
           ) == %{order: ["A", "C", "B"], groups: [["A", "B", "C"]]}
  end

  test "triangularize/2 handles an empty graph" do
    assert DSM.triangularize([], []) == %{order: [], groups: []}
  end
end
