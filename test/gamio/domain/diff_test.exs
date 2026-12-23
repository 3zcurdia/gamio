defmodule Gamio.DiffTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.CouplingCycles
  alias Gamio.Diff
  alias Gamio.Store.SQLite.Reader
  alias Gamio.Test.{Exploration, Sandbox}

  defp snapshot(seed_fun) do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "facts.db")
    :ok = seed_fun.(db)
    {:ok, data} = Reader.analysis_data(db, 1)
    data
  end

  defp cycles(data) do
    {:ok, findings} = CouplingCycles.run(data, %{})

    Enum.map(findings, fn finding ->
      %{
        "members" => finding["metrics"]["members"],
        "layering" => finding["metrics"]["layering"]
      }
    end)
  end

  test "compare/4 reports added and removed units, cycles and metric deltas" do
    from_data = snapshot(&Exploration.seed_imports/1)
    to_data = snapshot(&Exploration.seed_imports_v2/1)

    result = Diff.compare(from_data, to_data, cycles(from_data), cycles(to_data))

    assert result == %{
             "modules" => %{
               "added" => [%{"language" => "elixir", "name" => "Shop.Inventory"}],
               "added_total" => 1,
               "removed" => [%{"language" => "elixir", "name" => "Shop.Post"}],
               "removed_total" => 1
             },
             "cycles" => %{
               "appeared" => [
                 %{
                   "members" => ["Shop.Billing", "Shop.Inventory"],
                   "layering" => ["Shop.Billing", "Shop.Inventory"]
                 }
               ],
               "appeared_total" => 1,
               "disappeared" => [
                 %{
                   "members" => ["Shop.Accounts", "Shop.Billing"],
                   "layering" => ["Shop.Accounts", "Shop.Billing"]
                 }
               ],
               "disappeared_total" => 1
             },
             "truncated" => false,
             "metrics" => %{
               "units" => %{"from" => 4, "to" => 4, "delta" => 0},
               "symbols" => %{"from" => 3, "to" => 4, "delta" => 1},
               "edges" => %{"from" => 2, "to" => 3, "delta" => 1},
               "unresolved" => %{"from" => 1, "to" => 0, "delta" => -1},
               "lines_of_code" => %{"from" => 46, "to" => 43, "delta" => -3},
               "complexity" => %{"from" => 16, "to" => 18, "delta" => 2},
               "coverage" => %{
                 "covered_lines" => %{"from" => 11, "to" => 13, "delta" => 2},
                 "relevant_lines" => %{"from" => 26, "to" => 26, "delta" => 0}
               },
               "issues" => %{
                 "total" => %{"from" => 3, "to" => 2, "delta" => -1},
                 "by_severity" => %{
                   "readability" => %{"from" => 1, "to" => 0, "delta" => -1},
                   "refactor" => %{"from" => 1, "to" => 1, "delta" => 0},
                   "warning" => %{"from" => 1, "to" => 1, "delta" => 0}
                 }
               }
             }
           }
  end

  test "compare/4 returns null coverage and issues when either run lacks them" do
    imports = snapshot(&Exploration.seed_imports/1)
    exploration = snapshot(&Exploration.seed/1)

    result = Diff.compare(imports, exploration, [], [])
    assert result["metrics"]["coverage"] == nil
    assert result["metrics"]["issues"] == nil

    without_coverage_phase = %{
      imports
      | "phases" => Enum.reject(imports["phases"], &(&1["name"] == "coverage"))
    }

    result = Diff.compare(imports, without_coverage_phase, [], [])
    assert result["metrics"]["coverage"] == nil

    same = Diff.compare(exploration, exploration, cycles(exploration), cycles(exploration))

    assert same["modules"] == %{
             "added" => [],
             "added_total" => 0,
             "removed" => [],
             "removed_total" => 0
           }

    assert same["cycles"] == %{
             "appeared" => [],
             "appeared_total" => 0,
             "disappeared" => [],
             "disappeared_total" => 0
           }

    assert same["truncated"] == false
    assert same["metrics"]["coverage"] == nil
    assert same["metrics"]["issues"] == nil

    for key <- ["units", "symbols", "edges", "unresolved", "lines_of_code", "complexity"] do
      triple = same["metrics"][key]
      assert triple["from"] == triple["to"], "expected zero delta for #{key}"
      assert triple["delta"] == 0
    end
  end

  test "compare/4 caps the module lists at 100 with totals and truncated" do
    empty = %{
      "units" => [],
      "symbols" => [],
      "edges" => [],
      "edge_kinds" => [],
      "phases" => []
    }

    to_data = %{
      empty
      | "units" => Enum.map(0..100, fn n -> %{"language" => "elixir", "name" => "M#{n}"} end)
    }

    result = Diff.compare(empty, to_data, [], [])

    assert length(result["modules"]["added"]) == 100
    assert result["modules"]["added_total"] == 101
    assert result["modules"]["removed"] == []
    assert result["modules"]["removed_total"] == 0
    assert result["truncated"] == true
  end

  test "compare/4 compares cycles by member set, not layering" do
    data = snapshot(&Exploration.seed/1)

    from_cycles = [%{"members" => ["A", "B"], "layering" => ["A", "B"]}]

    to_cycles = [
      %{"members" => ["A", "B"], "layering" => ["B", "A"]},
      %{"members" => ["Z"], "layering" => ["Z"]},
      %{"members" => ["C", "D"], "layering" => ["D", "C"]}
    ]

    result = Diff.compare(data, data, from_cycles, to_cycles)

    assert result["cycles"]["disappeared"] == []

    assert Enum.map(result["cycles"]["appeared"], & &1["members"]) == [["C", "D"], ["Z"]]
  end
end
