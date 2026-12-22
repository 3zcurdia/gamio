defmodule Gamio.Query.BuilderTest do
  use ExUnit.Case, async: true

  alias Gamio.Query.Builder

  test "find/2 with no filters selects default fields in the default order" do
    assert {:ok, result} = Builder.find("units", %{})

    assert result.fields ==
             ["language", "name", "kind", "group_name", "file", "line", "loc", "documented"]

    assert result.params == []

    assert result.sql ==
             ~s{SELECT "language", "name", "kind", "group_name", "file", "line", "loc", "documented" FROM "units" ORDER BY "language" ASC, "name" ASC}
  end

  test "find/2 builds equality, operator and in filters with bound parameters" do
    where = ~s({"documented":true,"loc":{"gte":10,"lt":30},"name":{"in":["A","B"]},"file":null})
    fields = ~s(["name","loc"])
    order = ~s(["loc desc","name"])

    assert {:ok, result} =
             Builder.find("units", %{"where" => where, "fields" => fields, "order" => order})

    assert result.fields == ["name", "loc"]
    assert result.params == [1, 10, 30, "A", "B"]

    assert result.sql ==
             ~s{SELECT "name", "loc" FROM "units" WHERE "documented" = ? AND "file" IS NULL AND "loc" >= ? AND "loc" < ? AND "name" IN (?, ?) ORDER BY "loc" DESC, "name" ASC}
  end

  test "find/2 rejects malformed fields, unknown fields and duplicates" do
    assert Builder.find("units", %{"fields" => "not json"}) ==
             {:error, "Option --fields needs a JSON array of field names."}

    assert Builder.find("units", %{"fields" => "[]"}) ==
             {:error, "Option --fields needs a JSON array of field names."}

    assert Builder.find("units", %{"fields" => ~s(["name","nope"])}) ==
             {:error, ~s{Unknown field "nope" for entity "units".}}

    assert Builder.find("units", %{"fields" => ~s(["name","name"])}) ==
             {:error, ~s{Option --fields lists field "name" more than once.}}
  end

  test "find/2 rejects malformed where, unknown operators and bad operator values" do
    assert Builder.find("units", %{"where" => "[]"}) ==
             {:error, "Option --where needs a JSON object of field conditions."}

    assert Builder.find("units", %{"where" => ~s({"loc":[1]})}) ==
             {:error, ~s{Invalid value for field "loc" in --where.}}

    assert Builder.find("units", %{"where" => ~s({"loc":{}})}) ==
             {:error, ~s{Invalid value for field "loc" in --where.}}

    assert Builder.find("units", %{"where" => ~s({"loc":{"between":1}})}) ==
             {:error,
              "Unknown operator \"between\" in --where; allowed: eq, ne, lt, lte, gt, gte, like, in."}

    assert Builder.find("units", %{"where" => ~s({"name":{"like":1}})}) ==
             {:error, ~s{Operator "like" in --where needs a string value.}}

    assert Builder.find("units", %{"where" => ~s({"name":{"in":[]}})}) ==
             {:error, ~s{Operator "in" in --where needs a non-empty array of values.}}

    assert Builder.find("units", %{"where" => ~s({"name":{"in":[null]}})}) ==
             {:error, ~s{Invalid value for field "name" in --where.}}

    assert Builder.find("units", %{"where" => ~s({"nope":1})}) ==
             {:error, ~s{Unknown field "nope" for entity "units".}}
  end

  test "find/2 rejects malformed order and bad directions" do
    assert Builder.find("units", %{"order" => "name"}) ==
             {:error, ~s{Option --order needs a JSON array like ["field", "field desc"].}}

    assert Builder.find("units", %{"order" => "[]"}) ==
             {:error, ~s{Option --order needs a JSON array like ["field", "field desc"].}}

    assert Builder.find("units", %{"order" => ~s(["loc sideways"])}) ==
             {:error, ~s{Invalid order direction "sideways" for field "loc"; use asc or desc.}}

    assert Builder.find("units", %{"order" => ~s(["nope"])}) ==
             {:error, ~s{Unknown field "nope" for entity "units".}}
  end

  test "find/2 rejects an unknown entity naming the valid entities" do
    assert Builder.find("tables", %{}) ==
             {:error, "Unknown entity \"tables\". Valid entities: edges, groups, symbols, units."}
  end
end
