defmodule Gamio.Analysis.BoundariesCrossAppTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.BoundariesCrossApp
  alias Gamio.Test.AnalysisData

  test "flags group edges not allowed by the default rule" do
    assert {:ok, findings} = BoundariesCrossApp.run(AnalysisData.sample(), %{})

    assert findings == [
             %{
               "id" => "boundaries.cross_app:web->shop:dependency",
               "severity" => "high",
               "title" => "Cross-application dependency",
               "subject" => "web -> shop",
               "metrics" => %{
                 "from" => "web",
                 "to" => "shop",
                 "kind" => "dependency",
                 "language" => "elixir",
                 "evidence_total" => 0
               },
               "evidence" => [],
               "rationale" =>
                 "Group web depends on shop (dependency), which is neither an external group nor listed in allowed. The dependency is declared in the build file of group web, at path apps/web."
             }
           ]
  end

  test "allowed edges and external targets pass, scope filters by from group" do
    assert BoundariesCrossApp.run(AnalysisData.sample(), %{
             "allowed" => %{"web" => ["shop"]}
           }) == {:ok, []}

    assert {:ok, [finding]} =
             BoundariesCrossApp.run(AnalysisData.sample(), %{"scope" => "web"})

    assert finding["subject"] == "web -> shop"

    assert BoundariesCrossApp.run(AnalysisData.sample(), %{"scope" => "shop"}) == {:ok, []}
  end

  test "invalid allowed settings are refused with exact messages" do
    assert BoundariesCrossApp.run(AnalysisData.sample(), %{
             "allowed" => %{"web" => ["bogus"]}
           }) ==
             {:error,
              ~s{Analysis "boundaries.cross_app" parameter "allowed" names unknown group "bogus". Known groups: dep, shop, web.}}

    assert BoundariesCrossApp.run(AnalysisData.sample(), %{"allowed" => []}) ==
             {:error,
              ~s{Analysis "boundaries.cross_app" parameter "allowed" needs an object mapping group names to arrays of group names.}}
  end

  test "catalog metadata declares the question, parameters and languages" do
    assert BoundariesCrossApp.id() == "boundaries.cross_app"
    assert BoundariesCrossApp.languages() == ["*"]
    desc = BoundariesCrossApp.describe()
    assert desc["question"] == "Which group edges break the allowed layering?"
    assert Enum.map(desc["parameters"], & &1["name"]) == ["scope", "allowed", "limit"]
    assert Enum.at(desc["parameters"], 2)["default"] == 100
  end
end
