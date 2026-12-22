defmodule Gamio.Commands.SharedTest do
  use ExUnit.Case, async: true

  alias Gamio.Commands.Shared

  defp parsed_file do
    "test/fixtures/facts/valid_v1.jsonl"
    |> File.read!()
    |> String.split("\n")
    |> Gamio.Facts.parse()
    |> elem(1)
  end

  defp phase(name, status, message) do
    %{name: name, status: status, message: message, counts: %{}}
  end

  test "context/3 uses --db when given and .gamio/facts.db under the directory otherwise" do
    adapters = [store: :store, git: :git]

    assert Shared.context(%{"db" => "/x.db"}, "/r", adapters) ==
             %Gamio.Context{db_path: "/x.db", store: :store, git: :git}

    assert Shared.context(%{}, "/r", adapters).db_path == "/r/.gamio/facts.db"
  end

  test "reject_failed_phases/2 names every failed phase of every file" do
    files = [
      %{phases: [phase("source", "ok", nil), phase("beam", "failed", "no beams")]},
      %{phases: [phase("xref", "failed", nil), phase("deps", "skipped", "off")]}
    ]

    assert Shared.reject_failed_phases(files, "Cannot collect") ==
             {:error, ~s(Cannot collect: phase "beam" failed: no beams; phase "xref" failed)}

    assert Shared.reject_failed_phases([%{phases: [phase("a", "skipped", "x")]}], "P") == :ok
  end

  test "source/1 summarises one facts file" do
    file = parsed_file()
    source = Shared.source(file)

    assert source["language"] == file.header.language
    assert source["extractor"] == file.header.extractor
    assert source["counts"] == file.counts

    assert Enum.map(source["phases"], & &1["name"]) == Enum.map(file.phases, & &1.name)
  end

  test "timestamp/0 is an ISO 8601 UTC time" do
    assert {:ok, _datetime, 0} = DateTime.from_iso8601(Shared.timestamp())
  end
end
