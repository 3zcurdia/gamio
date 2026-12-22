defmodule Gamio.Analysis.BoundariesNamespaceLeaksTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.BoundariesNamespaceLeaks
  alias Gamio.Test.AnalysisData

  test "reports inbound references to internal units from outside the namespace" do
    assert {:ok, findings} = BoundariesNamespaceLeaks.run(AnalysisData.sample(), %{})

    assert findings == [
             %{
               "id" => "boundaries.namespace_leaks:Shop.Accounts.Internal.Cache",
               "severity" => "low",
               "title" => "Namespace leak into internal module",
               "subject" => "Shop.Accounts.Internal.Cache",
               "metrics" => %{
                 "leaks" => 1,
                 "callers" => 1,
                 "namespace" => "Shop.Accounts",
                 "evidence_total" => 1
               },
               "evidence" => [%{"file" => "lib/shop/billing.ex", "line" => 10}],
               "rationale" =>
                 "1 reference(s) from outside Shop.Accounts reach Shop.Accounts.Internal.Cache."
             }
           ]
  end

  test "edge_kinds, scope and internal_segment change the findings" do
    sample = AnalysisData.sample()

    assert BoundariesNamespaceLeaks.run(sample, %{"edge_kinds" => ["macro"]}) == {:ok, []}

    assert {:ok, [_finding]} =
             BoundariesNamespaceLeaks.run(sample, %{"scope" => "Shop.Accounts"})

    assert BoundariesNamespaceLeaks.run(sample, %{"scope" => "Shop.Billing"}) == {:ok, []}

    unit = %{
      "language" => "elixir",
      "name" => "Foo.Secret.Bar",
      "kind" => "module",
      "group" => "shop",
      "file" => "lib/foo/secret/bar.ex",
      "line" => 1,
      "loc" => 5,
      "documented" => true
    }

    edge = %{
      "language" => "elixir",
      "kind" => "remote_call",
      "from_unit" => "Shop.Billing",
      "from_symbol" => nil,
      "to_unit" => "Foo.Secret.Bar",
      "to_symbol" => nil,
      "file" => "lib/shop/billing.ex",
      "line" => 12
    }

    data =
      sample
      |> Map.update!("units", &[unit | &1])
      |> Map.update!("edges", &[edge | &1])

    assert {:ok, [finding]} =
             BoundariesNamespaceLeaks.run(data, %{"internal_segment" => "Secret"})

    assert finding["subject"] == "Foo.Secret.Bar"

    assert finding["metrics"] == %{
             "leaks" => 1,
             "callers" => 1,
             "namespace" => "Foo",
             "evidence_total" => 1
           }
  end

  test "catalog metadata declares the question, parameters and languages" do
    assert BoundariesNamespaceLeaks.id() == "boundaries.namespace_leaks"
    assert BoundariesNamespaceLeaks.languages() == ["elixir"]
    desc = BoundariesNamespaceLeaks.describe()
    assert desc["question"] == "Where does outside code call into Foo.Internal.*?"

    assert Enum.map(desc["parameters"], & &1["name"]) ==
             ["scope", "edge_kinds", "internal_segment", "limit"]

    assert Enum.at(desc["parameters"], 2)["default"] == "Internal"
    assert Enum.at(desc["parameters"], 3)["default"] == 100
  end
end
