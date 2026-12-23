defmodule Gamio.Analysis.DataEctoGraphTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.DataEctoGraph
  alias Gamio.Analysis.Params
  alias Gamio.Test.AnalysisData

  test "returns the association graph as data" do
    assert {:ok, [finding]} = DataEctoGraph.run(AnalysisData.sample_with_imports(), %{})

    assert finding == %{
             "id" => "data.ecto_graph",
             "severity" => "low",
             "title" => "Ecto association graph",
             "subject" => "Ecto schema graph",
             "metrics" => %{
               "nodes" => ["Shop.Accounts", "Shop.Billing"],
               "nodes_total" => 2,
               "edges_total" => 1,
               "edges" => [
                 %{
                   "from_unit" => "Shop.Accounts",
                   "to_unit" => "Shop.Billing",
                   "kind" => "association",
                   "name" => nil,
                   "file" => "lib/shop/accounts.ex",
                   "line" => 8
                 }
               ],
               "evidence_total" => 1
             },
             "evidence" => [%{"file" => "lib/shop/accounts.ex", "line" => 8}],
             "rationale" =>
               "2 Ecto schema modules with 1 associations between them; 0 schemas have none."
           }
  end

  test "scope keeps only the subgraph whose endpoints match the namespace" do
    data = AnalysisData.sample_with_imports()

    assert DataEctoGraph.run(data, %{"scope" => "Shop.Accounts"}) == {:ok, []}
    assert {:ok, [_finding]} = DataEctoGraph.run(data, %{"scope" => "Shop"})

    extended = %{
      data
      | "edges" =>
          data["edges"] ++
            [
              %{
                "language" => "elixir",
                "kind" => "ecto_assoc",
                "from_unit" => "Shop.Billing",
                "from_symbol" => nil,
                "to_unit" => "Shop.Ledger",
                "to_symbol" => nil,
                "file" => "lib/shop/billing.ex",
                "line" => 3
              }
            ]
    }

    assert {:ok, [finding]} = DataEctoGraph.run(extended, %{})

    assert finding["metrics"]["nodes"] == ["Shop.Accounts", "Shop.Billing", "Shop.Ledger"]

    assert finding["metrics"]["edges"] == [
             %{
               "from_unit" => "Shop.Accounts",
               "to_unit" => "Shop.Billing",
               "kind" => "association",
               "name" => nil,
               "file" => "lib/shop/accounts.ex",
               "line" => 8
             },
             %{
               "from_unit" => "Shop.Billing",
               "to_unit" => "Shop.Ledger",
               "kind" => "association",
               "name" => nil,
               "file" => "lib/shop/billing.ex",
               "line" => 3
             }
           ]
  end

  test "caps the metrics edge list at 100 with totals" do
    data = AnalysisData.sample_with_imports()

    edges =
      Enum.map(0..100, fn n ->
        %{
          "language" => "elixir",
          "kind" => "ecto_assoc",
          "from_unit" => "M#{n}",
          "from_symbol" => nil,
          "to_unit" => "M#{n + 1}",
          "to_symbol" => nil,
          "file" => "lib/m.ex",
          "line" => n
        }
      end)

    assert {:ok, [finding]} = DataEctoGraph.run(%{data | "edges" => edges}, %{})

    assert length(finding["metrics"]["edges"]) == 100
    assert finding["metrics"]["edges_total"] == 101
    assert finding["metrics"]["nodes_total"] == 102
    assert finding["metrics"]["evidence_total"] == 101
    assert length(finding["evidence"]) == 20
  end

  test "returns no findings when Ecto data exists but no edge matches" do
    data = AnalysisData.sample_with_imports()

    filtered = %{
      data
      | "edges" => Enum.reject(data["edges"], &(&1["kind"] == "ecto_assoc"))
    }

    assert DataEctoGraph.run(filtered, %{}) == {:ok, []}
  end

  test "keeps the kind and name of each association and lists schemas without one" do
    data = AnalysisData.sample_with_imports()
    [assoc] = Enum.filter(data["edges"], &(&1["kind"] == "ecto_assoc"))

    edges =
      for {kind, name, line} <- [{"belongs_to", "author", 4}, {"belongs_to", "editor", 5}] do
        symbol = %{"name" => name, "arity" => nil}
        Map.merge(assoc, %{"kind" => "ecto_" <> kind, "from_symbol" => symbol, "line" => line})
      end

    units =
      Enum.map(data["units"], fn unit ->
        if unit["name"] == "Shop.Ledger", do: Map.put(unit, "flags", ["ecto_schema"]), else: unit
      end)

    data = Map.merge(data, %{"edges" => edges, "units" => units})
    assert {:ok, [%{"metrics" => metrics}]} = DataEctoGraph.run(data, %{})

    assert Enum.map(metrics["edges"], &{&1["kind"], &1["name"]}) ==
             [{"belongs_to", "author"}, {"belongs_to", "editor"}]

    assert metrics["nodes"] == ["Shop.Accounts", "Shop.Billing", "Shop.Ledger"]
    assert metrics["nodes_total"] == 3

    assert {:ok, [alone]} = DataEctoGraph.run(data, %{"scope" => "Shop.Ledger"})
    assert {alone["metrics"]["nodes"], alone["metrics"]["edges"]} == {["Shop.Ledger"], []}
  end

  test "refuses runs without Ecto data with the missing-data message" do
    message = "This run has no Ecto association data. Run gamio collect with --phases ecto."

    assert DataEctoGraph.run(AnalysisData.sample(), %{}) == {:error, message}

    data = %{
      AnalysisData.sample_with_imports()
      | "phases" => [%{"language" => "elixir", "name" => "source", "status" => "ok"}]
    }

    assert DataEctoGraph.run(data, %{}) == {:error, message}
  end

  test "invalid parameters are refused" do
    data = AnalysisData.sample_with_imports()

    assert DataEctoGraph.run(data, %{"nope" => 1}) ==
             Params.validate_keys(%{"nope" => 1}, "data.ecto_graph", ["scope"])

    assert DataEctoGraph.run(data, %{"scope" => 1}) ==
             {:error,
              "Analysis \"data.ecto_graph\" parameter \"scope\" needs a non-empty string."}
  end

  test "catalog metadata declares the question, parameters and languages" do
    assert DataEctoGraph.id() == "data.ecto_graph"
    assert DataEctoGraph.languages() == ["elixir"]

    describe = DataEctoGraph.describe()
    assert describe["question"] == "How are Ecto schemas associated?"
    assert Enum.map(describe["parameters"], & &1["name"]) == ["scope"]
  end
end
