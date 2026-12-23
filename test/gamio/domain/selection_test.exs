defmodule Gamio.SelectionTest do
  use ExUnit.Case, async: true

  alias Gamio.Selection
  alias Gamio.Test.AnalysisData

  doctest Selection

  describe "tests/2" do
    test "removes flagged units with their symbols, coverage and edges" do
      snapshot = flag(AnalysisData.sample_with_imports(), "Shop.Billing")
      kept = Selection.tests(snapshot, false)

      assert Enum.map(kept["units"], & &1["name"]) ==
               ["Shop.Accounts", "Shop.Accounts.Internal.Cache", "Shop.Ledger"]

      for {rows, key} <- [{"symbols", "unit"}, {"coverage", "unit"}, {"edges", "from_unit"}] do
        assert kept[rows] != []
        refute Enum.any?(kept[rows], &(&1[key] == "Shop.Billing"))
      end

      refute Enum.any?(kept["edges"], &(&1["to_unit"] == "Shop.Billing"))
    end

    test "keeps everything when tests are included or none is flagged" do
      snapshot = flag(AnalysisData.sample_with_imports(), "Shop.Billing")
      assert Selection.tests(snapshot, true) == snapshot

      assert Selection.tests(AnalysisData.sample(), false)["units"] ==
               AnalysisData.sample()["units"]
    end
  end

  describe "in_scope?/2" do
    test "matches nil, a namespace on dot boundaries and a set of names" do
      assert Selection.in_scope?("Any", nil)
      assert Selection.in_scope?("Shop", "Shop")
      assert Selection.in_scope?("Shop.Cart", MapSet.new(["Shop.Cart"]))
      refute Selection.in_scope?("Shop.Cart.Item", MapSet.new(["Shop.Cart"]))
    end
  end

  defp flag(snapshot, name) do
    Map.update!(snapshot, "units", fn units ->
      Enum.map(units, &if(&1["name"] == name, do: Map.put(&1, "flags", ["test"]), else: &1))
    end)
  end
end
