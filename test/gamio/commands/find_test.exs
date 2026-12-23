defmodule Gamio.Commands.FindTest do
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

  defp call(db, dir, extra \\ %{}) do
    Gamio.API.run("find", [], Map.merge(%{"cwd" => dir, "db" => db}, extra))
  end

  defp snapshot(db, dir), do: {File.read!(db), dir |> File.ls!() |> Enum.sort()}

  test "filters units with where, fields and order and converts booleans" do
    {dir, db} = seed()

    opts = %{
      "run" => "1",
      "entity" => "units",
      "where" => ~s({"loc":{"gte":12}}),
      "fields" => ~s(["name","loc","documented"]),
      "order" => ~s(["loc desc","name"]),
      "limit" => "2"
    }

    assert {:ok, %{data: data, warnings: []}} = call(db, dir, opts)

    assert data["run_id"] == 1
    assert data["columns"] == ["name", "loc", "documented"]

    assert data["rows"] == [
             %{"name" => "Shop.Accounts", "loc" => 20, "documented" => true},
             %{"name" => "Shop.Billing", "loc" => 15, "documented" => false}
           ]

    assert data["total"] == 3
    assert data["truncated"] == true
    assert data["next"] == 2

    next_opts = Map.put(opts, "cursor", "2")
    assert {:ok, %{data: next_data}} = call(db, dir, next_opts)
    assert next_data["rows"] == [%{"name" => "Shop.Inventory", "loc" => 12, "documented" => true}]
    assert next_data["total"] == 3
    assert next_data["truncated"] == false
    assert next_data["next"] == nil
  end

  test "filters symbols, edges and groups with operators" do
    {dir, db} = seed()

    assert {:ok, %{data: symbols}} =
             call(db, dir, %{
               "run" => "1",
               "entity" => "symbols",
               "where" => ~s({"public":true,"complexity":{"gte":3}}),
               "fields" => ~s(["name","complexity"]),
               "order" => ~s(["complexity desc","name"])
             })

    assert symbols["rows"] == [
             %{"name" => "charge", "complexity" => 4},
             %{"name" => "create_user", "complexity" => 3}
           ]

    assert {:ok, %{data: edges}} =
             call(db, dir, %{
               "run" => "1",
               "entity" => "edges",
               "where" => ~s({"kind":"import"}),
               "fields" => ~s(["from_unit","to_unit","kind"])
             })

    assert edges["rows"] == [
             %{"from_unit" => "Shop.Billing", "to_unit" => "Shop.Accounts", "kind" => "import"}
           ]

    assert {:ok, %{data: groups}} =
             call(db, dir, %{
               "run" => "1",
               "entity" => "groups",
               "where" => ~s({"external":true}),
               "fields" => ~s(["name","external"])
             })

    assert groups["rows"] == [%{"name" => "dep", "external" => true}]

    assert {:ok, %{data: specced}} =
             call(db, dir, %{
               "run" => "1",
               "entity" => "symbols",
               "where" => ~s({"unit_name":"Shop.Accounts"}),
               "fields" => ~s(["name","specced"])
             })

    assert specced["rows"] == [
             %{"name" => "create_user", "specced" => false},
             %{"name" => "find_user", "specced" => true},
             %{"name" => "validate", "specced" => nil}
           ]

    assert {:ok, %{data: like}} =
             call(db, dir, %{
               "run" => "1",
               "entity" => "units",
               "where" => ~s({"name":{"like":"Shop.A%"},"kind":{"in":["module"]}}),
               "fields" => ~s(["name"])
             })

    assert like["rows"] == [%{"name" => "Shop.Accounts"}]
  end

  test "paginates find rows with total and next" do
    {dir, db} = seed()

    opts = %{
      "run" => "1",
      "entity" => "units",
      "fields" => ~s(["name"]),
      "order" => ~s(["name"]),
      "limit" => "2"
    }

    assert {:ok, %{data: first}} = call(db, dir, opts)
    assert first["rows"] == [%{"name" => "Shop.Accounts"}, %{"name" => "Shop.Billing"}]
    assert first["total"] == 4
    assert first["truncated"] == true
    assert first["next"] == 2

    assert {:ok, %{data: second}} = call(db, dir, Map.put(opts, "cursor", "2"))
    assert second["rows"] == [%{"name" => "Shop.Inventory"}, %{"name" => "Shop.Ledger"}]
    assert second["total"] == 4
    assert second["truncated"] == false
    assert second["next"] == nil
  end

  test "reads the newest run by default and --run selects an older run" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "facts.db")
    :ok = Exploration.seed(db)
    :ok = Exploration.seed_minimal(db)

    assert {:ok, %{data: newest}} =
             call(db, dir, %{"entity" => "units", "fields" => ~s(["name"])})

    assert newest["run_id"] == 2
    assert newest["rows"] == [%{"name" => "Solo.Mod"}]

    assert {:ok, %{data: older}} =
             call(db, dir, %{"run" => "1", "entity" => "units", "fields" => ~s(["name"])})

    assert older["run_id"] == 1
    assert length(older["rows"]) == 4

    assert call(db, dir, %{"run" => "9", "entity" => "units"}) ==
             {:error, "The store at #{db} has no run 9. Run gamio runs to list them."}

    empty = Path.join(dir, "empty.db")
    File.touch!(empty)

    assert call(empty, dir, %{"entity" => "units"}) ==
             {:error, "No runs in the store at #{empty}. Run gamio collect first."}
  end

  test "rejects missing or unknown entity, bad JSON fields and limits with exact messages" do
    {dir, db} = seed()

    assert call(db, dir, %{"run" => "1"}) ==
             {:error, "Option --entity is required: edges, groups, symbols, units."}

    assert call(db, dir, %{"run" => "1", "entity" => "tables"}) ==
             {:error, "Unknown entity \"tables\". Valid entities: edges, groups, symbols, units."}

    assert call(db, dir, %{"run" => "1", "entity" => "units", "where" => "[]"}) ==
             {:error, "Option --where needs a JSON object of field conditions."}

    assert call(db, dir, %{"run" => "1", "entity" => "units", "fields" => "x"}) ==
             {:error, "Option --fields needs a JSON array of field names."}

    assert call(db, dir, %{"run" => "1", "entity" => "units", "order" => "x"}) ==
             {:error, ~s{Option --order needs a JSON array like ["field", "field desc"].}}

    assert call(db, dir, %{"run" => "1", "entity" => "units", "fields" => ~s(["nope"])}) ==
             {:error, ~s{Unknown field "nope" for entity "units".}}

    assert call(db, dir, %{"run" => "1", "entity" => "units", "limit" => "1001"}) ==
             {:error, "Option --limit needs a positive integer no larger than 1000."}

    assert call(db, dir, %{"run" => "1", "entity" => "units", "cursor" => "-1"}) ==
             {:error, "Option --cursor needs a non-negative integer."}

    assert Gamio.API.run("find", ["extra"], %{"cwd" => dir, "db" => db}) ==
             {:error, ~s{Command "find" takes no arguments.}}
  end

  test "find matches the golden file" do
    {_dir, db} = seed()

    {json, status} =
      CLI.run([
        "find",
        "--db",
        db,
        "--run",
        "1",
        "--entity",
        "units",
        "--where",
        ~s({"loc":{"gte":12}}),
        "--fields",
        ~s(["name","loc","documented"]),
        "--order",
        ~s(["loc desc","name"])
      ])

    assert status == 0
    assert Jason.decode!(json) == Exploration.golden("find")
  end

  test "find leaves the store unchanged" do
    {dir, db} = seed()
    before = snapshot(db, dir)
    assert {:ok, _result} = call(db, dir, %{"run" => "1", "entity" => "groups"})
    assert snapshot(db, dir) == before
  end
end
