defmodule Gamio.Analysis.HygieneDeadCandidatesTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.HygieneDeadCandidates
  alias Gamio.Test.AnalysisData

  test "lists public symbols with no inbound reference from another unit" do
    assert {:ok, findings} = HygieneDeadCandidates.run(AnalysisData.sample(), %{})

    assert Enum.map(findings, & &1["subject"]) == [
             "Shop.Accounts.validate/1",
             "Shop.Billing.unused/0"
           ]

    assert hd(findings) == %{
             "id" => "hygiene.dead_candidates:Shop.Accounts.validate/1",
             "severity" => "low",
             "title" => "Public function with no inbound reference",
             "subject" => "Shop.Accounts.validate/1",
             "metrics" => %{"loc" => 4, "complexity" => 3, "evidence_total" => 1},
             "evidence" => [%{"file" => "lib/shop/accounts.ex", "line" => 22}],
             "rationale" => "No recorded edge targets this public symbol from another unit."
           }
  end

  test "same-unit references are ignored and edge_kinds filters inbound references" do
    sample = AnalysisData.sample()

    macro_ref = %{
      "language" => "elixir",
      "kind" => "macro",
      "from_unit" => "Shop.Billing",
      "from_symbol" => nil,
      "to_unit" => "Shop.Accounts",
      "to_symbol" => %{"name" => "validate", "arity" => 1},
      "file" => "lib/shop/billing.ex",
      "line" => 20
    }

    self_ref = %{
      "language" => "elixir",
      "kind" => "remote_call",
      "from_unit" => "Shop.Accounts",
      "from_symbol" => nil,
      "to_unit" => "Shop.Accounts",
      "to_symbol" => %{"name" => "validate", "arity" => 1},
      "file" => "lib/shop/accounts.ex",
      "line" => 30
    }

    data_with_refs = Map.update!(sample, "edges", &[macro_ref, self_ref | &1])

    assert {:ok, [only]} = HygieneDeadCandidates.run(data_with_refs, %{})
    assert only["subject"] == "Shop.Billing.unused/0"

    assert {:ok, findings} =
             HygieneDeadCandidates.run(data_with_refs, %{"edge_kinds" => ["remote_call"]})

    assert Enum.map(findings, & &1["subject"]) == [
             "Shop.Accounts.validate/1",
             "Shop.Billing.unused/0"
           ]
  end

  test "scope and public flag filter the subjects and invalid parameters fail" do
    sample = AnalysisData.sample()

    assert {:ok, [only]} =
             HygieneDeadCandidates.run(sample, %{"scope" => "Shop.Accounts"})

    assert only["subject"] == "Shop.Accounts.validate/1"

    symbols =
      for symbol <- sample["symbols"] do
        Map.put(symbol, "public", false)
      end

    assert HygieneDeadCandidates.run(Map.put(sample, "symbols", symbols), %{}) == {:ok, []}

    assert HygieneDeadCandidates.run(sample, %{"edge_kinds" => ["bogus"]}) ==
             {:error,
              ~s{Unknown edge kind "bogus" for analysis "hygiene.dead_candidates". Declared edge kinds: macro, remote_call.}}
  end

  test "catalog metadata declares the question, parameters and languages" do
    assert HygieneDeadCandidates.id() == "hygiene.dead_candidates"
    assert HygieneDeadCandidates.languages() == ["*"]
    desc = HygieneDeadCandidates.describe()
    assert desc["question"] == "Which public functions have no inbound reference?"
    assert Enum.map(desc["parameters"], & &1["name"]) == ["scope", "edge_kinds", "limit"]
    assert Enum.at(desc["parameters"], 2)["default"] == 100
  end
end
