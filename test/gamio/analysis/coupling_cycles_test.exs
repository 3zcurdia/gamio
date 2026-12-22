defmodule Gamio.Analysis.CouplingCyclesTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.CouplingCycles
  alias Gamio.Test.AnalysisData

  test "lists each cyclic group with members, suggested layering, break edges and edge evidence" do
    assert {:ok, findings} = CouplingCycles.run(AnalysisData.sample(), %{})

    assert findings == [
             %{
               "id" => "coupling.cycles:Shop.Accounts,Shop.Billing",
               "severity" => "low",
               "title" => "Dependency cycle",
               "subject" => "Shop.Accounts, Shop.Billing",
               "metrics" => %{
                 "size" => 2,
                 "members" => ["Shop.Accounts", "Shop.Billing"],
                 "layering" => ["Shop.Accounts", "Shop.Billing"],
                 "break_edges" => [
                   %{
                     "from" => "Shop.Accounts",
                     "to" => "Shop.Billing",
                     "kind" => "remote_call",
                     "file" => "lib/shop/accounts.ex",
                     "line" => 8
                   }
                 ],
                 "break_edges_total" => 1,
                 "evidence_total" => 3
               },
               "evidence" => [
                 %{"file" => "lib/shop/accounts.ex", "line" => 8},
                 %{"file" => "lib/shop/billing.ex", "line" => 6},
                 %{"file" => "lib/shop/billing.ex", "line" => 7}
               ],
               "rationale" =>
                 "These 2 modules form a cycle. Suggested layering (dependencies first): Shop.Accounts, Shop.Billing. Removing the 1 reference(s) in break_edges, each from an earlier module to a later one, breaks the cycle."
             }
           ]
  end

  test "edge_kinds restrict cycle edges and scope selects subject groups" do
    assert {:ok, [finding]} =
             CouplingCycles.run(AnalysisData.sample(), %{"edge_kinds" => ["remote_call"]})

    assert finding["evidence"] == [
             %{"file" => "lib/shop/accounts.ex", "line" => 8},
             %{"file" => "lib/shop/billing.ex", "line" => 6}
           ]

    assert CouplingCycles.run(AnalysisData.sample(), %{"edge_kinds" => ["macro"]}) == {:ok, []}

    assert {:ok, [_one]} =
             CouplingCycles.run(AnalysisData.sample(), %{"scope" => "Shop.Accounts"})

    assert CouplingCycles.run(AnalysisData.sample(), %{"scope" => "Shop.Ledger"}) == {:ok, []}
  end

  test "running twice returns the same findings" do
    data = AnalysisData.sample()
    assert CouplingCycles.run(data, %{}) == CouplingCycles.run(data, %{})
  end

  test "catalog metadata declares the question, parameters and languages" do
    assert CouplingCycles.id() == "coupling.cycles"
    assert CouplingCycles.languages() == ["*"]
    desc = CouplingCycles.describe()
    assert desc["question"] == "Which modules form cycles, and what layering avoids them?"
    assert Enum.map(desc["parameters"], & &1["name"]) == ["scope", "edge_kinds", "limit"]
    assert Enum.at(desc["parameters"], 2)["default"] == 100
  end

  test "non-dependency edge kinds form no cycle unless named" do
    base = AnalysisData.sample()

    data = %{
      base
      | "edge_kinds" =>
          base["edge_kinds"] ++
            [
              %{
                "language" => "elixir",
                "name" => "ecto_assoc",
                "compile_time" => false,
                "meaning" => "assoc",
                "dependency" => false
              }
            ],
        "edges" =>
          base["edges"] ++
            [
              %{
                "language" => "elixir",
                "kind" => "ecto_assoc",
                "from_unit" => "Shop.Ledger",
                "from_symbol" => nil,
                "to_unit" => "Shop.Accounts",
                "to_symbol" => nil,
                "file" => "lib/shop/ledger.ex",
                "line" => 5
              }
            ]
    }

    {:ok, default} = CouplingCycles.run(data, %{})
    assert Enum.map(default, & &1["metrics"]["members"]) == [["Shop.Accounts", "Shop.Billing"]]

    {:ok, named} = CouplingCycles.run(data, %{"edge_kinds" => ["ecto_assoc", "macro"]})
    assert Enum.map(named, & &1["metrics"]["members"]) == [["Shop.Accounts", "Shop.Ledger"]]
  end
end
