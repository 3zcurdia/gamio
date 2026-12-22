defmodule Gamio.Extract.BuiltinElixirTest do
  use ExUnit.Case

  alias Gamio.Extract.BuiltinElixir
  alias Gamio.Test.{ElixirProject, Sandbox}

  defp decode_records(path) do
    path
    |> File.read!()
    |> String.split("\n", trim: true)
    |> Enum.map(&Jason.decode!/1)
  end

  defp records_named(records, name), do: Enum.filter(records, &(&1["record"] == name))

  defp phase_view(records) do
    records
    |> records_named("phase")
    |> Map.new(fn phase ->
      {phase["name"],
       %{"status" => phase["status"], "message" => phase["message"], "counts" => phase["counts"]}}
    end)
  end

  defp core_phase_view(records) do
    Map.drop(phase_view(records), ["coverage", "credo", "ecto"])
  end

  defp project(generator, compile?) do
    root = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(root) end)
    apply(ElixirProject, generator, [root])
    if compile?, do: ElixirProject.compile_project(root)
    root
  end

  defp extract(root, name, opts \\ []) do
    out = Path.join(root, name)
    assert {:ok, ^out} = BuiltinElixir.run(root, out, opts)
    decode_records(out)
  end

  defp hash_files(root, relatives) do
    Map.new(relatives, fn relative ->
      {relative, :crypto.hash(:sha256, File.read!(Path.join(root, relative))) |> Base.encode16()}
    end)
  end

  defp units_by_name(records) do
    records |> records_named("unit") |> Map.new(&{&1["name"], &1})
  end

  defp normalize(records) do
    Enum.map(records, fn
      %{"record" => "header"} = header ->
        %{
          header
          | "root" => "/fixture/root",
            "toolchain" => %{"elixir" => "0.0.0", "otp" => "0"},
            "created_at" => "2000-01-01T00:00:00Z"
        }

      record ->
        record
    end)
  end

  defp delete_created_at(records) do
    Enum.map(records, &Map.delete(&1, "created_at"))
  end

  defp write_extra(root, relative, content) do
    path = Path.join(root, relative)
    File.mkdir_p!(Path.dirname(path))
    File.write!(path, content)
  end

  defp expected_default_phases do
    %{
      "groups" => %{"status" => "ok", "message" => nil, "counts" => %{"group" => 1}},
      "source" => %{"status" => "ok", "message" => nil, "counts" => %{"symbol" => 9, "unit" => 6}},
      "xref" => %{
        "status" => "ok",
        "message" => "recompiled the project",
        "counts" => %{"edge_kind" => 7}
      },
      "beam" => %{"status" => "ok", "message" => nil, "counts" => %{"unit" => 6}}
    }
  end

  test "run/3 writes a header and all three phases through the entry" do
    root = project(:single_project, false)
    records = extract(root, "out.jsonl")
    [header] = records_named(records, "header")
    otp = to_string(:erlang.system_info(:otp_release))

    assert header["language"] == "elixir"
    assert header["extractor"] == "gamio-extract-elixir"
    assert header["extractor_version"] == "0.1.0"
    assert header["root"] == root
    assert header["toolchain"] == %{"elixir" => System.version(), "otp" => otp}
    assert core_phase_view(records) == expected_default_phases()
    assert Path.wildcard(Path.join(System.tmp_dir!(), "gamio-extract-elixir-*")) == []
  end

  test "the target's mix.exs, sources and mix.lock are unchanged by a run" do
    root = project(:single_project, false)

    files = [
      "mix.exs",
      "mix.lock",
      "config/config.exs",
      "lib/sample_app.ex",
      "lib/sample_app/accounts.ex",
      "lib/sample_app/greeter.ex",
      "lib/sample_app/macros.ex",
      "lib/sample_app/repo.ex",
      "lib/sample_app/worker.ex"
    ]

    before = hash_files(root, files)
    _records = extract(root, "out.jsonl")
    assert hash_files(root, files) == before
  end

  test "groups phase records the single application and no edges" do
    root = project(:single_project, false)
    records = extract(root, "out.jsonl", phases: ["groups"])

    assert records_named(records, "group") == [
             %{
               "record" => "group",
               "name" => "sample_app",
               "kind" => "otp_app",
               "path" => ".",
               "external" => false
             }
           ]

    assert records_named(records, "group_edge") == []

    assert core_phase_view(records) == %{
             "groups" => %{"status" => "ok", "message" => nil, "counts" => %{"group" => 1}},
             "source" => %{"status" => "skipped", "message" => "not requested", "counts" => %{}},
             "xref" => %{"status" => "skipped", "message" => "not requested", "counts" => %{}},
             "beam" => %{"status" => "skipped", "message" => "not requested", "counts" => %{}}
           }
  end

  test "groups phase records umbrella children and their dependency edge" do
    root = project(:umbrella_project, true)
    records = extract(root, "out.jsonl", phases: ["groups"])

    assert records_named(records, "group") == [
             %{
               "record" => "group",
               "name" => "sample_a",
               "kind" => "otp_app",
               "path" => "apps/sample_a",
               "external" => false
             },
             %{
               "record" => "group",
               "name" => "sample_b",
               "kind" => "otp_app",
               "path" => "apps/sample_b",
               "external" => false
             }
           ]

    assert records_named(records, "group_edge") == [
             %{
               "record" => "group_edge",
               "from" => "sample_b",
               "to" => "sample_a",
               "kind" => "dependency"
             }
           ]
  end

  test "an unrecorded dependency is unresolved and recorded groups exclude it" do
    root = project(:path_dep_project, false)
    records = extract(root, "out.jsonl", phases: ["groups"])

    assert Enum.map(records_named(records, "group"), & &1["name"]) == ["sample_app"]

    assert records_named(records, "unresolved") == [
             %{
               "record" => "unresolved",
               "phase" => "groups",
               "ref" => "dep_app",
               "reason" =>
                 ~s{dependency group "dep_app" is not recorded; run collect with --include-deps true to record it},
               "file" => "mix.exs",
               "line" => nil
             }
           ]

    with_deps = extract(root, "out2.jsonl", phases: ["groups"], include_deps: true)

    assert records_named(with_deps, "group") == [
             %{
               "record" => "group",
               "name" => "dep_app",
               "kind" => "otp_app",
               "path" => "dep_app",
               "external" => true
             },
             %{
               "record" => "group",
               "name" => "sample_app",
               "kind" => "otp_app",
               "path" => ".",
               "external" => false
             }
           ]

    assert records_named(with_deps, "group_edge") == [
             %{
               "record" => "group_edge",
               "from" => "sample_app",
               "to" => "dep_app",
               "kind" => "dependency"
             }
           ]

    assert records_named(with_deps, "unresolved") == []
  end

  test "source phase records merged symbols with complexity and doc/spec flags" do
    root = project(:single_project, false)
    records = extract(root, "out.jsonl", phases: ["source"])

    assert phase_view(records)["groups"] == %{
             "status" => "ok",
             "message" => "recorded to support the requested phases",
             "counts" => %{"group" => 1}
           }

    symbol = fn unit, name, arity, kind, file, lines, loc, complexity, documented, specced ->
      {line_start, line_end} = lines

      %{
        "record" => "symbol",
        "unit" => unit,
        "name" => name,
        "arity" => arity,
        "kind" => kind,
        "public" => kind in ["def", "defmacro"],
        "file" => file,
        "line_start" => line_start,
        "line_end" => line_end,
        "loc" => loc,
        "complexity" => complexity,
        "documented" => documented,
        "specced" => specced
      }
    end

    acc = "lib/sample_app/accounts.ex"

    assert records_named(records, "symbol") == [
             symbol.(
               "SampleApp.Accounts",
               "create_user",
               1,
               "def",
               acc,
               {6, 12},
               7,
               2,
               true,
               true
             ),
             symbol.(
               "SampleApp.Accounts",
               "helper",
               1,
               "defp",
               acc,
               {23, 25},
               3,
               1,
               false,
               false
             ),
             symbol.(
               "SampleApp.Accounts",
               "normalize",
               1,
               "defp",
               acc,
               {27, 29},
               3,
               1,
               false,
               false
             ),
             symbol.(
               "SampleApp.Accounts",
               "validate",
               1,
               "def",
               acc,
               {14, 20},
               6,
               1,
               false,
               false
             ),
             symbol.(
               "SampleApp.Greeter",
               "greet",
               1,
               "def",
               "lib/sample_app/greeter.ex",
               {5, 7},
               3,
               1,
               false,
               true
             ),
             symbol.(
               "SampleApp.Greeter",
               "greet",
               2,
               "def",
               "lib/sample_app/greeter.ex",
               {5, 7},
               3,
               1,
               false,
               true
             ),
             symbol.(
               "SampleApp.Macros",
               "twice",
               1,
               "defmacro",
               "lib/sample_app/macros.ex",
               {4, 8},
               5,
               1,
               false,
               false
             ),
             symbol.(
               "SampleApp.Repo",
               "insert",
               1,
               "def",
               "lib/sample_app/repo.ex",
               {7, 9},
               3,
               1,
               true,
               false
             ),
             symbol.(
               "SampleApp.Worker",
               "init",
               1,
               "def",
               "lib/sample_app/worker.ex",
               {7, 9},
               3,
               1,
               false,
               false
             )
           ]

    unit = fn name, file, loc ->
      %{
        "record" => "unit",
        "name" => name,
        "kind" => "module",
        "group" => "sample_app",
        "file" => file,
        "line" => 1,
        "loc" => loc,
        "documented" => true,
        "attributes" => %{}
      }
    end

    assert records_named(records, "unit") == [
             unit.("SampleApp", "lib/sample_app.ex", 3),
             unit.("SampleApp.Accounts", acc, 25),
             unit.("SampleApp.Greeter", "lib/sample_app/greeter.ex", 7),
             unit.("SampleApp.Macros", "lib/sample_app/macros.ex", 8),
             unit.("SampleApp.Repo", "lib/sample_app/repo.ex", 8),
             unit.("SampleApp.Worker", "lib/sample_app/worker.ex", 8)
           ]
  end

  test "an unparsable source file is unresolved and other files still record" do
    root = project(:single_project, false)

    File.write!(
      Path.join(root, "lib/sample_app/broken.ex"),
      "defmodule SampleApp.Broken do\n  def broken( do\n"
    )

    records = extract(root, "out.jsonl", phases: ["source"])

    assert [unresolved] = records_named(records, "unresolved")
    assert unresolved["phase"] == "source"
    assert unresolved["ref"] == "lib/sample_app/broken.ex"
    assert unresolved["file"] == "lib/sample_app/broken.ex"
    assert is_integer(unresolved["line"])
    assert String.starts_with?(unresolved["reason"], "cannot parse: ")
    assert length(records_named(records, "unit")) == 6
  end

  test "beam phase writes behaviours, struct and exports" do
    root = project(:single_project, true)
    records = extract(root, "out.jsonl", phases: ["beam"])
    units = units_by_name(records)

    assert records_named(records, "symbol") == []
    assert map_size(units) == 6
    assert units["SampleApp.Repo"]["attributes"]["struct"] == true
    assert units["SampleApp.Repo"]["attributes"]["behaviours"] == []
    assert "insert/1" in units["SampleApp.Repo"]["attributes"]["exports"]
    assert units["SampleApp.Worker"]["attributes"]["behaviours"] == ["GenServer"]
    assert units["SampleApp.Worker"]["attributes"]["struct"] == false
    assert "init/1" in units["SampleApp.Worker"]["attributes"]["exports"]
    assert units["SampleApp.Accounts"]["attributes"]["struct"] == false
    assert units["SampleApp.Accounts"]["loc"] == 0
    assert units["SampleApp.Accounts"]["line"] == nil

    assert phase_view(records)["beam"] == %{
             "status" => "ok",
             "message" => nil,
             "counts" => %{"unit" => 6}
           }
  end

  test "beam phase creates a unit for a compiled module whose source is gone" do
    root = project(:single_project, true)
    File.rm!(Path.join(root, "lib/sample_app/macros.ex"))
    records = extract(root, "out.jsonl", phases: ["beam"])

    assert Map.drop(units_by_name(records)["SampleApp.Macros"], ["attributes"]) == %{
             "record" => "unit",
             "name" => "SampleApp.Macros",
             "kind" => "module",
             "group" => "sample_app",
             "file" => "lib/sample_app/macros.ex",
             "line" => nil,
             "loc" => 0,
             "documented" => true
           }
  end

  test "an uncompiled project skips the beam phase and still records source" do
    root = project(:single_project, false)
    records = extract(root, "out.jsonl", phases: ["source", "beam"])

    assert phase_view(records)["beam"] == %{
             "status" => "skipped",
             "message" => "compiled files are missing",
             "counts" => %{}
           }

    assert length(records_named(records, "unit")) == 6
    assert length(records_named(records, "symbol")) == 9
  end

  test "extracting twice matches apart from created_at and the golden file" do
    root = project(:single_project, true)
    first = extract(root, "out1.jsonl")
    second = extract(root, "out2.jsonl")

    assert delete_created_at(first) == delete_created_at(second)
    golden = decode_records(Path.expand("test/golden/elixir_single.jsonl"))
    assert normalize(first) == golden
  end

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
               "counts" => %{"edge" => 7, "edge_kind" => 7}
             },
             "beam" => %{"status" => "skipped", "message" => "not requested", "counts" => %{}}
           }

    assert Map.new(records_named(records, "edge_kind"), &{&1["name"], &1["compile_time"]}) == %{
             "alias" => false,
             "behaviour" => true,
             "import" => true,
             "macro" => true,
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

  test "a run records the coverage, credo and ecto phases skipped when not requested" do
    root = project(:single_project, false)
    records = extract(root, "out.jsonl", phases: ["source"])
    skipped = %{"status" => "skipped", "message" => "not requested", "counts" => %{}}

    assert Map.take(phase_view(records), ["coverage", "credo", "ecto"]) == %{
             "coverage" => skipped,
             "credo" => skipped,
             "ecto" => skipped
           }

    assert records_named(records, "coverage") == []
    assert records_named(records, "issue") == []
  end

  test "coverage phase records module and symbol coverage from a cover data file" do
    root = project(:single_project, false)
    cov_dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(cov_dir) end)
    cov = Path.join(cov_dir, "sample.coverdata")
    :ok = ElixirProject.export_coverage(root, cov)

    records = extract(root, "out.jsonl", phases: ["coverage"], coverage: cov)
    second = extract(root, "out2.jsonl", phases: ["coverage"], coverage: cov)
    coverage = records_named(records, "coverage")
    view = phase_view(records)
    support = "recorded to support the requested phases"

    assert coverage != []
    assert records_named(second, "coverage") == coverage

    assert view["coverage"] == %{
             "status" => "ok",
             "message" => nil,
             "counts" => %{"coverage" => length(coverage)}
           }

    assert {view["groups"]["status"], view["groups"]["message"]} == {"ok", support}
    assert {view["source"]["status"], view["source"]["message"]} == {"ok", support}

    for name <- ["beam", "xref", "credo", "ecto"] do
      assert {view[name]["status"], view[name]["message"]} == {"skipped", "not requested"}
    end

    module = Enum.find(coverage, &(&1["unit"] == "SampleApp.Accounts" and &1["symbol"] == nil))
    assert module["relevant_lines"] > 0
    assert module["covered_lines"] in 0..module["relevant_lines"]

    create_user = %{"name" => "create_user", "arity" => 1, "kind" => "def"}
    symbol = Enum.find(coverage, &(&1["symbol"] == create_user))
    assert symbol["relevant_lines"] > 0
    assert symbol["covered_lines"] in 1..symbol["relevant_lines"]
  end

  test "coverage phase fails with a plain message on a missing or invalid file" do
    root = project(:single_project, false)
    missing = Path.join(root, "missing.coverdata")
    records = extract(root, "out.jsonl", phases: ["coverage"], coverage: missing)
    view = phase_view(records)

    assert view["coverage"]["status"] == "failed"
    assert String.starts_with?(view["coverage"]["message"], "Cannot read coverage file ")
    assert records_named(records, "coverage") == []

    invalid = Path.join(root, "invalid.coverdata")
    File.write!(invalid, "not cover data")
    records = extract(root, "out2.jsonl", phases: ["coverage"], coverage: invalid)
    view = phase_view(records)

    assert view["coverage"] == %{
             "status" => "failed",
             "message" => "Cannot read coverage file #{invalid}: it is not Erlang cover data.",
             "counts" => %{}
           }

    assert records_named(records, "coverage") == []
  end

  test "coverage phase without a coverage path fails naming the option" do
    root = project(:single_project, false)
    records = extract(root, "out.jsonl", phases: ["coverage"])

    assert phase_view(records)["coverage"] == %{
             "status" => "failed",
             "message" => "missing --coverage path",
             "counts" => %{}
           }
  end

  test "credo phase stores issues with check, severity, module, file, line and message" do
    root = project(:single_project, false)
    json = Path.expand("test/fixtures/credo_sample.json")
    records = extract(root, "out.jsonl", phases: ["credo"], credo_json: json)
    view = phase_view(records)

    assert records_named(records, "issue") == [
             %{
               "record" => "issue",
               "check" => "Credo.Check.Readability.ModuleDoc",
               "severity" => "readability",
               "module" => "SampleApp.Accounts",
               "file" => "lib/sample_app/accounts.ex",
               "line" => 1,
               "message" => "Modules should have a @moduledoc tag."
             },
             %{
               "record" => "issue",
               "check" => "Credo.Check.Refactor.CyclomaticComplexity",
               "severity" => "refactor",
               "module" => "SampleApp.Accounts",
               "file" => "lib/sample_app/accounts.ex",
               "line" => 6,
               "message" => "Function is too complex (complexity is 12, max is 7)."
             }
           ]

    assert view["credo"] == %{"status" => "ok", "message" => nil, "counts" => %{"issue" => 2}}

    assert {view["groups"]["status"], view["groups"]["message"]} ==
             {"ok", "recorded to support the requested phases"}

    for name <- ["source", "xref", "beam", "coverage", "ecto"] do
      assert {view[name]["status"], view[name]["message"]} == {"skipped", "not requested"}
    end
  end

  test "credo phase fails with plain messages on a missing path or invalid JSON" do
    root = project(:single_project, false)

    credo_view = fn name, opts ->
      phase_view(extract(root, name, [phases: ["credo"]] ++ opts))["credo"]
    end

    assert credo_view.("none.jsonl", [])["message"] == "missing --credo-json path"

    missing = credo_view.("missing.jsonl", credo_json: Path.join(root, "missing.json"))
    assert missing["status"] == "failed"
    assert String.starts_with?(missing["message"], "Cannot read Credo JSON file ")

    cases = [
      {"{bad", "Invalid Credo JSON: "},
      {~s({"nope":[]}), ~s(Invalid Credo JSON: expected an object with an "issues" array.)},
      {~s({"issues":[{"check":1}]}),
       ~s(Invalid Credo JSON: issue 0 field "check" must be a string.)}
    ]

    for {{content, prefix}, index} <- Enum.with_index(cases) do
      path = Path.join(root, "credo_#{index}.json")
      File.write!(path, content)
      view = credo_view.("credo_#{index}.jsonl", credo_json: path)
      assert view["status"] == "failed"
      assert String.starts_with?(view["message"], prefix)
    end
  end

  test "ecto phase records associations as ecto_assoc edges and resolves through chains" do
    root = project(:ecto_project, false)
    records = extract(root, "out.jsonl", phases: ["ecto"])
    view = phase_view(records)
    support = "recorded to support the requested phases"

    assert view["ecto"] == %{
             "status" => "ok",
             "message" => nil,
             "counts" => %{"edge" => 5, "edge_kind" => 1}
           }

    assert {view["groups"]["status"], view["groups"]["message"]} == {"ok", support}
    assert {view["source"]["status"], view["source"]["message"]} == {"ok", support}

    assert records_named(records, "edge_kind") == [
             %{
               "record" => "edge_kind",
               "name" => "ecto_assoc",
               "compile_time" => false,
               "meaning" => "an Ecto association between two schema modules",
               "dependency" => false
             }
           ]

    assert Enum.map(
             records_named(records, "edge"),
             &Map.take(&1, ["from_unit", "to_unit", "file", "line"])
           ) == [
             %{
               "from_unit" => "SampleApp.Blog.Author",
               "to_unit" => "SampleApp.Blog.Comment",
               "file" => "lib/sample_app/blog/author.ex",
               "line" => 10
             },
             %{
               "from_unit" => "SampleApp.Blog.Author",
               "to_unit" => "SampleApp.Blog.Post",
               "file" => "lib/sample_app/blog/author.ex",
               "line" => 9
             },
             %{
               "from_unit" => "SampleApp.Blog.Comment",
               "to_unit" => "SampleApp.Blog.Post",
               "file" => "lib/sample_app/blog/comment.ex",
               "line" => 6
             },
             %{
               "from_unit" => "SampleApp.Blog.Post",
               "to_unit" => "SampleApp.Blog.Author",
               "file" => "lib/sample_app/blog/post.ex",
               "line" => 8
             },
             %{
               "from_unit" => "SampleApp.Blog.Post",
               "to_unit" => "SampleApp.Blog.Comment",
               "file" => "lib/sample_app/blog/post.ex",
               "line" => 9
             }
           ]

    for edge <- records_named(records, "edge") do
      assert {edge["kind"], edge["from_symbol"], edge["to_symbol"]} == {"ecto_assoc", nil, nil}
    end

    assert records_named(records, "unresolved") == []
  end

  test "an unresolvable association is an unresolved reference" do
    root = project(:ecto_project, false)

    write_extra(root, "lib/sample_app/blog/broken.ex", """
    defmodule SampleApp.Blog.Broken do
      @moduledoc "Broken associations."
      use Ecto.Schema

      schema "broken" do
        has_many :things, Missing
        has_many :ghosts, through: [:nope, :x]
      end
    end
    """)

    records = extract(root, "out.jsonl", phases: ["ecto"])
    file = "lib/sample_app/blog/broken.ex"

    assert records_named(records, "unresolved") == [
             %{
               "record" => "unresolved",
               "phase" => "ecto",
               "file" => file,
               "line" => 6,
               "ref" => "Missing",
               "reason" => "association target module not found in the recorded units"
             },
             %{
               "record" => "unresolved",
               "phase" => "ecto",
               "file" => file,
               "line" => 7,
               "ref" => "SampleApp.Blog.Broken.nope",
               "reason" => "through association not found"
             }
           ]

    refute Enum.any?(
             records_named(records, "edge"),
             &(&1["from_unit"] == "SampleApp.Blog.Broken")
           )
  end

  test "a module with a schema block but a wrapper use is a schema" do
    root = project(:ecto_project, false)

    write_extra(root, "lib/sample_app/blog/tag.ex", """
    defmodule SampleApp.Blog.Tag do
      @moduledoc "Tag through a wrapper macro."
      use SampleApp.Schema

      schema "tags" do
        belongs_to :post, SampleApp.Blog.Post
      end
    end
    """)

    records = extract(root, "out.jsonl", phases: ["ecto"])

    assert phase_view(records)["ecto"]["counts"] == %{"edge" => 6, "edge_kind" => 1}

    assert %{
             "record" => "edge",
             "kind" => "ecto_assoc",
             "from_unit" => "SampleApp.Blog.Tag",
             "from_symbol" => nil,
             "to_unit" => "SampleApp.Blog.Post",
             "to_symbol" => nil,
             "file" => "lib/sample_app/blog/tag.ex",
             "line" => 6
           } in records_named(records, "edge")
  end
end
