defmodule Gamio.Commands.IncludeTestsTest do
  use ExUnit.Case, async: true

  alias Gamio.Test.{Exploration, Sandbox}

  @flag %{"include-tests" => "true"}

  setup do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "facts.db")
    :ok = Exploration.seed_apps(db)
    %{opts: %{"cwd" => dir, "db" => db}}
  end

  test "graph leaves test units out unless asked for or named", %{opts: opts} do
    names = fn extra ->
      {:ok, %{data: data}} = Gamio.API.run("graph", [], Map.merge(opts, extra))
      Enum.map(data["nodes"], & &1["name"])
    end

    refute "Shop.CartTest" in names.(%{})
    refute "Shop.CartTest" in names.(%{"scope" => "group:shop"})
    assert "Shop.CartTest" in names.(@flag)
    assert "Shop.CartTest" in names.(%{"scope" => "unit:Shop.CartTest"})
  end

  test "analyze and report leave test units out unless asked for", %{opts: opts} do
    subjects = fn extra ->
      {:ok, %{data: data}} =
        Gamio.API.run("analyze", ["size.largest_modules"], Map.merge(opts, extra))

      Enum.map(data["findings"], & &1["subject"])
    end

    assert hd(subjects.(@flag)) == "Shop.CartTest"
    refute "Shop.CartTest" in subjects.(%{})

    report = Map.merge(opts, %{"profile" => "overview", "format" => "md"})
    {:ok, %{text: text}} = Gamio.API.run("report", [], report)
    {:ok, %{text: with_tests}} = Gamio.API.run("report", [], Map.merge(report, @flag))
    refute text =~ "CartTest"
    assert with_tests =~ "CartTest"
  end

  test "diff counts test units only when asked for", %{opts: opts} do
    :ok = Exploration.seed_apps(opts["db"])
    opts = Map.merge(opts, %{"from" => "1", "to" => "2"})
    {:ok, %{data: data}} = Gamio.API.run("diff", [], opts)
    {:ok, %{data: with_tests}} = Gamio.API.run("diff", [], Map.merge(opts, @flag))
    assert {data["metrics"]["units"]["from"], with_tests["metrics"]["units"]["from"]} == {6, 7}
  end
end
