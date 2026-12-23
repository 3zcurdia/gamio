defmodule Gamio.GroupGraphTest do
  use ExUnit.Case, async: true

  alias Gamio.GroupGraph
  alias Gamio.Test.AnalysisData

  # `Shop.Ledger` moves to `web`, so the sample gains references between groups.
  defp snapshot do
    Map.update!(AnalysisData.sample(), "units", fn units ->
      Enum.map(units, &if(&1["name"] == "Shop.Ledger", do: %{&1 | "group" => "web"}, else: &1))
    end)
  end

  describe "build/1" do
    test "joins declared edges with the references between units" do
      graph = GroupGraph.build(snapshot())

      assert Enum.map(graph["nodes"], &{&1["name"], &1["external"], &1["units"], &1["loc"]}) == [
               {"dep", true, 0, 0},
               {"shop", false, 3, 770},
               {"web", false, 1, 30}
             ]

      assert Enum.map(
               graph["edges"],
               &{&1["from_group"], &1["to_group"], &1["kinds"], &1["references"]}
             ) == [
               {"shop", "dep", ["dependency"], 0},
               {"shop", "web", [], 1},
               {"web", "shop", ["dependency"], 0}
             ]
    end

    test "ignores edge kinds that are no dependency" do
      snapshot =
        Map.update!(snapshot(), "edge_kinds", fn kinds ->
          Enum.map(kinds, &Map.put(&1, "dependency", false))
        end)

      assert Enum.map(GroupGraph.build(snapshot)["edges"], & &1["references"]) == [0, 0]
    end
  end

  test "to_render/1 labels the edges for the renderers" do
    edges = GroupGraph.to_render(GroupGraph.build(snapshot()))["edges"]

    assert Enum.map(edges, &{&1["from_unit"], &1["to_unit"], &1["kind"]}) == [
             {"shop", "dep", "dependency, 0 refs"},
             {"shop", "web", "undeclared, 1 refs"},
             {"web", "shop", "dependency, 0 refs"}
           ]
  end
end
