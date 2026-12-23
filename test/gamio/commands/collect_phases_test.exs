defmodule Gamio.Commands.CollectPhasesTest do
  use ExUnit.Case, async: true

  import Gamio.Test.CollectHelpers

  alias Gamio.Test.Sandbox

  test "phases source records the other phases skipped and stores the run" do
    root = generated(:single_project, false)

    assert {:ok, %{data: data}} = call(root, %{"phases" => "source"})
    [source] = data["sources"]

    assert Map.new(source["phases"], &{&1["name"], {&1["status"], &1["message"]}}) == %{
             "groups" => {"ok", "recorded to support the requested phases"},
             "source" => {"ok", nil},
             "xref" => {"skipped", "not requested"},
             "tests" => {"skipped", "not requested"},
             "beam" => {"skipped", "not requested"},
             "coverage" => {"skipped", "not requested"},
             "credo" => {"skipped", "not requested"},
             "ecto" => {"skipped", "not requested"}
           }

    assert data["counts"]["group"] == 1
    assert data["counts"]["unit"] == 6
    assert data["counts"]["symbol"] == 9
  end

  test "dependency facts are excluded by default and recorded with include-deps" do
    root = generated(:path_dep_project, true)

    assert {:ok, %{data: data}} = call(root)
    assert data["counts"]["group"] == 1
    assert data["counts"]["unresolved"] == 1
    assert data["counts"]["unit"] == 6

    other_dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(other_dir) end)
    other = Path.join(other_dir, "deps.db")

    assert {:ok, %{data: with_deps}} = call(root, %{"include-deps" => "true", "db" => other})
    assert with_deps["counts"]["group"] == 2
    assert with_deps["counts"]["group_edge"] == 1
    assert with_deps["counts"]["unresolved"] == 0
    assert with_deps["counts"]["unit"] == 7
    assert with_deps["counts"]["symbol"] == 10
  end

  test "phases xref implies source and groups and stores the umbrella's cross-app edges" do
    root = generated(:umbrella_project, false)

    assert {:ok, %{data: data}} = call(root, %{"phases" => "xref"})

    assert data["counts"] == %{
             "phase" => 8,
             "edge_kind" => 8,
             "group" => 2,
             "group_edge" => 1,
             "unit" => 2,
             "symbol" => 2,
             "edge" => 2,
             "unresolved" => 0,
             "coverage" => 0,
             "issue" => 0
           }

    [source] = data["sources"]

    assert Map.new(source["phases"], &{&1["name"], {&1["status"], &1["message"]}}) == %{
             "groups" => {"ok", "recorded to support the requested phases"},
             "source" => {"ok", "recorded to support the requested phases"},
             "xref" => {"ok", "recompiled the project"},
             "tests" => {"skipped", "not requested"},
             "beam" => {"skipped", "not requested"},
             "coverage" => {"skipped", "not requested"},
             "credo" => {"skipped", "not requested"},
             "ecto" => {"skipped", "not requested"}
           }
  end

  test "collect --phases ecto records associations and implies source and groups" do
    root = generated(:ecto_project, false)

    assert {:ok, %{data: data}} = call(root, %{"phases" => "ecto"})
    assert {data["counts"]["edge_kind"], data["counts"]["edge"]} == {1, 5}
    assert data["counts"]["unresolved"] == 0

    [source] = data["sources"]

    assert Map.new(source["phases"], &{&1["name"], {&1["status"], &1["message"]}}) == %{
             "groups" => {"ok", "recorded to support the requested phases"},
             "source" => {"ok", "recorded to support the requested phases"},
             "xref" => {"skipped", "not requested"},
             "tests" => {"skipped", "not requested"},
             "beam" => {"skipped", "not requested"},
             "coverage" => {"skipped", "not requested"},
             "credo" => {"skipped", "not requested"},
             "ecto" => {"ok", nil}
           }
  end
end
