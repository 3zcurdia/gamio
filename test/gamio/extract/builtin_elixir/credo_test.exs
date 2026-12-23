defmodule Gamio.Extract.BuiltinElixir.CredoTest do
  use ExUnit.Case, async: true

  import Gamio.Test.ExtractHelpers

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
end
