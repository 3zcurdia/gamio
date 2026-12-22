defmodule Gamio.Test.AnalysisDataTest do
  use ExUnit.Case, async: true

  alias Gamio.Test.{AnalysisData, HistoryData}

  test "sample/0 carries every fact group the nine analyses read" do
    data = AnalysisData.sample()

    assert data["history"] == HistoryData.sample()
    assert data["languages"] == ["elixir"]
    assert length(data["edge_kinds"]) == 2
    assert length(data["groups"]) == 3
    assert length(data["group_edges"]) == 2
    assert length(data["units"]) == 4
    assert length(data["symbols"]) == 4
    assert length(data["edges"]) == 5

    assert Enum.map(data["edge_kinds"], &{&1["name"], &1["compile_time"]}) == [
             {"macro", true},
             {"remote_call", false}
           ]

    assert Enum.find(data["group_edges"], &(&1["from"] == "web"))["to"] == "shop"

    assert Enum.find(data["units"], &(&1["name"] == "Shop.Accounts.Internal.Cache"))["file"] ==
             "lib/shop/accounts/internal/cache.ex"

    assert Enum.any?(data["symbols"], &(&1["name"] == "create_user" and &1["complexity"] == 12))
    assert Enum.any?(data["edges"], &(&1["kind"] == "macro" and &1["to_unit"] == "Shop.Ledger"))
  end

  test "sample_with_imports adds phases, coverage, issues and an ecto edge" do
    data = AnalysisData.sample_with_imports()

    phases = Map.new(data["phases"], &{&1["name"], &1["status"]})
    assert phases["coverage"] == "ok"
    assert phases["ecto"] == "ok"
    assert phases["source"] == "ok"
    assert length(data["coverage"]) == 3
    assert data["issues"] == []
    assert List.last(data["edge_kinds"])["name"] == "ecto_assoc"
    assert length(data["edges"]) == 6
    refute Map.has_key?(AnalysisData.sample(), "phases")
  end
end
