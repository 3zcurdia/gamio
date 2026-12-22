defmodule Gamio.Analysis.ComplexityHotspotsTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.ComplexityHotspots
  alias Gamio.Test.AnalysisData

  test "ranks symbols by complexity with metrics and evidence" do
    assert {:ok, findings} = ComplexityHotspots.run(AnalysisData.sample(), %{})

    assert Enum.map(findings, & &1["subject"]) == [
             "Shop.Accounts.create_user/1",
             "Shop.Billing.charge/2",
             "Shop.Accounts.validate/1"
           ]

    assert hd(findings) == %{
             "id" => "complexity.hotspots:Shop.Accounts.create_user/1",
             "severity" => "high",
             "title" => "Complex function",
             "subject" => "Shop.Accounts.create_user/1",
             "metrics" => %{
               "complexity" => 12,
               "loc" => 17,
               "line_start" => 4,
               "line_end" => 20,
               "evidence_total" => 1
             },
             "evidence" => [%{"file" => "lib/shop/accounts.ex", "line" => 4}],
             "rationale" => "Cyclomatic complexity 12; 17 lines from line 4 to line 20."
           }

    assert Enum.at(findings, 1)["severity"] == "medium"
    assert Enum.at(findings, 2)["severity"] == "low"
  end

  test "scope, the complexity floor and invalid parameters are enforced" do
    # Shop.Billing.unused/0 has complexity 1, below the floor of 2.
    assert {:ok, findings} =
             ComplexityHotspots.run(AnalysisData.sample(), %{"scope" => "Shop.Billing"})

    assert Enum.map(findings, & &1["subject"]) == ["Shop.Billing.charge/2"]

    assert {:ok, all} = ComplexityHotspots.run(AnalysisData.sample(), %{"limit" => 1})
    assert length(all) == 3

    assert ComplexityHotspots.run(AnalysisData.sample(), %{"nope" => 1}) ==
             {:error,
              ~s{Unknown parameter "nope" for analysis "complexity.hotspots". Valid parameters: scope, limit.}}
  end

  test "catalog metadata declares the question, parameters and languages" do
    assert ComplexityHotspots.id() == "complexity.hotspots"
    assert ComplexityHotspots.languages() == ["*"]
    desc = ComplexityHotspots.describe()
    assert desc["question"] == "Which functions are the most complex?"
    assert Enum.map(desc["parameters"], & &1["name"]) == ["scope", "limit"]
  end
end
