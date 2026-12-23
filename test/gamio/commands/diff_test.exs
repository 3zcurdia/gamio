defmodule Gamio.Commands.DiffTest do
  use ExUnit.Case, async: true

  alias Gamio.Interface.CLI
  alias Gamio.Test.{Exploration, Sandbox}

  defp seed do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "facts.db")
    :ok = Exploration.seed_imports(db)
    :ok = Exploration.seed_imports_v2(db)
    {dir, db}
  end

  defp call(db, dir, opts) do
    Gamio.API.run("diff", [], Map.merge(%{"cwd" => dir, "db" => db}, opts))
  end

  defp snapshot(db, dir), do: {File.read!(db), dir |> File.ls!() |> Enum.sort()}

  test "diff compares two runs and leaves the store unchanged" do
    {dir, db} = seed()
    before = snapshot(db, dir)

    assert {:ok, %{data: data, warnings: []}} =
             Gamio.API.run("diff", [], %{"cwd" => dir, "db" => db, "from" => "1", "to" => "2"})

    assert data == %{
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
             },
             "from" => 1,
             "to" => 2
           }

    assert snapshot(db, dir) == before
  end

  test "diff reads the same run with zero deltas" do
    {dir, db} = seed()
    before = snapshot(db, dir)

    assert {:ok, %{data: data, warnings: []}} = call(db, dir, %{"from" => "2", "to" => "2"})
    assert data["from"] == 2
    assert data["to"] == 2

    assert data["modules"] == %{
             "added" => [],
             "added_total" => 0,
             "removed" => [],
             "removed_total" => 0
           }

    assert data["cycles"] == %{
             "appeared" => [],
             "appeared_total" => 0,
             "disappeared" => [],
             "disappeared_total" => 0
           }

    assert data["truncated"] == false
    assert data["metrics"]["coverage"] != nil
    assert data["metrics"]["issues"] != nil

    for {_key, triple} <- data["metrics"] do
      assert_zero_triple(triple)
    end

    assert snapshot(db, dir) == before
  end

  defp assert_zero_triple(%{"from" => from, "to" => to, "delta" => delta}) do
    assert from == to
    assert delta == 0
  end

  defp assert_zero_triple(map) when is_map(map) do
    assert map != %{}
    Enum.each(map, fn {_key, value} -> assert_zero_triple(value) end)
  end

  test "diff errors name the missing or invalid run options and store" do
    {dir, db} = seed()

    assert call(db, dir, %{"to" => "2"}) == {:error, "Option --from is required."}

    for value <- ["0", "-1", "abc"] do
      assert call(db, dir, %{"from" => value, "to" => "2"}) ==
               {:error, "Option --from needs a positive integer."}
    end

    assert call(db, dir, %{"from" => "1"}) == {:error, "Option --to is required."}

    assert call(db, dir, %{"from" => "1", "to" => "abc"}) ==
             {:error, "Option --to needs a positive integer."}

    assert call(db, dir, %{"from" => "1", "to" => "2", "bogus" => "1"}) ==
             {:error,
              ~s{Unknown option --bogus for command "diff". Valid options: db, from, include-tests, to.}}

    assert Gamio.API.run("diff", ["extra"], %{
             "cwd" => dir,
             "db" => db,
             "from" => "1",
             "to" => "2"
           }) ==
             {:error, ~s{Command "diff" takes no arguments.}}

    assert call(db, dir, %{"from" => "9", "to" => "2"}) ==
             {:error, "The store at #{db} has no run 9. Run gamio runs to list them."}

    missing = Path.join(dir, "missing.db")

    assert Gamio.API.run("diff", [], %{"cwd" => dir, "db" => missing, "from" => "1", "to" => "2"}) ==
             {:error, "No store at #{missing}. Run gamio collect first."}
  end

  test "diff CLI prints the standard JSON document" do
    {_dir, db} = seed()

    {json, status} = CLI.run(["diff", "--from", "1", "--to", "2", "--db", db])

    assert status == 0
    decoded = Jason.decode!(json)
    assert decoded["ok"] == true
    assert decoded["data"]["from"] == 1
    assert decoded["data"]["to"] == 2
  end
end
