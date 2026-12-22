defmodule Gamio.Analysis.SizeLargestModulesTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.SizeLargestModules
  alias Gamio.Test.AnalysisData

  test "ranks units by loc with metrics and evidence" do
    assert {:ok, findings} = SizeLargestModules.run(AnalysisData.sample(), %{})

    assert Enum.map(findings, & &1["subject"]) == [
             "Shop.Accounts",
             "Shop.Billing",
             "Shop.Accounts.Internal.Cache",
             "Shop.Ledger"
           ]

    assert hd(findings) == %{
             "id" => "size.largest_modules:Shop.Accounts",
             "severity" => "high",
             "title" => "Large module",
             "subject" => "Shop.Accounts",
             "metrics" => %{"loc" => 520, "symbols" => 2, "evidence_total" => 1},
             "evidence" => [%{"file" => "lib/shop/accounts.ex", "line" => 1}],
             "rationale" => "Ranked by lines of code; 520 lines across 2 symbols."
           }

    second = Enum.at(findings, 1)
    assert second["severity"] == "medium"
    assert second["metrics"] == %{"loc" => 210, "symbols" => 2, "evidence_total" => 1}
  end

  test "scope matches the namespace boundary and the limit key is accepted but not applied" do
    assert {:ok, findings} =
             SizeLargestModules.run(AnalysisData.sample(), %{"scope" => "Shop.Accounts"})

    assert Enum.map(findings, & &1["subject"]) ==
             ["Shop.Accounts", "Shop.Accounts.Internal.Cache"]

    assert SizeLargestModules.run(AnalysisData.sample(), %{"scope" => "Shop.Acc"}) ==
             {:ok, []}

    assert {:ok, all} = SizeLargestModules.run(AnalysisData.sample(), %{"limit" => 1})
    assert length(all) == 4
  end

  test "an unknown parameter is refused naming the valid parameters" do
    assert SizeLargestModules.run(AnalysisData.sample(), %{"nope" => 1}) ==
             {:error,
              ~s{Unknown parameter "nope" for analysis "size.largest_modules". Valid parameters: scope, limit.}}
  end

  test "catalog metadata declares the question, parameters and languages" do
    assert SizeLargestModules.id() == "size.largest_modules"
    assert SizeLargestModules.languages() == ["*"]
    desc = SizeLargestModules.describe()
    assert desc["question"] == "Where is the bulk of the code?"
    assert Enum.map(desc["parameters"], & &1["name"]) == ["scope", "limit"]
    assert Enum.at(desc["parameters"], 1)["default"] == 10
  end
end
