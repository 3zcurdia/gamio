defmodule Gamio.Analysis.CouplingCompileTimeChainsTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.CouplingCompileTimeChains
  alias Gamio.Test.AnalysisData

  test "ranks modules by compile-connected dependents" do
    assert {:ok, findings} = CouplingCompileTimeChains.run(AnalysisData.sample(), %{})

    assert Enum.map(findings, & &1["subject"]) == [
             "Shop.Ledger",
             "Shop.Accounts",
             "Shop.Accounts.Internal.Cache"
           ]

    assert hd(findings) == %{
             "id" => "coupling.compile_time_chains:Shop.Ledger",
             "severity" => "low",
             "title" => "Wide compile-time dependency",
             "subject" => "Shop.Ledger",
             "metrics" => %{"affected" => 3, "direct" => 1, "evidence_total" => 2},
             "evidence" => [
               %{"file" => "lib/shop/accounts.ex", "line" => 9},
               %{"file" => "lib/shop/billing.ex", "line" => 7}
             ],
             "rationale" =>
               "Changing Shop.Ledger recompiles 3 modules, itself included; 1 module(s) reference it directly at compile time."
           }

    assert Enum.at(findings, 1)["metrics"] == %{
             "affected" => 2,
             "direct" => 1,
             "evidence_total" => 1
           }

    # Shop.Billing references Shop.Accounts at compile time (macro) and
    # Shop.Accounts reaches the cache at runtime through Shop.Billing.
    cache = Enum.at(findings, 2)
    assert cache["metrics"] == %{"affected" => 2, "direct" => 0, "evidence_total" => 1}
    assert cache["evidence"] == [%{"file" => "lib/shop/billing.ex", "line" => 7}]
  end

  test "only included compile-time kinds start a chain and scope selects subjects" do
    assert CouplingCompileTimeChains.run(AnalysisData.sample(), %{"edge_kinds" => ["remote_call"]}) ==
             {:ok, []}

    assert {:ok, macro_findings} =
             CouplingCompileTimeChains.run(AnalysisData.sample(), %{"edge_kinds" => ["macro"]})

    assert Enum.map(macro_findings, & &1["subject"]) == ["Shop.Ledger", "Shop.Accounts"]

    assert {:ok, scoped} =
             CouplingCompileTimeChains.run(AnalysisData.sample(), %{"scope" => "Shop.Accounts"})

    assert Enum.map(scoped, & &1["subject"]) == ["Shop.Accounts", "Shop.Accounts.Internal.Cache"]

    assert CouplingCompileTimeChains.run(AnalysisData.sample(), %{"scope" => "Shop.Billing"}) ==
             {:ok, []}
  end

  test "a non-dependency kind does not carry a chain unless asked for by name" do
    data = %{
      "units" => [
        %{"name" => "A"},
        %{"name" => "B"},
        %{"name" => "C"}
      ],
      "edge_kinds" => [
        %{"name" => "macro", "compile_time" => true, "dependency" => true},
        %{"name" => "alias", "compile_time" => false, "dependency" => false}
      ],
      "edges" => [
        %{
          "kind" => "macro",
          "from_unit" => "A",
          "to_unit" => "B",
          "file" => "lib/a.ex",
          "line" => 1
        },
        %{
          "kind" => "alias",
          "from_unit" => "B",
          "to_unit" => "C",
          "file" => "lib/b.ex",
          "line" => 2
        }
      ]
    }

    assert {:ok, findings} = CouplingCompileTimeChains.run(data, %{})
    assert Enum.map(findings, & &1["subject"]) == ["B"]

    assert {:ok, named} =
             CouplingCompileTimeChains.run(data, %{"edge_kinds" => ["macro", "alias"]})

    assert Enum.map(named, & &1["subject"]) == ["B", "C"]

    assert Enum.find(named, &(&1["subject"] == "C"))["metrics"]["affected"] == 2
  end

  test "catalog metadata declares the question, parameters and languages" do
    assert CouplingCompileTimeChains.id() == "coupling.compile_time_chains"
    assert CouplingCompileTimeChains.languages() == ["elixir"]
    desc = CouplingCompileTimeChains.describe()
    assert desc["question"] == "Which modules cause wide recompilations?"
    assert Enum.map(desc["parameters"], & &1["name"]) == ["scope", "edge_kinds", "limit"]

    assert Enum.at(desc["parameters"], 1)["description"] =~
             "whose compile_time is true start a recompile"
  end
end
