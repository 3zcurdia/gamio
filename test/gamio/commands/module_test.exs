defmodule Gamio.Commands.ModuleTest do
  use ExUnit.Case, async: true

  alias Gamio.Interface.CLI
  alias Gamio.Test.{Exploration, Sandbox}

  defp seed do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "facts.db")
    :ok = Exploration.seed(db)
    {dir, db}
  end

  defp call(db, dir, args, extra \\ %{}) do
    Gamio.API.run("module", args, Map.merge(%{"cwd" => dir, "db" => db}, extra))
  end

  defp snapshot(db, dir), do: {File.read!(db), dir |> File.ls!() |> Enum.sort()}

  test "returns unit facts, attributes, symbols, collapsed edges and unresolved references" do
    {dir, db} = seed()
    assert {:ok, %{data: data, warnings: []}} = call(db, dir, ["Shop.Accounts"], %{"run" => "1"})

    assert data["run_id"] == 1

    assert data["unit"] == %{
             "language" => "elixir",
             "name" => "Shop.Accounts",
             "kind" => "module",
             "group" => "shop",
             "file" => "lib/shop/accounts.ex",
             "line" => 1,
             "loc" => 20,
             "documented" => true,
             "attributes" => %{"behaviours" => ["GenServer"], "struct" => true}
           }

    assert Enum.map(data["symbols"], & &1["name"]) == ["create_user", "find_user", "validate"]

    assert [outgoing] = data["outgoing"]
    assert outgoing["to_unit"] == "Shop.Billing"
    assert outgoing["count"] == 1
    assert data["outgoing_total"] == 1
    assert data["incoming_total"] == 2

    assert Enum.map(data["incoming"], & &1["from_unit"]) == ["Shop.Billing", "Shop.Inventory"]

    assert [unresolved] = data["unresolved"]
    assert unresolved["ref"] == "Shop.Accounts.legacy/0"
    assert unresolved["reason"] == "function not found"
    assert unresolved["line"] == 18

    assert Enum.map(data["neighbors"], & &1["name"]) == ["Shop.Billing", "Shop.Inventory"]
    assert data["coverage"] == nil
    assert data["issues"] == []
  end

  test "reconstructs nested attributes from JSON rows" do
    {dir, db} = seed()
    assert {:ok, %{data: data}} = call(db, dir, ["Shop.Billing"], %{"run" => "1"})

    assert data["unit"]["attributes"] == %{
             "meta" => %{"owner" => "core"},
             "tags" => ["a", "b"]
           }
  end

  test "depth adds neighbours within the requested hops" do
    {dir, db} = seed()
    assert {:ok, %{data: one}} = call(db, dir, ["Shop.Accounts"], %{"run" => "1"})
    assert Enum.map(one["neighbors"], & &1["name"]) == ["Shop.Billing", "Shop.Inventory"]

    assert {:ok, %{data: two}} =
             call(db, dir, ["Shop.Accounts"], %{"run" => "1", "depth" => "2"})

    assert Enum.map(two["neighbors"], & &1["name"]) ==
             ["Shop.Billing", "Shop.Inventory", "Shop.Ledger"]
  end

  test "an unknown unit is an error naming it" do
    {dir, db} = seed()

    assert call(db, dir, ["Nope"], %{"run" => "1"}) ==
             {:error, ~s{Run 1 has no unit named "Nope".}}
  end

  test "--language chooses between units that share a name" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "facts.db")
    :ok = Exploration.seed_mixed(db)

    assert call(db, dir, ["Shop.Accounts"]) ==
             {:error,
              ~s{Run 1 has units named "Shop.Accounts" in several languages: elixir, go. Pass --language to choose one.}}

    assert {:ok, %{data: data}} = call(db, dir, ["Shop.Accounts"], %{"language" => "go"})
    assert data["unit"]["language"] == "go"
    assert [%{"to_unit" => "Shop.Store", "count" => 2}] = data["outgoing"]
  end

  test "reads the newest run by default and --run selects an older run" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "facts.db")
    :ok = Exploration.seed(db)
    :ok = Exploration.seed_minimal(db)

    assert {:ok, %{data: newest}} = call(db, dir, ["Solo.Mod"])
    assert newest["run_id"] == 2
    assert newest["unit"]["name"] == "Solo.Mod"

    assert call(db, dir, ["Shop.Accounts"]) ==
             {:error, ~s{Run 2 has no unit named "Shop.Accounts".}}

    assert {:ok, %{data: older}} = call(db, dir, ["Shop.Accounts"], %{"run" => "1"})
    assert older["run_id"] == 1

    assert call(db, dir, ["Shop.Accounts"], %{"run" => "9"}) ==
             {:error, "The store at #{db} has no run 9. Run gamio runs to list them."}

    empty = Path.join(dir, "empty.db")
    File.touch!(empty)

    assert call(empty, dir, ["Solo.Mod"]) ==
             {:error, "No runs in the store at #{empty}. Run gamio collect first."}
  end

  test "rejects a missing argument and a bad depth" do
    {dir, db} = seed()

    assert call(db, dir, [], %{"run" => "1"}) ==
             {:error, ~s{Command "module" takes one argument: the unit name.}}

    assert call(db, dir, ["a", "b"], %{"run" => "1"}) ==
             {:error, ~s{Command "module" takes one argument: the unit name.}}

    assert call(db, dir, ["Shop.Accounts"], %{"run" => "1", "depth" => "4"}) ==
             {:error, "Option --depth needs a positive integer no larger than 3."}

    assert call(db, dir, ["Shop.Accounts"], %{"run" => "1", "depth" => "0"}) ==
             {:error, "Option --depth needs a positive integer no larger than 3."}

    assert call(db, dir, ["Shop.Accounts"], %{"run" => "1", "format" => "json"}) ==
             {:error,
              ~s{Unknown option --format for command "module". Valid options: db, depth, language, run.}}
  end

  test "module matches the golden file" do
    {_dir, db} = seed()
    {json, status} = CLI.run(["module", "Shop.Accounts", "--db", db, "--run", "1"])
    assert status == 0
    assert Jason.decode!(json) == Exploration.golden("module")
  end

  test "module includes coverage and issues from imported data" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "facts.db")
    :ok = Exploration.seed_imports(db)

    assert {:ok, %{data: data}} = call(db, dir, ["Shop.Accounts"], %{"run" => "1"})
    assert data["coverage"]["covered_lines"] == 3
    assert length(data["coverage"]["symbols"]) == 2
    assert length(data["issues"]) == 2
  end

  test "module leaves the store unchanged" do
    {dir, db} = seed()
    before = snapshot(db, dir)
    assert {:ok, _result} = call(db, dir, ["Shop.Accounts"], %{"run" => "1"})
    assert snapshot(db, dir) == before
  end
end
