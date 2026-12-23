defmodule Gamio.Commands.CollectImportersTest do
  use ExUnit.Case, async: true

  import Gamio.Test.CollectHelpers

  alias Gamio.Store.SQLite.Reader
  alias Gamio.Test.{ElixirProject, Sandbox}

  @absent "No coverage data was collected; coverage is stored as absent for this run."

  test "collect without --coverage warns and records the coverage phase skipped" do
    root = generated(:single_project, false)

    assert {:ok, %{data: data, warnings: [@absent]}} = call(root, %{"phases" => "source"})
    [source] = data["sources"]
    phases = Map.new(source["phases"], &{&1["name"], {&1["status"], &1["message"]}})

    assert phases["coverage"] == {"skipped", "not requested"}
    assert {data["counts"]["coverage"], data["counts"]["issue"]} == {0, 0}
    assert {:ok, %{"coverage" => []}} = Reader.analysis_data(db_path(root), 1)
  end

  test "collect --coverage imports coverage and implies source and groups" do
    root = generated(:single_project, false)
    cov_dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(cov_dir) end)
    cov = Path.join(cov_dir, "sample.coverdata")
    :ok = ElixirProject.export_coverage(root, cov)

    assert {:ok, %{data: data, warnings: []}} =
             call(root, %{"phases" => "groups", "coverage" => cov})

    [source] = data["sources"]
    phases = Map.new(source["phases"], &{&1["name"], {&1["status"], &1["message"]}})

    assert phases["coverage"] == {"ok", nil}
    assert phases["source"] == {"ok", "recorded to support the requested phases"}
    assert phases["groups"] == {"ok", nil}
    assert data["counts"]["coverage"] > 0
    assert {:ok, snapshot} = Reader.analysis_data(db_path(root), 1)
    assert length(snapshot["coverage"]) == data["counts"]["coverage"]
  end

  test "a repeated --coverage imports the file of every umbrella child" do
    root = generated(:umbrella_project, false)
    test_file = "defmodule X do\n  use ExUnit.Case\n  test \"x\", do: assert(true)\nend\n"

    for app <- ["sample_a", "sample_b"] do
      dir = Path.join([root, "apps", app, "test"])
      File.mkdir_p!(dir)
      File.write!(Path.join(dir, "test_helper.exs"), "ExUnit.start()\n")
      File.write!(Path.join(dir, "x_test.exs"), test_file)
    end

    File.write!(Path.join(root, ".gitignore"), "/_build/\n/.gamio/\ncover/\n")
    track(root)

    # The command exits 1 below the coverage threshold, after it wrote the files.
    System.cmd("mix", ["test", "--cover", "--export-coverage", "all"],
      cd: root,
      stderr_to_stdout: true
    )

    paths = for app <- ["sample_a", "sample_b"], do: "apps/#{app}/cover/all.coverdata"
    for path <- paths, do: assert(File.exists?(Path.join(root, path)))

    assert {:ok, %{warnings: []}} =
             call(root, %{"phases" => "groups", "coverage" => paths, "cwd" => root})

    assert {:ok, snapshot} = Reader.analysis_data(db_path(root), 1)
    assert snapshot["coverage"] |> Enum.map(& &1["unit"]) |> Enum.uniq() == ["SampleA", "SampleB"]

    assert call(root, %{"coverage" => ["x", ""]}) ==
             {:error, "Option --coverage needs a file path."}
  end

  test "collect --credo-json imports issues without running Credo" do
    root = generated(:single_project, false)
    json = Path.expand("test/fixtures/credo_sample.json")

    assert {:ok, %{data: data, warnings: [@absent]}} =
             call(root, %{"phases" => "groups", "credo-json" => json})

    [source] = data["sources"]
    phases = Map.new(source["phases"], &{&1["name"], {&1["status"], &1["message"]}})

    assert phases["credo"] == {"ok", nil}
    assert data["counts"]["issue"] == 2
    assert {:ok, snapshot} = Reader.analysis_data(db_path(root), 1)
    assert length(snapshot["issues"]) == 2
  end

  test "coverage and credo phases require their path options" do
    root = generated(:single_project, false)

    cases = [
      {%{"phases" => "coverage"},
       ~s(Option --phases includes "coverage" but --coverage is missing.)},
      {%{"phases" => "credo"}, ~s(Option --phases includes "credo" but --credo-json is missing.)},
      {%{"coverage" => ""}, "Option --coverage needs a file path."},
      {%{"credo-json" => ""}, "Option --credo-json needs a file path."}
    ]

    for {opts, message} <- cases do
      assert call(root, opts) == {:error, message}
    end

    refute File.exists?(db_path(root))
  end

  test "importer paths on a mixed-language project fail before running" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)
    File.write!(Path.join(root, "mix.exs"), "defmodule Sample do end\n")
    File.write!(Path.join(root, "go.mod"), "module sample\n")
    track(root)

    message =
      "Options --phases, --include-deps, --coverage and --credo-json apply only to elixir, " <>
        "but the detected languages are elixir, go."

    assert call(root, %{"coverage" => "x.coverdata"}) == {:error, message}
    assert call(root, %{"credo-json" => "x.json"}) == {:error, message}
    refute File.exists?(db_path(root))
  end

  test "a missing importer file fails the collect naming the phase and stores nothing" do
    root = generated(:single_project, false)

    missing = Path.join(root, "none.coverdata")

    assert {:error, coverage_message} =
             call(root, %{"phases" => "groups", "coverage" => missing})

    assert String.starts_with?(
             coverage_message,
             ~s(Cannot collect: phase "coverage" failed: Cannot read coverage file )
           )

    bad_dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(bad_dir) end)
    bad = Path.join(bad_dir, "bad.json")
    File.write!(bad, "{bad")
    assert {:error, credo_message} = call(root, %{"phases" => "groups", "credo-json" => bad})

    assert String.starts_with?(
             credo_message,
             ~s(Cannot collect: phase "credo" failed: Invalid Credo JSON: )
           )

    refute File.exists?(db_path(root))
  end
end
