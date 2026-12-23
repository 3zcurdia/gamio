defmodule Gamio.Commands.ImagesTest do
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

  test "graph --image writes the graph or the matrix and returns the path", context do
    path = Path.join(context.dir, "out/graph.dot")
    {:ok, %{data: data}} = run("graph", context.opts, %{"image" => "out/graph.dot"})
    assert data["image"] == path
    assert File.read!(path) =~ ~s(label="Shop.Cart")

    extra = %{"image" => path, "matrix" => "true", "level" => "group"}
    {:ok, %{data: data}} = run("graph", context.opts, extra)
    assert data["matrix"]["units"] == ["jason", "shop", "web"]
    assert File.read!(path) =~ "<TABLE"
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

  test "report --images writes the pictures and links them", %{dir: dir, opts: opts} do
    extra = %{"profile" => "overview", "images" => "my docs", "image-format" => "dot"}
    {:ok, %{data: %{"markdown" => text}}} = run("report", opts, extra)

    names = [
      "application-graph",
      "dependency-graph",
      "dependency-matrix",
      "ecto-association-graph"
    ]

    files = Enum.map(names, &"overview-#{&1}.dot")

    assert dir |> Path.join("my docs") |> File.ls!() |> Enum.sort() == files
    for file <- files, do: assert(text =~ "](<my docs/#{file}>)")
    refute text =~ "```"
  end

  test "wrong image options are refused before anything is written", %{dir: dir, opts: opts} do
    extension = {:error, "Option --image needs a file name that ends in .svg, .png or .dot."}
    assert run("graph", opts, %{"image" => "graph.pdf"}) == extension
    report = %{"profile" => "risk"}

    assert run("report", opts, Map.merge(report, %{"images" => "x", "image-format" => "pdf"})) ==
             {:error, "Option --image-format expects svg, png or dot."}

    assert run("report", opts, Map.put(report, "image-format", "svg")) ==
             {:error, "Option --image-format needs --images DIR."}

    assert run("report", opts, Map.put(report, "images", "")) ==
             {:error, "Option --images needs the name of a directory."}

    File.write!(Path.join(dir, "taken"), "")

    assert {:error, "Cannot write " <> _reason} =
             run(
               "report",
               opts,
               Map.merge(report, %{"images" => "taken", "image-format" => "dot"})
             )

    assert Enum.sort(File.ls!(dir)) == ["facts.db", "taken"]
  end
end
