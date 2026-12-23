defmodule Gamio.Commands.GraphTest do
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
    Gamio.API.run("graph", [], Map.merge(%{"cwd" => dir, "db" => db}, extra))
  end

  defp snapshot(db, dir), do: {File.read!(db), dir |> File.ls!() |> Enum.sort()}

  test "scope all returns every unit as nodes and every collapsed edge sorted" do
    {dir, db} = seed()
    assert {:ok, %{data: data, warnings: []}} = call(db, dir, %{"run" => "1"})

    assert data["run_id"] == 1

    assert Enum.map(data["nodes"], & &1["name"]) ==
             ["Shop.Accounts", "Shop.Billing", "Shop.Inventory", "Shop.Ledger"]

    assert length(data["edges"]) == 5
    assert data["total"] == 5
    assert data["truncated"] == false
    first = hd(data["edges"])
    assert first["from_unit"] == "Shop.Accounts"
    assert first["to_unit"] == "Shop.Billing"
    assert first["kind"] == "remote_call"
    assert first["count"] == 1
    refute Map.has_key?(data, "mermaid")
  end

  test "scope unit follows direction and depth" do
    {dir, db} = seed()

    opts = %{"run" => "1", "scope" => "unit:Shop.Inventory", "direction" => "out", "depth" => "1"}
    assert {:ok, %{data: data}} = call(db, dir, opts)

    assert Enum.map(data["nodes"], & &1["name"]) ==
             ["Shop.Accounts", "Shop.Inventory", "Shop.Ledger"]

    assert Enum.map(data["edges"], &{&1["from_unit"], &1["to_unit"]}) ==
             [{"Shop.Inventory", "Shop.Accounts"}, {"Shop.Inventory", "Shop.Ledger"}]

    deeper = Map.put(opts, "depth", "2")
    assert {:ok, %{data: deep}} = call(db, dir, deeper)
    assert length(deep["nodes"]) == 4
    assert length(deep["edges"]) == 5

    incoming = Map.put(opts, "direction", "in")
    assert {:ok, %{data: inc}} = call(db, dir, incoming)
    assert Enum.map(inc["nodes"], & &1["name"]) == ["Shop.Billing", "Shop.Inventory"]
    assert length(inc["edges"]) == 1
  end

  test "scope group and edge-kinds filter the graph" do
    {dir, db} = seed()

    assert {:ok, %{data: shop}} = call(db, dir, %{"run" => "1", "scope" => "group:shop"})
    assert length(shop["nodes"]) == 4
    assert length(shop["edges"]) == 5

    assert {:ok, %{data: dep}} = call(db, dir, %{"run" => "1", "scope" => "group:dep"})
    assert dep["nodes"] == []
    assert dep["edges"] == []

    assert {:ok, %{data: filtered}} =
             call(db, dir, %{"run" => "1", "edge-kinds" => "import"})

    assert length(filtered["nodes"]) == 4
    assert [edge] = filtered["edges"]
    assert edge["kind"] == "import"
  end

  test "--mermaid keeps nodes and edges and adds the text" do
    {dir, db} = seed()
    assert {:ok, %{data: data}} = call(db, dir, %{"run" => "1", "mermaid" => "true"})
    assert length(data["nodes"]) == 4
    assert length(data["edges"]) == 5

    assert data["mermaid"] ==
             Enum.join(
               [
                 "flowchart LR",
                 ~s{  n0["Shop.Accounts"]},
                 ~s{  n1["Shop.Billing"]},
                 ~s{  n2["Shop.Inventory"]},
                 ~s{  n3["Shop.Ledger"]},
                 "  n0 -->|remote_call| n1",
                 "  n1 -->|import| n0",
                 "  n1 -->|remote_call| n2",
                 "  n2 -->|remote_call| n0",
                 "  n2 -->|remote_call| n3"
               ],
               "\n"
             )
  end

  test "--limit caps collapsed edges and --language chooses between units that share a name" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "facts.db")
    :ok = Exploration.seed_mixed(db)

    assert {:ok, %{data: capped}} = call(db, dir, %{"limit" => "2"})
    assert length(capped["edges"]) == 2
    assert capped["total"] == 6
    assert capped["truncated"] == true

    assert call(db, dir, %{"scope" => "unit:Shop.Accounts"}) ==
             {:error,
              ~s{Run 1 has units named "Shop.Accounts" in several languages: elixir, go. Pass --language to choose one.}}

    assert {:ok, %{data: go}} =
             call(db, dir, %{"scope" => "unit:Shop.Accounts", "language" => "go"})

    assert Enum.map(go["nodes"], & &1["name"]) == ["Shop.Accounts", "Shop.Store"]
    assert [%{"count" => 2, "file" => "accounts.go", "line" => 9}] = go["edges"]
  end

  test "rejects bad scope, direction, depth, limit, edge-kinds, options and arguments" do
    {dir, db} = seed()
    base = %{"run" => "1"}

    assert call(db, dir, Map.put(base, "scope", "nope")) ==
             {:error,
              ~s{Invalid scope "nope"; expected all, unit:NAME, units:NAME,NAME, group:NAME or namespace:NAME.}}

    assert call(db, dir, Map.put(base, "direction", "sideways")) ==
             {:error, "Option --direction expects out, in or both."}

    assert call(db, dir, Map.put(base, "depth", "6")) ==
             {:error, "Option --depth needs an integer from 0 to 5."}

    assert call(db, dir, Map.put(base, "limit", "5001")) ==
             {:error, "Option --limit needs a positive integer no larger than 5000."}

    assert call(db, dir, Map.put(base, "edge-kinds", "import,,remote_call")) ==
             {:error, "Option --edge-kinds needs a comma-separated list of edge kinds."}

    assert call(db, dir, Map.put(base, "format", "mermaid")) ==
             {:error,
              ~s{Unknown option --format for command "graph". Valid options: db, depth, direction, edge-kinds, image, include-tests, language, level, limit, matrix, mermaid, run, scope.}}

    assert call(db, dir, Map.put(base, "scope", "unit:Nope")) ==
             {:error, ~s{Run 1 has no unit named "Nope".}}

    assert call(db, dir, Map.put(base, "scope", "group:nope")) ==
             {:error, ~s{Run 1 has no group named "nope".}}

    assert call(db, dir, Map.put(base, "edge-kinds", "nope")) ==
             {:error,
              ~s{Unknown edge kind "nope" for run 1. Valid edge kinds: import, remote_call.}}

    assert Gamio.API.run("graph", ["extra"], %{"cwd" => dir, "db" => db}) ==
             {:error, ~s{Command "graph" takes no arguments.}}
  end

  test "reads the newest run by default and --run selects an older run" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "facts.db")
    :ok = Exploration.seed(db)
    :ok = Exploration.seed_minimal(db)

    assert {:ok, %{data: newest}} = call(db, dir)
    assert newest["run_id"] == 2
    assert Enum.map(newest["nodes"], & &1["name"]) == ["Solo.Mod"]
    assert newest["edges"] == []

    assert {:ok, %{data: older}} = call(db, dir, %{"run" => "1"})
    assert older["run_id"] == 1
    assert length(older["nodes"]) == 4

    assert call(db, dir, %{"run" => "9"}) ==
             {:error, "The store at #{db} has no run 9. Run gamio runs to list them."}

    empty = Path.join(dir, "empty.db")
    File.touch!(empty)

    assert call(empty, dir) ==
             {:error, "No runs in the store at #{empty}. Run gamio collect first."}
  end

  test "graph matches the golden file and the --mermaid flag works from the command line" do
    {_dir, db} = seed()
    {json, status} = CLI.run(["graph", "--scope", "all", "--db", db, "--run", "1"])
    assert status == 0
    assert Jason.decode!(json) == Exploration.golden("graph")

    {mermaid_json, 0} = CLI.run(["graph", "--mermaid", "--db", db, "--run", "1"])
    assert Jason.decode!(mermaid_json)["data"]["mermaid"] =~ "flowchart LR"
  end

  test "graph leaves the store unchanged" do
    {dir, db} = seed()
    before = snapshot(db, dir)
    assert {:ok, _result} = call(db, dir, %{"run" => "1", "mermaid" => "true"})
    assert snapshot(db, dir) == before
  end
end
