defmodule Gamio.Extract.BuiltinElixir.TestsPhaseTest do
  use ExUnit.Case, async: true

  import Gamio.Test.ExtractHelpers

  test "the tests phase records test modules marked with the attribute test" do
    root = project(:single_project, false)

    write_extra(root, "test/accounts_test.exs", """
    defmodule SampleApp.AccountsTest do
      use ExUnit.Case

      test "works", do: assert(user() == %{})

      defp user, do: %{}
    end
    """)

    write_extra(root, "test/support/factory.ex", "defmodule SampleApp.Factory do\nend\n")
    write_extra(root, "test/test_helper.exs", "ExUnit.start()\n")
    records = extract(root, "out.jsonl", phases: ["source", "tests"])
    tests = Enum.filter(records_named(records, "unit"), &(&1["attributes"] == %{"test" => true}))

    assert Enum.map(tests, &{&1["name"], &1["group"], &1["file"], &1["loc"]}) == [
             {"SampleApp.AccountsTest", "sample_app", "test/accounts_test.exs", 5},
             {"SampleApp.Factory", "sample_app", "test/support/factory.ex", 2}
           ]

    assert phase_view(records)["tests"] == %{
             "status" => "ok",
             "message" => nil,
             "counts" => %{"unit" => 2, "symbol" => 1}
           }

    assert length(records_named(records, "unit")) == 8
  end

  test "umbrella children use their own test_paths and a taken name is unresolved" do
    root = project(:umbrella_project, false)
    mix = Path.join(root, "apps/sample_a/mix.exs")

    File.write!(
      mix,
      String.replace(
        File.read!(mix),
        "app: :sample_a,",
        ~s(app: :sample_a, test_paths: ["spec"],)
      )
    )

    write_extra(root, "apps/sample_a/spec/a_test.exs", "defmodule SampleATest do\nend\n")
    write_extra(root, "apps/sample_a/test/ignored_test.exs", "defmodule Ignored do\nend\n")
    write_extra(root, "apps/sample_b/test/b_test.exs", "defmodule SampleA do\nend\n")
    records = extract(root, "out.jsonl", phases: ["source", "tests"])
    units = units_by_name(records)

    assert Map.keys(units) == ["SampleA", "SampleATest", "SampleB"]
    assert units["SampleA"]["file"] == "apps/sample_a/lib/sample_a.ex"

    assert records_named(records, "unresolved") == [
             %{
               "record" => "unresolved",
               "phase" => "tests",
               "ref" => "SampleA",
               "reason" => "a module of the project already has this name",
               "file" => "apps/sample_b/test/b_test.exs",
               "line" => 1
             }
           ]
  end
end
