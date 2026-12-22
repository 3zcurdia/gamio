defmodule Gamio.Analysis.HistoryTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.History
  alias Gamio.Test.{AnalysisData, HistoryData}

  @id "history.churn_hotspots"

  test "prepare/4 resolves the default window at the newest commit and validates parameters" do
    data = AnalysisData.sample()
    assert {:ok, opts} = History.prepare(data, %{}, @id, true)
    assert opts["since"] == "2025-12-10"
    assert opts["until"] == "2026-12-10"
    assert opts["path"] == nil
    assert opts["history"] == HistoryData.sample()

    assert {:ok, until_only} = History.prepare(data, %{"until" => "2026-10-31"}, @id, true)
    assert until_only["since"] == "2025-10-31"
    assert until_only["until"] == "2026-10-31"

    assert {:ok, with_path} = History.prepare(data, %{"path" => "lib/"}, @id, false)
    assert with_path["path"] == "lib"

    assert History.prepare(data, %{"since" => "2026-13-01"}, @id, true) ==
             {:error,
              ~s{Analysis "history.churn_hotspots" parameter "since" needs a YYYY-MM-DD date.}}

    assert History.prepare(data, %{"until" => 20_261_215}, @id, true) ==
             {:error,
              ~s{Analysis "history.churn_hotspots" parameter "until" needs a YYYY-MM-DD date.}}

    assert History.prepare(data, %{"since" => "2026-12-01", "until" => "2026-11-01"}, @id, true) ==
             {:error,
              ~s{Analysis "history.churn_hotspots" parameter "since" must not be after "until".}}

    for path <- ["/lib", "", "lib/../x", "./lib", 3] do
      assert History.prepare(data, %{"path" => path}, @id, true) ==
               {:error,
                ~s{Analysis "history.churn_hotspots" parameter "path" needs a non-empty relative path.}}
    end

    assert History.prepare(data, %{"nope" => 1}, @id, true) ==
             {:error,
              ~s{Unknown parameter "nope" for analysis "history.churn_hotspots". Valid parameters: since, until, path, limit.}}

    assert History.prepare(data, %{"limit" => 5}, @id, false) ==
             {:error,
              ~s{Unknown parameter "limit" for analysis "history.churn_hotspots". Valid parameters: since, until, path.}}

    # The limit value is checked and applied by `gamio analyze`, never here.
    assert {:ok, ranked} = History.prepare(data, %{"limit" => 0}, @id, true)
    refute Map.has_key?(ranked, "limit")
  end

  test "prepare/4 explains a missing, skipped or failed history" do
    assert History.prepare(%{"history" => nil}, %{}, @id, true) ==
             {:error,
              ~s{Analysis "history.churn_hotspots" needs git history, but the run has none. Run gamio collect in a git repository.}}

    skipped = %{
      "status" => "skipped",
      "message" => "not a git repository",
      "shallow" => false,
      "commits" => [],
      "files" => []
    }

    assert History.prepare(%{"history" => skipped}, %{}, @id, true) ==
             {:error,
              ~s{Analysis "history.churn_hotspots" needs git history, but the run's history phase was skipped (not a git repository). Run gamio collect in a git repository.}}

    failed = %{
      skipped
      | "status" => "failed",
        "message" => "git history failed: timed out after 120 seconds."
    }

    assert History.prepare(%{"history" => failed}, %{}, @id, true) ==
             {:error,
              ~s{Analysis "history.churn_hotspots" needs git history, but the run's history phase was failed (git history failed: timed out after 120 seconds.). Run gamio collect in a git repository.}}
  end

  test "noise?/1 matches the generic and build-output noise rules" do
    for path <- [
          "mix.lock",
          "package-lock.json",
          "yarn.lock",
          "pnpm-lock.yaml",
          "Gemfile.lock",
          "poetry.lock",
          "Cargo.lock",
          "go.sum",
          "composer.lock",
          "app.min.js",
          "style.min.css",
          "x.snap",
          "CHANGELOG.md",
          "node_modules/a.js",
          "vendor/a.c",
          "dist/a.js",
          "build/a.js",
          "_build/app.ex",
          "deps/dep.ex",
          "cover/a.html",
          "doc/a.html",
          "priv/app.beam",
          "erl_crash.dump"
        ] do
      assert History.noise?(path), "#{path} should be noise"
    end

    refute History.noise?("lib/shop/accounts.ex")
    refute History.noise?("docs/guide.md")
    refute History.noise?("lib/builder.ex")
  end

  test "counts, firefighting, read_first, shares and squash hint follow the fixture" do
    history = HistoryData.sample()
    opts = %{"since" => "2025-12-10", "until" => "2026-12-10", "path" => nil}

    assert History.churn_counts(history, opts) ==
             %{"lib/a.ex" => 3, "lib/b.ex" => 4, "lib/c.ex" => 2, "docs/guide.md" => 1}

    assert History.bugfix_counts(history, opts) == %{"lib/a.ex" => 1, "lib/b.ex" => 2}
    assert Enum.map(History.firefighting_commits(history, opts), & &1["hash"]) == ["c08", "c04"]

    assert History.read_first(history, opts) == [
             %{
               "file" => "lib/b.ex",
               "signals" => ["bugfixes", "churn", "firefighting", "risk_overlap"]
             },
             %{
               "file" => "lib/a.ex",
               "signals" => ["bugfixes", "churn", "firefighting", "risk_overlap"]
             },
             %{"file" => "lib/c.ex", "signals" => ["churn", "firefighting"]},
             %{"file" => "docs/guide.md", "signals" => ["churn"]}
           ]

    assert History.read_first(history, opts) == History.read_first(history, opts)

    windowed = %{opts | "since" => "2026-09-01", "until" => "2026-10-31"}
    assert History.churn_counts(history, windowed) == %{"lib/b.ex" => 2}

    commits = Enum.reject(history["commits"], & &1["merge"])

    assert History.shares(commits) == [
             %{"author" => "Alice", "commits" => 3, "share" => 0.375},
             %{"author" => "Bob", "commits" => 3, "share" => 0.375},
             %{"author" => "Carol", "commits" => 2, "share" => 0.25}
           ]

    assert History.squash_hint(history) == 1

    finding = History.read_first_finding(@id, history, opts)
    assert finding["id"] == "history.churn_hotspots:read_first"
    assert finding["severity"] == "low"
    assert finding["title"] == "Files to read first"
    assert finding["subject"] == "Read first"
    assert finding["metrics"]["files"] == History.read_first(history, opts)
    assert finding["metrics"]["evidence_total"] == 4

    assert finding["evidence"] == [
             %{"file" => "docs/guide.md", "line" => nil},
             %{"file" => "lib/a.ex", "line" => nil},
             %{"file" => "lib/b.ex", "line" => nil},
             %{"file" => "lib/c.ex", "line" => nil}
           ]

    assert finding["rationale"] ==
             "Read these 4 files first; each entry lists the history signals that named it."

    empty = History.read_first_finding(@id, history, %{opts | "path" => "nothing"})
    assert empty["metrics"]["files"] == []
    assert empty["rationale"] == "No files carry history signals in the window."
  end

  test "author_slice/1 caps the author list at 20 and counts the authors for half" do
    commits =
      for(
        n <- 1..25,
        do: %{"author" => "Author " <> String.pad_leading(Integer.to_string(n), 2, "0")}
      ) ++
        List.duplicate(%{"author" => "Author 25"}, 4)

    slice = History.author_slice(commits)
    assert slice["commits"] == 29
    assert slice["authors_total"] == 25
    assert slice["authors_for_50pct"] == 11
    assert length(slice["authors"]) == 20
    assert hd(slice["authors"]) == %{"author" => "Author 01", "commits" => 1, "share" => 0.034}

    assert List.last(slice["authors"]) == %{
             "author" => "Author 25",
             "commits" => 5,
             "share" => 0.172
           }

    refute Enum.any?(slice["authors"], &(&1["author"] == "Author 20"))

    assert History.author_slice([]) ==
             %{"commits" => 0, "authors_total" => 0, "authors_for_50pct" => 0, "authors" => []}
  end

  test "months/2 lists every month of the window, including the empty ones" do
    assert History.months("2025-12-10", "2026-02-01") == ["2025-12", "2026-01", "2026-02"]
    assert History.months("2026-12-01", "2026-12-15") == ["2026-12"]
    assert length(History.months("2025-12-10", "2026-12-10")) == 13
  end

  test "metadata helpers describe the shared parameters" do
    assert History.since_meta()["name"] == "since"
    assert History.until_meta()["name"] == "until"
    assert History.path_meta()["name"] == "path"
    assert History.since_meta()["default"] == nil
    assert History.until_meta()["default"] == nil
    assert History.path_meta()["default"] == nil
  end
end
