defmodule Gamio.Commands.ReadTest do
  use ExUnit.Case, async: true

  alias Gamio.Commands.Read

  defmodule FakeStore do
    def resolve_run(%Gamio.Context{}, requested), do: {:ok, %{"requested" => requested}}
  end

  test "context/2 uses --db or the cwd default" do
    adapters = [store: FakeStore, git: nil]
    ctx = Read.context(%{"cwd" => "/tmp/project"}, adapters)
    assert ctx.db_path == "/tmp/project/.gamio/facts.db"
    assert ctx.store == FakeStore
    assert ctx.git == nil

    ctx_two = Read.context(%{"cwd" => "/tmp/project", "db" => "/x.db"}, adapters)
    assert ctx_two.db_path == "/x.db"
  end

  test "resolve_run/3 passes nil for no --run and the parsed id for --run" do
    adapters = [store: FakeStore, git: nil]
    ctx = Gamio.Context.new("/tmp/facts.db", FakeStore, nil)

    assert Read.resolve_run(%{"cwd" => "/tmp/project"}, adapters, ctx) ==
             {:ok, %{"requested" => nil}}

    assert Read.resolve_run(%{"cwd" => "/tmp/project", "run" => "1"}, adapters, ctx) ==
             {:ok, %{"requested" => 1}}

    for bad <- ["0", "-1", "abc", "1.5"] do
      assert Read.resolve_run(%{"cwd" => "/tmp/project", "run" => bad}, adapters, ctx) ==
               {:error, "Option --run needs a positive integer."}
    end
  end

  test "limit/1 and bounded_positive/4 enforce positive bounds" do
    assert Read.limit(%{}) == {:ok, 100}
    assert Read.limit(%{"limit" => "1"}) == {:ok, 1}
    assert Read.limit(%{"limit" => "1000"}) == {:ok, 1000}

    for bad <- ["0", "1001", "-1", "abc", "1.5"] do
      assert Read.limit(%{"limit" => bad}) ==
               {:error, "Option --limit needs a positive integer no larger than 1000."}
    end

    assert Read.bounded_positive(%{"depth" => "3"}, "depth", 1, 3) == {:ok, 3}

    assert Read.bounded_positive(%{"depth" => "4"}, "depth", 1, 3) ==
             {:error, "Option --depth needs a positive integer no larger than 3."}
  end

  test "cursor/1 defaults to 0 and accepts non-negative integers" do
    assert Read.cursor(%{}) == {:ok, 0}
    assert Read.cursor(%{"cursor" => "0"}) == {:ok, 0}
    assert Read.cursor(%{"cursor" => "5"}) == {:ok, 5}

    for bad <- ["-1", "abc", "1.5"] do
      assert Read.cursor(%{"cursor" => bad}) ==
               {:error, "Option --cursor needs a non-negative integer."}
    end
  end

  test "no_args/2 and one_arg/3 enforce argument counts with exact messages" do
    assert Read.no_args([], "describe") == :ok

    assert Read.no_args(["x"], "describe") ==
             {:error, ~s(Command "describe" takes no arguments.)}

    assert Read.one_arg(["SELECT 1"], "query", "the SQL statement") == {:ok, "SELECT 1"}

    assert Read.one_arg([], "query", "the SQL statement") ==
             {:error, ~s(Command "query" takes one argument: the SQL statement.)}

    assert Read.one_arg(["a", "b"], "module", "the unit name") ==
             {:error, ~s(Command "module" takes one argument: the unit name.)}
  end
end
