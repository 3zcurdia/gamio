defmodule Gamio.Analysis.HygieneUndocumentedPublicTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.HygieneUndocumentedPublic
  alias Gamio.Test.AnalysisData

  test "lists public symbols missing documentation or a type spec" do
    assert {:ok, findings} = HygieneUndocumentedPublic.run(AnalysisData.sample(), %{})

    assert Enum.map(findings, & &1["subject"]) == [
             "Shop.Accounts.create_user/1",
             "Shop.Accounts.validate/1"
           ]

    assert hd(findings) == %{
             "id" => "hygiene.undocumented_public:Shop.Accounts.create_user/1",
             "severity" => "medium",
             "title" => "Undocumented public function",
             "subject" => "Shop.Accounts.create_user/1",
             "metrics" => %{
               "documented" => false,
               "specced" => false,
               "loc" => 17,
               "complexity" => 12,
               "evidence_total" => 1
             },
             "evidence" => [%{"file" => "lib/shop/accounts.ex", "line" => 4}],
             "rationale" => "Public function has neither documentation nor a type spec."
           }

    second = Enum.at(findings, 1)
    assert second["severity"] == "low"
    assert second["rationale"] == "Public function has no type spec."
  end

  test "a nil specced value means the language always has one" do
    sample = AnalysisData.sample()

    symbol = %{
      "language" => "elixir",
      "unit" => "Shop.Accounts",
      "name" => "publish",
      "arity" => 0,
      "kind" => "def",
      "public" => true,
      "file" => "lib/shop/accounts.ex",
      "line_start" => 30,
      "line_end" => 32,
      "loc" => 3,
      "complexity" => nil,
      "documented" => true,
      "specced" => nil
    }

    assert HygieneUndocumentedPublic.run(Map.put(sample, "symbols", [symbol]), %{}) == {:ok, []}

    undocumented = Map.put(symbol, "documented", false)

    assert {:ok, [finding]} =
             HygieneUndocumentedPublic.run(Map.put(sample, "symbols", [undocumented]), %{})

    assert finding["rationale"] == "Public function has no documentation."
    assert finding["metrics"]["specced"] == nil
  end

  test "scope, limit and invalid parameters are enforced" do
    sample = AnalysisData.sample()

    assert {:ok, [_first, _second]} =
             HygieneUndocumentedPublic.run(sample, %{"scope" => "Shop.Accounts"})

    assert HygieneUndocumentedPublic.run(sample, %{"scope" => "Shop.Billing"}) == {:ok, []}

    assert {:ok, all} = HygieneUndocumentedPublic.run(sample, %{"limit" => 1})
    assert length(all) == 2

    assert HygieneUndocumentedPublic.run(sample, %{"nope" => 1}) ==
             {:error,
              ~s{Unknown parameter "nope" for analysis "hygiene.undocumented_public". Valid parameters: scope, limit.}}
  end

  test "catalog metadata declares the question, parameters and languages" do
    assert HygieneUndocumentedPublic.id() == "hygiene.undocumented_public"
    assert HygieneUndocumentedPublic.languages() == ["*"]
    desc = HygieneUndocumentedPublic.describe()
    assert desc["question"] == "Which public functions have no documentation or spec?"
    assert Enum.map(desc["parameters"], & &1["name"]) == ["scope", "limit"]
    assert Enum.at(desc["parameters"], 1)["default"] == 100
  end
end
