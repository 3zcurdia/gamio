defmodule Gamio.Extract.BuiltinElixir.CoverageTest do
  use ExUnit.Case, async: true

  import Gamio.Test.ExtractHelpers

  alias Gamio.Test.{ElixirProject, Sandbox}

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
end
