defmodule Gamio.Analysis.CouplingHubsTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.CouplingHubs
  alias Gamio.Test.AnalysisData

  test "ranks units by degree with incident edge evidence" do
    assert {:ok, findings} = CouplingHubs.run(AnalysisData.sample(), %{})

    assert Enum.map(findings, & &1["subject"]) == [
             "Shop.Accounts",
             "Shop.Billing",
             "Shop.Accounts.Internal.Cache",
             "Shop.Ledger"
           ]

    assert hd(findings) == %{
             "id" => "coupling.hubs:Shop.Accounts",
             "severity" => "low",
             "title" => "Hub module",
             "subject" => "Shop.Accounts",
             "metrics" => %{
               "in_degree" => 1,
               "out_degree" => 2,
               "degree" => 3,
               "evidence_total" => 4
             },
             "evidence" => [
               %{"file" => "lib/shop/accounts.ex", "line" => 8},
               %{"file" => "lib/shop/accounts.ex", "line" => 9},
               %{"file" => "lib/shop/billing.ex", "line" => 6},
               %{"file" => "lib/shop/billing.ex", "line" => 7}
             ],
             "rationale" => "1 inbound and 2 outbound unit dependencies (3 distinct edges)."
           }
  end

  test "edge_kinds restricts the graph and scope restricts subjects" do
    assert {:ok, findings} =
             CouplingHubs.run(AnalysisData.sample(), %{"edge_kinds" => ["macro"]})

    assert Enum.map(findings, & &1["subject"]) == [
             "Shop.Accounts",
             "Shop.Billing",
             "Shop.Ledger"
           ]

    assert hd(findings)["metrics"] == %{
             "in_degree" => 1,
             "out_degree" => 1,
             "degree" => 2,
             "evidence_total" => 2
           }

    assert {:ok, [only]} =
             CouplingHubs.run(AnalysisData.sample(), %{"scope" => "Shop.Billing"})

    assert only["subject"] == "Shop.Billing"

    assert only["metrics"] == %{
             "in_degree" => 1,
             "out_degree" => 2,
             "degree" => 3,
             "evidence_total" => 4
           }
  end

  test "invalid parameters are refused with exact messages" do
    assert CouplingHubs.run(AnalysisData.sample(), %{"edge_kinds" => ["bogus"]}) ==
             {:error,
              ~s{Unknown edge kind "bogus" for analysis "coupling.hubs". Declared edge kinds: macro, remote_call.}}

    assert CouplingHubs.run(AnalysisData.sample(), %{"nope" => 1}) ==
             {:error,
              ~s{Unknown parameter "nope" for analysis "coupling.hubs". Valid parameters: scope, edge_kinds, limit.}}
  end

  test "catalog metadata declares the question, parameters and languages" do
    assert CouplingHubs.id() == "coupling.hubs"
    assert CouplingHubs.languages() == ["*"]
    desc = CouplingHubs.describe()
    assert desc["question"] == "Which modules have the highest in and out degree?"
    assert Enum.map(desc["parameters"], & &1["name"]) == ["scope", "edge_kinds", "limit"]
  end
end
