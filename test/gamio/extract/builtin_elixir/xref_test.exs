defmodule Gamio.Extract.BuiltinElixir.XrefTest do
  use ExUnit.Case, async: true

  import Gamio.Test.ExtractHelpers

  alias Gamio.Test.ElixirProject

  test "xref phase records the edge kinds and each kind of cross-reference with file and line" do
    root = project(:single_project, false)

    write_extra(root, "lib/sample_app/contract.ex", """
    defmodule SampleApp.Contract do
      @moduledoc "A contract."

      @callback ping() :: :ok
    end
    """)

    write_extra(root, "lib/sample_app/caller.ex", """
    defmodule SampleApp.Caller do
      @moduledoc "A caller."

      alias SampleApp.Repo
      require SampleApp.Macros
      import SampleApp.Macros, only: [twice: 1]

      @behaviour SampleApp.Contract

      @impl true
      def ping, do: :ok

      def build(attrs) do
        _ = %Repo{url: attrs}
        twice(attrs)
        SampleApp.Macros.twice(attrs)
        SampleApp.Accounts.create_user(attrs)
      end
    end
    """)

    records = extract(root, "out.jsonl", phases: ["xref"])
    support = "recorded to support the requested phases"

    assert core_phase_view(records) == %{
             "groups" => %{"status" => "ok", "message" => support, "counts" => %{"group" => 1}},
             "source" => %{
               "status" => "ok",
               "message" => support,
               "counts" => %{"symbol" => 11, "unit" => 8}
             },
             "xref" => %{
               "status" => "ok",
               "message" => "recompiled the project",
               "counts" => %{"edge" => 7, "edge_kind" => 8}
             },
             "beam" => %{"status" => "skipped", "message" => "not requested", "counts" => %{}}
           }

    assert Map.new(records_named(records, "edge_kind"), &{&1["name"], &1["compile_time"]}) == %{
             "alias" => false,
             "behaviour" => true,
             "import" => true,
             "macro" => true,
             "reference" => false,
             "remote_call" => false,
             "require" => true,
             "struct" => true
           }

    edge = fn kind, to_unit, line, to_symbol ->
      %{
        "record" => "edge",
        "kind" => kind,
        "from_unit" => "SampleApp.Caller",
        "from_symbol" => nil,
        "to_unit" => to_unit,
        "to_symbol" => to_symbol,
        "file" => "lib/sample_app/caller.ex",
        "line" => line
      }
    end

    assert records_named(records, "edge") == [
             edge.("alias", "SampleApp.Repo", 4, nil),
             edge.("behaviour", "SampleApp.Contract", 1, nil),
             edge.("import", "SampleApp.Macros", 6, nil),
             edge.("macro", "SampleApp.Macros", 15, %{"name" => "twice", "arity" => 1}),
             edge.("remote_call", "SampleApp.Accounts", 17, %{
               "name" => "create_user",
               "arity" => 1
             }),
             edge.("require", "SampleApp.Macros", 5, nil),
             edge.("struct", "SampleApp.Repo", 14, nil)
           ]

    assert records_named(records, "unresolved") == []
  end

  test "a module used only as a value is a reference and an unused alias is no dependency" do
    root = project(:single_project, false)

    write_extra(root, "lib/sample_app/registry.ex", """
    defmodule SampleApp.Registry do
      alias SampleApp.{Accounts, Repo}, warn: false

      def workers, do: [Repo]
    end
    """)

    records = extract(root, "out.jsonl", phases: ["xref"])

    dependencies =
      Map.new(records_named(records, "edge_kind"), &{&1["name"], &1["dependency"]})

    assert dependencies["alias"] == false
    assert dependencies |> Map.delete("alias") |> Map.values() |> Enum.uniq() == [true]

    assert for(
             edge <- records_named(records, "edge"),
             edge["from_unit"] == "SampleApp.Registry",
             do: {edge["kind"], edge["to_unit"], edge["line"]}
           ) == [
             {"alias", "SampleApp.Accounts", 2},
             {"alias", "SampleApp.Repo", 2},
             {"reference", "SampleApp.Repo", 4}
           ]
  end

  test "include_deps records the references inside a dependency without touching its build" do
    root = project(:path_dep_project, false)
    write_dep_caller(root)
    ElixirProject.compile_project(root)
    beams = Path.wildcard(Path.join(root, "_build/dev/lib/dep_app/ebin/*.beam"))
    before = Map.new(beams, &{&1, File.read!(&1)})

    without = extract(root, "out.jsonl", phases: ["xref"])
    assert Enum.filter(records_named(without, "edge"), &(&1["from_unit"] =~ "DepApp")) == []

    records = extract(root, "out2.jsonl", phases: ["xref"], include_deps: true)

    assert Enum.filter(records_named(records, "edge"), &(&1["from_unit"] =~ "DepApp")) == [
             %{
               "record" => "edge",
               "kind" => "remote_call",
               "from_unit" => "DepApp.Caller",
               "from_symbol" => nil,
               "to_unit" => "DepApp",
               "to_symbol" => %{"name" => "ping", "arity" => 0},
               "file" => "dep_app/lib/dep_app/caller.ex",
               "line" => 2
             }
           ]

    assert records_named(records, "unresolved") == []
    assert length(beams) == 2
    assert Map.new(beams, &{&1, File.read!(&1)}) == before
  end

  test "a dependency that cannot be traced is unresolved and the project's edges remain" do
    root = project(:path_dep_project, false)
    write_dep_caller(root)

    write_extra(root, "dep_app/lib/dep_app/once.ex", """
    defmodule DepApp.Once do
      if :code.which(__MODULE__) != :non_existing, do: raise("compiled twice")
    end
    """)

    write_extra(root, "lib/sample_app/uses_dep.ex", """
    defmodule SampleApp.UsesDep do
      def ping, do: DepApp.ping()
    end
    """)

    ElixirProject.compile_project(root)
    records = extract(root, "out.jsonl", phases: ["xref"], include_deps: true)

    assert phase_view(records)["xref"]["status"] == "ok"

    assert [%{"phase" => "xref", "ref" => "dep_app", "file" => nil, "reason" => reason}] =
             records_named(records, "unresolved")

    assert reason =~ "cannot trace the whole dependency: "
    assert reason =~ "compiled twice"

    assert Enum.any?(
             records_named(records, "edge"),
             &({&1["from_unit"], &1["to_unit"]} == {"SampleApp.UsesDep", "DepApp"})
           )
  end

  test "a source-only run records no cross-reference records" do
    root = project(:single_project, false)
    records = extract(root, "out.jsonl", phases: ["source"])

    assert phase_view(records)["xref"] == %{
             "status" => "skipped",
             "message" => "not requested",
             "counts" => %{}
           }

    assert records_named(records, "edge_kind") == []
    assert records_named(records, "edge") == []
  end

  test "a compile error fails the xref phase and keeps the source facts" do
    root = project(:single_project, false)

    write_extra(root, "lib/sample_app/broken.ex", """
    defmodule SampleApp.Broken do
      def broken, do: undefined_fun()
    end
    """)

    records = extract(root, "out.jsonl", phases: ["xref"])
    view = phase_view(records)

    assert view["xref"]["status"] == "failed"
    assert view["xref"]["counts"] == %{}
    assert String.starts_with?(view["xref"]["message"], "Recompiling the project failed: ")
    assert String.contains?(view["xref"]["message"], "undefined_fun")
    assert view["source"]["status"] == "ok"
    assert records_named(records, "edge_kind") == []
    assert records_named(records, "edge") == []
  end

  defp write_dep_caller(root) do
    write_extra(root, "dep_app/lib/dep_app/caller.ex", """
    defmodule DepApp.Caller do
      def call, do: DepApp.ping()
    end
    """)
  end
end
