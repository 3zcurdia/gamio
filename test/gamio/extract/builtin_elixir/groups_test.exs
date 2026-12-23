defmodule Gamio.Extract.BuiltinElixir.GroupsTest do
  use ExUnit.Case, async: true

  import Gamio.Test.ExtractHelpers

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
end
