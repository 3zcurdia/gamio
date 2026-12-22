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

  defp expected_default_phases do
    %{
      "groups" => %{"status" => "ok", "message" => nil, "counts" => %{"group" => 1}},
      "source" => %{"status" => "ok", "message" => nil, "counts" => %{"symbol" => 9, "unit" => 6}},
      "beam" => %{
        "status" => "skipped",
        "message" => "compiled files are missing",
        "counts" => %{}
      }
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
    assert phase_view(records) == expected_default_phases()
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

    assert phase_view(records) == %{
             "groups" => %{"status" => "ok", "message" => nil, "counts" => %{"group" => 1}},
             "source" => %{"status" => "skipped", "message" => "not requested", "counts" => %{}},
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
end
