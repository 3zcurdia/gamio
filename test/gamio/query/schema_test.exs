defmodule Gamio.Query.SchemaTest do
  use ExUnit.Case, async: true

  alias Gamio.Query.Schema

  @table_names [
    "meta",
    "runs",
    "run_sources",
    "phase_results",
    "phase_counts",
    "source_toolchains",
    "edge_kinds",
    "groups",
    "group_edges",
    "units",
    "unit_attributes",
    "symbols",
    "edges",
    "unresolved",
    "coverage",
    "issues",
    "history_runs",
    "history_commits",
    "history_commit_files",
    "history_files"
  ]

  test "tables/0 returns twenty tables in schema order with complete column metadata" do
    tables = Schema.tables()

    assert Enum.map(tables, & &1["name"]) == @table_names
    assert Enum.map(tables, & &1["columns"]) |> List.flatten() |> length() == 126

    assert Schema.table("coverage")["columns"] |> length() == 8
    assert Schema.table("issues")["meaning"] == "Credo issues imported for a run."
    assert Schema.table("history_runs")["columns"] |> length() == 6

    assert Schema.table("history_commits")["meaning"] ==
             "Commits collected for a run, with mailmap author names and dates."

    assert Schema.table("history_runs")["columns"]
           |> Enum.find(&(&1["name"] == "message"))
           |> Map.get("nullable") == true

    for table <- tables, column <- table["columns"] do
      assert Map.keys(column) |> Enum.sort() == ["meaning", "name", "nullable", "type", "unit"]
      assert column["type"] in ["TEXT", "INTEGER"]
      assert is_binary(column["meaning"]) and column["meaning"] != ""
      assert is_boolean(column["nullable"])
      assert is_binary(column["unit"]) or is_nil(column["unit"])
    end

    units = Schema.table("units")
    loc = Enum.find(units["columns"], &(&1["name"] == "loc"))
    assert loc["unit"] == "lines"
    assert loc["nullable"] == false
  end

  test "table/1 returns one table and nil for an unknown name" do
    assert Schema.table("units")["name"] == "units"
    assert Schema.table("nope") == nil
  end

  test "table_names/0 returns the sorted names" do
    expected = Enum.sort(@table_names)
    assert Schema.table_names() == expected
  end

  test "entity/1 exposes fields, default order and boolean fields for the four entities" do
    assert Schema.entity_names() == ["edges", "groups", "symbols", "units"]

    units = Schema.entity("units")

    assert units.fields ==
             ["language", "name", "kind", "group_name", "file", "line", "loc", "documented"]

    assert units.default_order == [{"language", "asc"}, {"name", "asc"}]
    assert units.boolean_fields == ["documented"]
    assert Schema.entity("nope") == nil
  end

  test "boolean_field?/2 is true only for declared boolean fields" do
    assert Schema.boolean_field?("units", "documented")
    assert Schema.boolean_field?("groups", "external")
    assert Schema.boolean_field?("symbols", "specced")
    refute Schema.boolean_field?("units", "name")
    refute Schema.boolean_field?("nope", "documented")
  end
end
