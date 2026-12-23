defmodule Gamio.Extract.BuiltinElixir.SourceBeamTest do
  use ExUnit.Case, async: true

  import Gamio.Test.ExtractHelpers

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
end
