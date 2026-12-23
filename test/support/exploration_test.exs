defmodule Gamio.Test.ExplorationTest do
  use ExUnit.Case, async: true

  alias Gamio.Store.SQLite.Reader
  alias Gamio.Test.{Exploration, Sandbox}

  test "facts/0, minimal_facts/0 and go_facts/0 parse the fixtures with their record counts" do
    parsed = Exploration.facts()
    assert parsed.header.language == "elixir"
    assert length(parsed.units) == 4
    assert length(parsed.symbols) == 6
    assert length(parsed.edges) == 5
    assert length(parsed.unresolved) == 2

    assert parsed.counts == %{
             "phase" => 2,
             "edge_kind" => 2,
             "group" => 2,
             "group_edge" => 1,
             "unit" => 4,
             "symbol" => 6,
             "edge" => 5,
             "unresolved" => 2,
             "coverage" => 0,
             "issue" => 0
           }

    minimal = Exploration.minimal_facts()
    assert minimal.header.root == "/tmp/gamio-minimal-root"
    assert length(minimal.units) == 1

    go = Exploration.go_facts()
    assert go.header.language == "go"
    assert length(go.units) == 2
    assert length(go.edges) == 2
  end

  test "seed/1, seed_twice/1 and seed_mixed/1 write readable runs" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "facts.db")

    assert Exploration.seed(db) == :ok
    assert {:ok, %{runs: [run], total: 1}} = Reader.list_runs(db, 20)
    assert run["id"] == 1
    assert run["root"] == "/tmp/gamio-exploration-root"
    assert run["languages"] == ["elixir"]

    db_two = Path.join(dir, "two.db")
    assert Exploration.seed_twice(db_two) == :ok
    assert {:ok, %{runs: [newest, older], total: 2}} = Reader.list_runs(db_two, 20)
    assert newest["id"] == 2
    assert older["id"] == 1

    db_mixed = Path.join(dir, "mixed.db")
    assert Exploration.seed_mixed(db_mixed) == :ok
    assert {:ok, %{runs: [mixed], total: 1}} = Reader.list_runs(db_mixed, 20)
    assert mixed["languages"] == ["elixir", "go"]
  end

  test "golden/1 decodes a golden file" do
    assert Exploration.golden("cli_unknown_command")["ok"] == false
  end
end
