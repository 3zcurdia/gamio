defmodule Gamio.Extract.BuiltinElixirTest do
  use ExUnit.Case, async: true

  import Gamio.Test.ExtractHelpers

  alias Gamio.Extract.BuiltinElixir

  defp hash_files(root, relatives) do
    Map.new(relatives, fn relative ->
      {relative, :crypto.hash(:sha256, File.read!(Path.join(root, relative))) |> Base.encode16()}
    end)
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
      "xref" => %{
        "status" => "ok",
        "message" => "recompiled the project",
        "counts" => %{"edge_kind" => 8}
      },
      "beam" => %{"status" => "ok", "message" => nil, "counts" => %{"unit" => 6}}
    }
  end

  test "run/3 writes a header and all three phases through the entry" do
    root = project(:single_project, false)
    before = extract_dirs()
    records = extract(root, "out.jsonl")
    [header] = records_named(records, "header")
    otp = to_string(:erlang.system_info(:otp_release))

    assert header["language"] == "elixir"
    assert header["extractor"] == "gamio-extract-elixir"
    assert header["extractor_version"] == "0.1.0"
    assert header["root"] == root
    assert header["toolchain"] == %{"elixir" => System.version(), "otp" => otp}
    assert core_phase_view(records) == expected_default_phases()
    assert_removed(extract_dirs() -- before)
  end

  test "run/3 leaves the sources in the caller's :dir" do
    root = project(:single_project, false)
    dir = Path.join(root, "extractor-sources")
    records = extract(root, "out.jsonl", phases: ["source"], dir: dir)

    assert length(records_named(records, "unit")) == 6
    assert File.exists?(Path.join(dir, "extractor.exs"))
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

  test "run/3 times out and kills the extractor process instead of waiting for it" do
    root = project(:single_project, false)
    File.write!(Path.join(root, "config/config.exs"), "Process.sleep(5_000)\n")
    out = Path.join(root, "out.jsonl")
    started = System.monotonic_time(:millisecond)

    assert BuiltinElixir.run(root, out, phases: ["source"], timeout: 1) ==
             {:error, "The extractor for \"elixir\" (mix) timed out after 1 seconds."}

    assert System.monotonic_time(:millisecond) - started < 5_000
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
end
