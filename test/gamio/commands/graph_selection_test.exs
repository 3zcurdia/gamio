defmodule Gamio.Commands.GraphSelectionTest do
  use ExUnit.Case, async: true

  alias Gamio.Test.{Exploration, Sandbox}

  setup do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "facts.db")
    :ok = Exploration.seed_apps(db)
    %{opts: %{"cwd" => dir, "db" => db}}
  end

  defp run(command, args \\ [], opts, extra),
    do: Gamio.API.run(command, args, Map.merge(opts, extra))

  defp names(opts, extra) do
    assert {:ok, %{data: data}} = run("graph", opts, extra)
    Enum.map(data["nodes"], & &1["name"])
  end

  test "a namespace scope returns only the namespace unless a depth is given", %{opts: opts} do
    assert names(opts, %{"scope" => "namespace:Web"}) == ["Web", "Web.Router"]

    assert names(opts, %{"scope" => "namespace:Web", "depth" => "1", "direction" => "out"}) ==
             ["Shop.Cart", "Shop.User", "Web", "Web.Router"]

    assert names(opts, %{"scope" => "namespace:Web", "language" => "elixir"}) ==
             ["Web", "Web.Router"]
  end

  test "a units scope returns the listed units and the edges between them", %{opts: opts} do
    {:ok, %{data: data}} = run("graph", opts, %{"scope" => "units:Web, Shop.Cart,Shop.Lonely"})

    assert Enum.map(data["nodes"], & &1["name"]) == ["Shop.Cart", "Shop.Lonely", "Web"]
    assert [%{"from_unit" => "Web", "to_unit" => "Shop.Cart", "count" => 2}] = data["edges"]
  end

  test "depth 0 keeps a group scope inside the group", %{opts: opts} do
    assert names(opts, %{"scope" => "group:web", "depth" => "0"}) == ["Web", "Web.Router"]
  end

  test "--level group returns the graph between applications", %{opts: opts} do
    {:ok, %{data: data}} = run("graph", opts, %{"level" => "group", "mermaid" => "true"})

    assert Enum.map(data["nodes"], &{&1["name"], &1["units"], &1["loc"]}) ==
             [{"jason", 0, 0}, {"shop", 4, 67}, {"web", 2, 25}]

    assert data["edges"] == [
             %{
               "language" => "elixir",
               "from_group" => "shop",
               "to_group" => "jason",
               "kinds" => ["dependency"],
               "references" => 0
             },
             %{
               "language" => "elixir",
               "from_group" => "web",
               "to_group" => "shop",
               "kinds" => ["dependency"],
               "references" => 2
             }
           ]

    assert {data["total"], data["truncated"]} == {2, false}
    assert data["mermaid"] =~ ~s(n2 -->|dependency, 2 refs| n1)

    {:ok, %{data: cut}} = run("graph", opts, %{"level" => "group", "limit" => "1"})
    assert {length(cut["edges"]), cut["total"], cut["truncated"]} == {1, 2, true}

    {:ok, %{data: go}} = run("graph", opts, %{"level" => "group", "language" => "go"})
    assert {go["nodes"], go["edges"]} == {[], []}
  end

  test "invalid selections are refused", %{opts: opts} do
    cases = [
      {%{"scope" => "namespace:Nope"}, ~s(Run 1 has no unit under the namespace "Nope".)},
      {%{"scope" => "units:Web,Nope"}, ~s(Run 1 has no unit named "Nope".)},
      {%{"scope" => "units:Web,"},
       ~s(Invalid scope "units:Web,"; expected all, unit:NAME, units:NAME,NAME, group:NAME or namespace:NAME.)},
      {%{"depth" => "6"}, "Option --depth needs an integer from 0 to 5."},
      {%{"level" => "app"}, "Option --level expects unit or group."},
      {%{"level" => "group", "scope" => "all"}, "Option --scope does not apply to --level group."}
    ]

    for {extra, message} <- cases, do: assert(run("graph", opts, extra) == {:error, message})
  end

  test "analyze and report accept a group as scope", %{opts: opts} do
    analyze = fn id, scope ->
      {:ok, %{data: data}} =
        run("analyze", [id], opts, %{"params" => ~s({"scope":"#{scope}"})})

      Enum.map(data["findings"], & &1["subject"])
    end

    assert analyze.("size.largest_modules", "group:web") == ["Web.Router", "Web"]
    assert analyze.("boundaries.cross_app", "group:web") == ["web -> shop"]
    assert analyze.("boundaries.cross_app", "group:shop") == []

    report = %{"profile" => "overview", "format" => "md", "scope" => "group:web"}
    {:ok, %{text: text}} = run("report", opts, report)
    assert text =~ "- Scope: group:web"
    assert text =~ "Large module: Web.Router"
    refute text =~ "Large module: Shop.Cart"

    message = ~s(Unknown group "nope" in the scope. The groups of the run: jason, shop, web.)

    assert run("analyze", ["size.largest_modules"], opts, %{
             "params" => ~s({"scope":"group:nope"})
           }) ==
             {:error, message}

    assert run("report", opts, %{report | "scope" => "group:nope"}) == {:error, message}
  end
end
