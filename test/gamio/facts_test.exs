defmodule Gamio.FactsTest do
  use ExUnit.Case, async: true

  alias Gamio.Facts
  alias Gamio.Test.Sandbox

  defp parse_fixture(name) do
    name
    |> Sandbox.fixture()
    |> File.read!()
    |> String.split("\n")
    |> Facts.parse()
  end

  defp header_line(version) do
    ~s({"record":"header","schema_version":#{version},"language":"elixir","extractor":"e","extractor_version":"1","toolchain":{},"root":"/r","created_at":"2026-12-11T10:00:00Z"})
  end

  defp valid_header_line, do: header_line(1)
  defp bad_version_header_line, do: header_line(9)

  test "parse/1 returns the header, records and counts for a valid file" do
    assert {:ok, file} = parse_fixture("valid_v1.jsonl")

    assert file.header.language == "elixir"
    assert length(file.phases) == 2
    assert length(file.units) == 2
    assert length(file.symbols) == 3
    assert length(file.edges) == 2

    assert file.counts == %{
             "phase" => 2,
             "edge_kind" => 2,
             "group" => 1,
             "group_edge" => 1,
             "unit" => 2,
             "symbol" => 3,
             "edge" => 2,
             "unresolved" => 1
           }

    assert file.warnings == []
  end

  test "parse/1 rejects an unknown schema_version naming the version" do
    assert parse_fixture("unknown_version.jsonl") ==
             {:error,
              ~s(facts file line 1: unknown schema_version 2; this Gamio reads schema_version 1.)}
  end

  test "parse/1 rejects a record missing a required field naming the line" do
    assert parse_fixture("missing_field.jsonl") ==
             {:error, ~s(facts file line 2: record "unit" is missing the required field "kind".)}
  end

  test "parse/1 rejects a reference to an undefined unit naming the line" do
    assert parse_fixture("dangling_reference.jsonl") ==
             {:error,
              ~s(facts file line 2: symbol.unit refers to unit "Missing.Module" that the file does not define.)}
  end

  test "parse/1 rejects a duplicate natural key naming both lines" do
    assert parse_fixture("duplicate_unit.jsonl") ==
             {:error, ~s(facts file line 4: duplicate unit; the first is on line 3.)}
  end

  test "parse/1 rejects an edge kind that no edge_kind record declares" do
    assert parse_fixture("undeclared_edge_kind.jsonl") ==
             {:error,
              ~s(facts file line 4: edge uses kind "unknown_kind" that no edge_kind record declares.)}
  end

  test "parse/1 rejects a line that is not a JSON object" do
    assert Facts.parse([valid_header_line(), "not json"]) ==
             {:error, ~s(facts file line 2: invalid JSON.)}
  end

  test "parse/1 rejects a header after the first record" do
    assert Facts.parse([valid_header_line(), valid_header_line()]) ==
             {:error, ~s(facts file line 2: only the first record may be a header.)}
  end

  test "parse/1 warns about unknown record types and unknown fields" do
    assert {:ok, file} = parse_fixture("unknown_record_and_field.jsonl")

    assert file.warnings == [
             ~s{ignored 1 record(s) of unknown type "coverage".},
             ~s{ignored unknown field "unit.arity_hint" (1 records).}
           ]

    assert file.counts["unit"] == 1

    assert file.units == [
             %{
               name: "MyApp.Repo",
               kind: "module",
               group: "my_app",
               file: "lib/my_app/repo.ex",
               line: 1,
               loc: 5,
               documented: false,
               attributes: %{}
             }
           ]
  end

  test "parse/1 skips blank lines and numbers correctly" do
    assert {:ok, _file} = Facts.parse(["", valid_header_line()])

    assert Facts.parse(["", bad_version_header_line()]) ==
             {:error,
              ~s(facts file line 2: unknown schema_version 9; this Gamio reads schema_version 1.)}
  end

  test "parse/1 rejects a phase status outside ok, failed and skipped" do
    line = ~s({"record":"phase","name":"p","status":"weird","message":null,"counts":{}})

    assert Facts.parse([valid_header_line(), line]) ==
             {:error, ~s(facts file line 2: phase.status must be "ok", "failed" or "skipped".)}
  end

  test "parse/1 rejects a field of the wrong type naming the line" do
    line =
      ~s({"record":"unit","name":"X","kind":"module","group":"g","file":null,"line":null,"loc":"many","documented":false,"attributes":{}})

    assert Facts.parse([valid_header_line(), line]) ==
             {:error, ~s(facts file line 2: unit.loc must be an integer.)}
  end
end
