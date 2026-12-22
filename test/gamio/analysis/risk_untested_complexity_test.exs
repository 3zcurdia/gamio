defmodule Gamio.Analysis.RiskUntestedComplexityTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.Params
  alias Gamio.Analysis.RiskUntestedComplexity
  alias Gamio.Test.AnalysisData

  test "ranks complex poorly covered functions by risk score" do
    assert {:ok, findings} = RiskUntestedComplexity.run(AnalysisData.sample_with_imports(), %{})

    assert Enum.map(findings, & &1["subject"]) == [
             "Shop.Accounts.create_user/1",
             "Shop.Billing.charge/2"
           ]

    assert hd(findings) == %{
             "id" => "risk.untested_complexity:Shop.Accounts.create_user/1",
             "severity" => "high",
             "title" => "Complex function with poor coverage",
             "subject" => "Shop.Accounts.create_user/1",
             "metrics" => %{
               "complexity" => 12,
               "covered_lines" => 2,
               "relevant_lines" => 8,
               "uncovered_lines" => 6,
               "risk_score" => 72,
               "evidence_total" => 1
             },
             "evidence" => [%{"file" => "lib/shop/accounts.ex", "line" => 4}],
             "rationale" =>
               "Cyclomatic complexity 12; 2 of 8 lines covered (6 uncovered); risk score 72."
           }

    second = Enum.at(findings, 1)
    assert second["severity"] == "medium"

    assert second["metrics"] == %{
             "complexity" => 8,
             "covered_lines" => 5,
             "relevant_lines" => 8,
             "uncovered_lines" => 3,
             "risk_score" => 24,
             "evidence_total" => 1
           }
  end

  test "applies the complexity threshold and scope, and never the limit" do
    data = AnalysisData.sample_with_imports()

    assert {:ok, [only]} = RiskUntestedComplexity.run(data, %{"scope" => "Shop.Billing"})
    assert only["subject"] == "Shop.Billing.charge/2"

    assert {:ok, both} = RiskUntestedComplexity.run(data, %{"limit" => 1})
    assert length(both) == 2

    lowered = %{
      data
      | "symbols" =>
          Enum.map(data["symbols"], fn symbol ->
            if symbol["name"] == "create_user",
              do: %{symbol | "complexity" => 4},
              else: symbol
          end),
        "coverage" =>
          Enum.reject(data["coverage"], fn row ->
            row["symbol"] == %{"name" => "charge", "arity" => 2, "kind" => "def"}
          end)
    }

    assert RiskUntestedComplexity.run(lowered, %{}) == {:ok, []}

    exact = %{
      data
      | "coverage" =>
          Enum.map(data["coverage"], fn row ->
            if row["symbol"] == %{"name" => "create_user", "arity" => 1, "kind" => "def"} do
              %{row | "covered_lines" => 8, "relevant_lines" => 10}
            else
              row
            end
          end)
    }

    assert {:ok, findings} = RiskUntestedComplexity.run(exact, %{})

    assert Enum.map(findings, & &1["subject"]) == ["Shop.Billing.charge/2"]

    missing = %{
      data
      | "coverage" =>
          Enum.reject(data["coverage"], fn row ->
            row["symbol"] == %{"name" => "create_user", "arity" => 1, "kind" => "def"}
          end)
    }

    assert {:ok, findings} = RiskUntestedComplexity.run(missing, %{})

    assert Enum.map(findings, & &1["subject"]) == ["Shop.Billing.charge/2"]
  end

  test "refuses runs without coverage data with the missing-data message" do
    message = "This run has no coverage data. Run gamio collect with --coverage PATH."

    assert RiskUntestedComplexity.run(AnalysisData.sample(), %{}) == {:error, message}

    data = %{
      AnalysisData.sample_with_imports()
      | "phases" => [%{"language" => "elixir", "name" => "source", "status" => "ok"}]
    }

    assert RiskUntestedComplexity.run(data, %{}) == {:error, message}
  end

  test "invalid parameters are refused with exact messages" do
    data = AnalysisData.sample_with_imports()

    assert RiskUntestedComplexity.run(data, %{"nope" => 1}) ==
             Params.validate_keys(%{"nope" => 1}, "risk.untested_complexity", ["scope", "limit"])

    assert RiskUntestedComplexity.run(data, %{"scope" => 1}) ==
             {:error,
              "Analysis \"risk.untested_complexity\" parameter \"scope\" needs a non-empty string."}
  end

  test "catalog metadata declares the question, parameters and languages" do
    assert RiskUntestedComplexity.id() == "risk.untested_complexity"
    assert RiskUntestedComplexity.languages() == ["elixir"]

    describe = RiskUntestedComplexity.describe()
    assert describe["question"] == "Which code is complex and poorly covered?"
    assert Enum.map(describe["parameters"], & &1["name"]) == ["scope", "limit"]

    limit = Enum.find(describe["parameters"], &(&1["name"] == "limit"))
    assert limit["default"] == 10
  end
end
