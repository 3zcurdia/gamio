defmodule Gamio.Commands.QueryTest do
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

  defp call(db, dir, sql, extra \\ %{}) do
    Gamio.API.run("query", [sql], Map.merge(%{"cwd" => dir, "db" => db}, extra))
  end

  defp snapshot(db, dir), do: {File.read!(db), dir |> File.ls!() |> Enum.sort()}

  test "DELETE FROM units is refused as not read-only and the store is unchanged" do
    {dir, db} = seed()
    before = snapshot(db, dir)

    assert call(db, dir, "DELETE FROM units", %{"run" => "1"}) ==
             {:error,
              "The SQL statement is not read-only; only SELECT and WITH queries are allowed."}

    assert snapshot(db, dir) == before
  end

  test "parameters are bound, not interpolated" do
    {dir, db} = seed()

    assert {:ok, %{data: data, warnings: []}} =
             call(db, dir, "select ? as x", %{"run" => "1", "params" => ~s(["a'b"])})

    assert data == %{
             "run_id" => 1,
             "columns" => ["x"],
             "rows" => [%{"x" => "a'b"}],
             "total" => 1,
             "truncated" => false,
             "next" => nil
           }

    injection = "SELECT name FROM units WHERE name = ?"

    assert {:ok, %{data: %{"rows" => [], "total" => 0}}} =
             call(db, dir, injection, %{
               "run" => "1",
               "params" => ~s(["Shop.Accounts' OR '1'='1"])
             })
  end

  test "truncates with total and next and returns the next page with --cursor" do
    {dir, db} = seed()
    sql = "SELECT name FROM units ORDER BY name"

    assert {:ok, %{data: first}} =
             call(db, dir, sql, %{"run" => "1", "limit" => "2"})

    assert first["rows"] == [%{"name" => "Shop.Accounts"}, %{"name" => "Shop.Billing"}]
    assert first["total"] == 4
    assert first["truncated"] == true
    assert first["next"] == 2

    assert {:ok, %{data: second}} =
             call(db, dir, sql, %{"run" => "1", "limit" => "2", "cursor" => "2"})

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
             call(db, dir, "SELECT COUNT(*) AS n FROM units")

    assert newest["run_id"] == 2
    assert newest["rows"] == [%{"n" => 1}]

    assert {:ok, %{data: older}} =
             call(db, dir, "SELECT COUNT(*) AS n FROM units", %{"run" => "1"})

    assert older["run_id"] == 1
    assert older["rows"] == [%{"n" => 4}]

    assert call(db, dir, "SELECT 1", %{"run" => "9"}) ==
             {:error, "The store at #{db} has no run 9. Run gamio runs to list them."}

    empty = Path.join(dir, "empty.db")
    File.touch!(empty)

    assert call(empty, dir, "SELECT 1") ==
             {:error, "No runs in the store at #{empty}. Run gamio collect first."}
  end

  test "errors name invalid SQL, wrong parameter counts, duplicate columns and bad options" do
    {dir, db} = seed()

    assert {:error, "The query failed: " <> _rest} =
             call(db, dir, "SELECT FROM units", %{"run" => "1"})

    assert call(db, dir, "SELECT ? AS a, ? AS b", %{"run" => "1", "params" => "[1]"}) ==
             {:error, "The query expects 2 parameter(s), got 1."}

    assert call(db, dir, "SELECT name AS x, kind AS x FROM units", %{"run" => "1"}) ==
             {:error, ~s{The query returns duplicate column name "x".}}

    assert call(db, dir, "SELECT 1", %{"run" => "1", "params" => "{}"}) ==
             {:error, "Option --params needs a JSON array of strings, numbers, booleans or null."}

    assert call(db, dir, "SELECT 1", %{"run" => "1", "limit" => "1001"}) ==
             {:error, "Option --limit needs a positive integer no larger than 1000."}

    assert call(db, dir, "SELECT 1", %{"run" => "1", "cursor" => "-1"}) ==
             {:error, "Option --cursor needs a non-negative integer."}

    assert call(db, dir, "SELECT 1", %{"run" => "1", "verbose" => "1"}) ==
             {:error,
              ~s{Unknown option --verbose for command "query". Valid options: cursor, db, limit, params, run.}}

    assert Gamio.API.run("query", [], %{"cwd" => dir, "db" => db}) ==
             {:error, ~s{Command "query" takes one argument: the SQL statement.}}
  end

  test "query matches the golden file" do
    {_dir, db} = seed()

    {json, status} =
      CLI.run(["query", "--db", db, "--run", "1", "select ? as x", "--params", ~s(["a'b"])])

    assert status == 0
    assert Jason.decode!(json) == Exploration.golden("query")
  end

  test "query leaves the store unchanged" do
    {dir, db} = seed()
    before = snapshot(db, dir)
    assert {:ok, _result} = call(db, dir, "SELECT name FROM units", %{"run" => "1"})
    assert snapshot(db, dir) == before
  end

  test "a number SQLite or JSON cannot hold is an error document on every command" do
    {_dir, db} = seed()
    big = "9223372036854775808"
    too_big = "the integer #{big} does not fit in 64 bits."

    lines = [
      {["query", "SELECT 1 AS a", "--run", big], "The query failed: " <> too_big},
      {["query", "SELECT 1 AS a", "--cursor", big], "The query failed: " <> too_big},
      {["query", "SELECT ? AS a", "--params", "[#{big}]"], "The query failed: " <> too_big},
      {["find", "--entity", "units", "--where", ~s({"loc": #{big}})],
       "The query failed: " <> too_big},
      {["runs", "--limit", big], "The query failed: " <> too_big},
      {["diff", "--from", big, "--to", "1"], "The query failed: " <> too_big},
      {["query", "SELECT 1 AS a, -1e999 AS b"],
       "The query returns an infinite number, which JSON cannot hold."}
    ]

    for {argv, message} <- lines do
      assert {json, 1} = CLI.run(argv ++ ["--db", db])
      assert Jason.decode!(json) == %{"ok" => false, "error" => message}
    end
  end

  test "the largest 64-bit integers and a text Inf are returned" do
    {dir, db} = seed()
    params = "[9223372036854775807, -9223372036854775808]"

    assert {:ok, %{data: %{"rows" => [row]}}} =
             call(db, dir, "SELECT ? AS a, ? AS b, 'Inf' AS c", %{"params" => params})

    assert row == %{
             "a" => 9_223_372_036_854_775_807,
             "b" => -9_223_372_036_854_775_808,
             "c" => "Inf"
           }
  end
end
