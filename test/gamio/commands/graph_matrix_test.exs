defmodule Gamio.Commands.GraphMatrixTest do
  use ExUnit.Case, async: true

  alias Gamio.Test.{Exploration, Sandbox}

  setup do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "facts.db")
    :ok = Exploration.seed_apps(db)
    %{dir: dir, opts: %{"cwd" => dir, "db" => db}}
  end

  defp run(command, opts, extra), do: Gamio.API.run(command, [], Map.merge(opts, extra))

  test "graph --matrix adds the matrix of the dependency kinds", %{opts: opts} do
    {:ok, %{data: data}} = run("graph", opts, %{"matrix" => "true", "limit" => "1"})

    assert Enum.sort(data["matrix"]["units"]) ==
             ["Shop.Cart", "Shop.Lonely", "Shop.Post", "Shop.User", "Web", "Web.Router"]

    assert data["matrix"]["cycles"] == [["Shop.Cart", "Shop.User"]]
    assert data["matrix"]["above_diagonal"] == 1
    assert length(data["matrix"]["cells"]) == 4
    assert data["matrix"]["text"] =~ "Shop.Lonely"
    assert {length(data["edges"]), data["total"], data["truncated"]} == {1, 4, true}

    kinds = %{"matrix" => "true", "edge-kinds" => "alias"}
    {:ok, %{data: data}} = run("graph", opts, kinds)
    assert length(data["matrix"]["cells"]) == 1
  end

  test "report draws the applications and the matrix as text by default", %{opts: opts} do
    {:ok, %{text: text}} = run("report", opts, %{"profile" => "overview", "format" => "md"})

    assert text =~ "## Application graph\n\n```mermaid"
    refute text =~ "jason"
    assert text =~ "## Dependency matrix\n\nA row depends on the column."
    assert text =~ "belongs_to author"

    {:ok, %{text: risk}} = run("report", opts, %{"profile" => "risk", "format" => "md"})
    refute risk =~ "Application graph"
    refute risk =~ "Dependency matrix"

    scoped = %{"profile" => "overview", "format" => "md", "scope" => "Web"}
    {:ok, %{text: scoped}} = run("report", opts, scoped)
    refute scoped =~ "Application graph"
  end
end
