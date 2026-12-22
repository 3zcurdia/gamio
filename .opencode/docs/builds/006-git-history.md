# Build: 006 — Git history

**Product doc:** `.opencode/docs/features/006-git-history.md`
**Planned:** 2026-12-22 at commit bf08945
**Steps:** 16

---

## 1. Rules for the executor

Copy this section verbatim into every build doc.

1. Do the steps in §4 in order, one at a time. Do not skip, reorder or merge
   steps.
2. Do exactly what a step says. Do not add files, dependencies, refactors or
   improvements that the step does not name.
3. Change only the files that the step lists under **Files**.
4. When a step has tests, write the tests first.
5. After each step, run its **Validate** command and paste the last lines of
   its output.
6. The step passes only when the output matches **Expect**. Any other result
   is a fail.
7. On a fail, read **If it fails**, fix the code you wrote in this step, and
   validate again. After 3 failed attempts, stop and report.
8. To get a pass, never rename or delete a test, weaken an assertion, edit a
   **Validate** command, or change a name or signature that this doc writes
   out.
9. Stop and report, without guessing, when: an instruction is unclear; an
   instruction conflicts with the code you find; a file, function, column or
   route that the step expects does not exist; a step needs a file or a
   dependency it does not list; a test this doc writes out contradicts the
   spec it tests; a validation fails 3 times; a step asks for a human check.
10. A report gives: the step number, the instruction, what you found (file and
    line, or the command output), and the smallest change that would fix it.
    Then wait for the user.
11. Function bodies are the only thing you design. Keep them short, readable
    top to bottom, and in the style of the files in §2.2.

## 2. Context

### 2.1 Goal

Gamio collects a local repository's git history into the same snapshot as its
code facts and answers five history questions through `analyze`: churn
hotspots, bus factor, bug clusters, momentum and firefighting. The owner and
the AI coding agent read those findings as risk to the project, never as a
ranking of people.

### 2.2 Read before step 1

- `lib/gamio/analysis/size_largest_modules.ex` — the nearest existing
  analysis: `@behaviour Gamio.Analysis`, `describe/0` metadata, `Params`
  validation, `Finding.new/7`, deterministic ordering and severity thresholds.
- `lib/gamio/analysis/finding.ex` — `Finding.new/7` argument order, severity
  values, evidence sorting and deduplication, the cap of 20 evidence entries
  and the `"evidence_total"` key it adds to every finding's `"metrics"`
  (feature 004). Every expected finding in this doc includes that key.
- `lib/gamio/analysis/params.ex` — `validate_keys/3`, `limit/3`, message
  style and metadata map shape.
- `lib/gamio/analysis/analysis.ex` and `lib/gamio/analysis/catalog.ex` —
  the four callbacks, the sorted `@analyses` list and `list/1`/`fetch/1`.
- `lib/gamio/git/cli.ex` and `lib/gamio/ports/git.ex` — the `Task.async`
  timeout pattern, `System.cmd` arguments, short reasons and behaviour style.
- `lib/gamio/api.ex` and `test/golden/help.json` — `Gamio.API.commands/0`
  (features 003–005). This feature adds no command and no option; Step 6
  changes only the `collect` summary text, in both files, because collect
  no longer needs a git repository.
- `lib/gamio/commands/collect.ex` and
  `test/gamio/commands/collect_test.exs` — `Options.validate/3`, `with`
  chain, `ensure_clean/1` use, `store/5`, `summary/4`, warnings shape and the
  generated-fixture helpers.
- `lib/gamio/store/sqlite/schema.ex`, `lib/gamio/store/sqlite.ex`,
  `lib/gamio/store/sqlite/writer.ex`, `lib/gamio/store/sqlite/reader.ex`,
  `lib/gamio/ports/fact_store.ex` — schema version 2 and its migration,
  version classification, writer transaction pipeline, reader `query/3`,
  `analysis_data/2` and the read-only connection close-on-every-path style.
- `test/gamio/store/sqlite/schema_test.exs`,
  `test/gamio/store/sqlite/writer_test.exs`,
  `test/gamio/store/sqlite/reader_test.exs` — `fresh_db`, `rows`, `write`,
  `parsed_file`, migration and rejection tests.
- `lib/gamio/query/schema.ex`, `test/gamio/query/schema_test.exs`,
  `test/gamio/commands/describe_test.exs`, `test/golden/describe.json`,
  `test/gamio/commands/analyze_test.exs` — table metadata tuples, table and
  analysis counts, sorted id lists, unknown-topic message and goldens.
- `test/support/analysis_data.ex` and `test/support/analysis_data_test.exs`
  — the shared pure analysis snapshot used by the catalog test.
- `test/support/sandbox.ex` and `test/support/exploration.ex` — temporary
  directory, git repository and facts fixtures.
- `.opencode/docs/architecture.md` — sections 4 to 8, quoted in §2.4, and the
  sections updated in Step 16.
- `.opencode/docs/features/006-git-history.md` — the product doc this build
  implements.

### 2.3 Commands

| Purpose | Command | Pass |
| --- | --- | --- |
| Fetch dependencies | `mix deps.get` | exit 0 |
| Compile | `mix compile --warnings-as-errors` | exit 0, no warnings |
| Format check | `mix format --check-formatted` | exit 0, no violations |
| Lint | `mix credo --strict` | exit 0, no violations |
| Run all tests | `mix test` | exit 0, summary line reports `0 failures` |
| Run one test file | `mix test test/gamio/git/cli_test.exs` | exit 0, all tests in the file pass |
| Coverage | `mix test --cover` | read the `Total` line; it must not go below the baseline recorded in §3 |
| Build escript | `mix escript.build` | exit 0, `./gamio` exists |
| Build docs | `mix docs` | exit 0 |

### 2.4 Conventions

1. **Dependencies point inward (rule 1).** `Gamio.Analysis.History` and the
   five history analyses live under `lib/gamio/analysis/` and reference no
   adapter, database, file or process. Tell:
   `grep -rn "Exqlite\|Mix\.\|System\.cmd\|Code\.eval_string\|File\.\|IO\.puts\|IO\.write" lib/gamio/analysis/history.ex lib/gamio/analysis/history_*.ex` prints no lines.
2. **Facts in the store, opinions in analyses (rule 2).** The store keeps
   every observed commit, touched file and tracked file; the noise rule,
   live-file rule, windows and risk judgements live in the pure history
   helpers. Tell: `grep -n "mix.lock\|_build\|erl_crash" lib/gamio/analysis/history.ex` prints lines; the same grep in `lib/gamio/store/sqlite/writer.ex` prints no lines.
3. **Read-only reads, collect-only writes (rule 5).** `analyze`, `query`,
   `describe` and `runs` open the store read-only and write no byte; only
   `collect` upgrades the store. Tell: the existing "leaves the store
   unchanged" tests pass and
   `grep -rn "open_write\|write_run" lib/gamio/analysis lib/gamio/commands/analyze.ex` prints no lines.
4. **No code evaluation or shell in analysis paths (rule 6).** No analysis
   helper calls `System.cmd`, `Code.eval_string` or `Mix.Shell.cmd`; only
   `Gamio.Git.CLI` runs git. Tell:
   `grep -rn "System.cmd\|Code.eval_string\|Mix.Shell.cmd" lib/gamio/analysis lib/gamio/domain lib/gamio/query lib/gamio/render` prints no lines.
5. **Atoms are literals and downcase (rule 11).** No `String.to_atom/1`,
   `String.to_existing_atom/1` or `List.to_atom/1`; JSON, option and store
   values stay strings. Tell: `grep -rn "to_atom" lib priv test/support` prints no lines.
6. **Failures are values (rule 12).** Public functions return `{:ok, value}`
   or `{:error, plain string}`; branch with `with`, `case` and pattern
   matching. Tell: `mix credo --strict` is clean and
   `grep -rn "try do" lib/gamio/analysis lib/gamio/git lib/gamio/commands/collect.ex` prints no lines.
7. **One JSON document (rule 4).** No new module writes to stdout; the CLI
   encodes the one document. Tell:
   `grep -rn "IO.puts\|IO.write" lib/gamio/commands lib/gamio/analysis lib/gamio/domain` prints no lines.
8. **Jason call list (rule 5 Elixir specifics).** Jason is called only in
   `Gamio.Facts`, `Gamio.Store.SQLite.Writer`, `Gamio.Store.SQLite.Reader`,
   `Gamio.Query.Params`, `Gamio.Query.Builder`, `Gamio.Analysis.Params` and
   `Gamio.Interface.CLI`. Tell:
   `grep -rln "Jason" lib/gamio --include='*.ex' | sort` lists exactly those seven files.
9. **Language-neutral core (rule 15).** The history phase and the five
   history analyses declare `["*"]` and know no language; only the existing
   extractor directories know Elixir. Tell:
   `grep -rn "elixir\|Mix\.Project\|mix\.exs\|\.ex\b" lib/gamio/analysis/history.ex lib/gamio/analysis/history_*.ex lib/gamio/git/cli.ex` prints no lines.
10. **Elixir 1.18 is the minimum.** No function or option newer than
    Elixir 1.18 is used; `Date.from_iso8601/1`, `Enum.frequencies_by/2`,
    `Enum.sort_by/3`, `MapSet`, `Regex` and `String.replace_invalid/1`
    (Elixir 1.16+) are available on Elixir 1.18. Tell:
    `mix compile --warnings-as-errors` and `mix credo --strict` are clean.
11. **Documentation and tests (section 7).** Every new module under
    `lib/gamio/` has `@moduledoc`; every public function has `@doc` and
    `@spec`; every new public module/function has tests mirroring `lib/`
    under `test/gamio/`. Pure module tests use `use ExUnit.Case, async: true`;
    tests that create files or stores omit `async: true` and remove temporary
    directories with `on_exit`. Coverage (the `Total` line of
    `mix test --cover`) does not go below the baseline recorded in §3.
12. **From earlier drifts.** Never write a `~s(...)` sigil around text that
    contains `)`; use `~s{...}` or a double-quoted string. Expected counts in
    a test are derived from the fixture written in the same step. Tests never
    assume `cat` or `git` lives in a particular directory; include
    `:/bin:/usr/bin` in hermetic PATH helpers. Do not compare `run_id`
    columns across runs. Format every file you create or edit with
    `mix format` before validating its step.
13. **UTF-8 and whole messages (S10, S12).** Every author name, subject and
    path read from git passes `String.replace_invalid/1` before it enters a
    result map, so `Jason.encode!` never raises on history data. Git failure
    messages and history phase messages are never cut. Tell: the
    `parse_log/1` test in Step 1 passes.
14. **Bounded output (S9).** Each bus-factor author list holds at most 20
    authors and carries `authors_total`; firefighting examples stop at 15;
    the read-first list stops at 5; `gamio analyze` applies `limit` to the findings of every analysis and reports `total` and `truncated` (feature 004).

### 2.5 Pull requests

Each PR is at most about 300 net new lines of `lib/` code (tests
excluded). The last step of each PR runs the full gate set in its
**Validate**, so every PR is green on its own.

- PR 1 — steps 1–4: the git adapter's history read, the shared history
  fixture, store schema version 3 with its migrations, and the writer's
  history rows.
- PR 2 — steps 5–6: the reader's history snapshot and run-scoped views, and
  the always-on history phase in `collect`.
- PR 3 — step 7: the shared pure history helpers
  (`Gamio.Analysis.History`).
- PR 4 — steps 8–16: the five history analyses, the catalog, the query
  schema metadata and describe golden, the final gates and the architecture
  update.

The full gate set is
`mix compile --warnings-as-errors && mix format --check-formatted && mix test && mix credo --strict`.

### 2.6 Message catalog

History phase and git adapter (H):
- H1 `not a git repository`
- H2 `has no commit yet`
- H3 `git is not installed`
- H4 `the directory does not exist`
- H5 `shallow clone: history is incomplete`
- H6 `The git history in ROOT is incomplete: the repository is a shallow clone.`
- H7 `timed out after 10 seconds.` (the existing precondition checks)
- H8 `git history failed: git ARGS exited with status N.` — ARGS is the whole
  argument list joined with single spaces, never cut.
- H9 `git history failed: timed out after 120 seconds.`
- H10 `The git history in ROOT could not be read: MESSAGE` — MESSAGE is the
  whole history phase message (H7, H8 or H9).

Store (S):
- S1 `The store at PATH uses schema version V; this Gamio needs schema version 3. Run gamio collect to upgrade.`
- S2 `The store at PATH uses schema version V, newer than this Gamio supports (3).`
- S3 `Cannot upgrade the store at PATH: REASON.`

Analysis history parameters and missing data (HP):
- HP1 `Analysis "ID" parameter "since" needs a YYYY-MM-DD date.`
- HP2 `Analysis "ID" parameter "until" needs a YYYY-MM-DD date.`
- HP3 `Analysis "ID" parameter "since" must not be after "until".`
- HP4 `Analysis "ID" parameter "path" needs a non-empty relative path.`
- HP5 `Analysis "ID" needs git history, but the run has none. Run gamio collect in a git repository.`
- HP6 `Analysis "ID" needs git history, but the run's history phase was STATUS (MESSAGE). Run gamio collect in a git repository.`
  — used when the run has a history row whose status is `skipped` or
  `failed`; STATUS and MESSAGE are the stored values, MESSAGE whole.

Existing `Gamio.Analysis.Params` messages stay unchanged, including PA1
`Option --params needs a JSON object.` and PA3
`Analysis "ID" parameter "limit" needs a positive integer no larger than 1000.`

## 3. Preconditions

Check these before step 1. If one fails, stop and report. Do not fix it.

| Check | Command | Expect |
| --- | --- | --- |
| Clean working tree | `git status --short` | empty output |
| Features 002 to 005 finished | `grep -n "^\*\*Status:\*\* done" .opencode/docs/features/002-source-beam-and-app-collectors.md .opencode/docs/features/003-read-only-exploration-commands.md .opencode/docs/features/004-cross-references-and-coupling-analyses.md .opencode/docs/features/005-importers-report-and-diff.md` | four lines, one per file |
| Base is green and coverage baseline | `mix test` | exit 0, `0 failures`; then run `mix test --cover` and record the `Total` percentage as `BASELINE` for §2.4 rule 11 |
| Schema version 2 with 16 tables | `grep -n "@version 2" lib/gamio/store/sqlite/schema.ex && test "$(grep -c 'CREATE TABLE' lib/gamio/store/sqlite/schema.ex)" = "16"` | one version line and exit 0 |
| Finding carries `evidence_total` (feature 004) | `grep -n "evidence_total" lib/gamio/analysis/finding.ex` | at least one line |
| Help list exists (features 003–005) | `grep -c "Run the language extractors on a clean git repository and store one run." lib/gamio/api.ex test/golden/help.json` | `lib/gamio/api.ex:1` and `test/golden/help.json:1` |
| Feature 005's version-1 message helper | `grep -n "defp s6(" lib/gamio/store/sqlite.ex` | one line, `defp s6(path)` with one argument |
| Git and Elixir present | `git --version && mix --version` | both exit 0; Elixir is 1.18 or newer |

## 4. Steps

### Step 1 — Git port and adapter history read

**Covers:** AC1 (collection half), AC3 (shallow detection), AC12 (paths
relative to the root)

**Files:**
- edit `lib/gamio/ports/git.ex`
- edit `lib/gamio/git/cli.ex`
- edit `test/gamio/git/cli_test.exs`

**Do:**
1. Add these private helpers and tests to `Gamio.Git.CLITest` (the module
   has no `async: true`; keep it that way, because one test changes `PATH`).
   Each author's email is derived from the name, so `Alias Alice` commits as
   `alias.alice@example.com`, which is the address the `.mailmap` line maps.
   The commit message goes through a file inside `.git`, so it is never
   staged and may hold any bytes:

```elixir
  defp git!(dir, args, env \\ []) do
    {output, 0} = System.cmd("git", args, cd: dir, env: env, stderr_to_stdout: true)
    String.trim(output)
  end

  defp commit_env(name, date) do
    email = (name |> String.downcase() |> String.replace(" ", ".")) <> "@example.com"

    [
      {"GIT_AUTHOR_NAME", name},
      {"GIT_AUTHOR_EMAIL", email},
      {"GIT_AUTHOR_DATE", date},
      {"GIT_COMMITTER_NAME", name},
      {"GIT_COMMITTER_EMAIL", email},
      {"GIT_COMMITTER_DATE", date}
    ]
  end

  defp commit!(dir, files, subject, author, date) do
    Enum.each(files, fn {path, content} ->
      full = Path.join(dir, path)
      File.mkdir_p!(Path.dirname(full))
      File.write!(full, content)
    end)

    message = Path.join([dir, ".git", "gamio-test-message"])
    File.write!(message, subject)
    git!(dir, ["add", "-A"])
    git!(dir, ["-c", "commit.gpgsign=false", "commit", "-q", "-F", message], commit_env(author, date))
  end

  test "history/1 reads commits, mailmap authors, merge flags, files and shallow state" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    git!(dir, ["init", "-q", "-b", "main"])

    File.write!(
      Path.join(dir, ".mailmap"),
      "Canonical Alice <alice@example.com> Alias Alice <alias.alice@example.com>\n"
    )

    commit!(dir, [{"lib/a.ex", "a\n"}], "first fix", "Alias Alice", "2026-01-02T10:00:00+00:00")
    commit!(dir, [{"lib/b.ex", "b\n"}], "second", "Bob", "2026-02-03T10:00:00+00:00")
    git!(dir, ["checkout", "-q", "-b", "side"])
    commit!(dir, [{"lib/c.ex", "c\n"}], "side work", "Bob", "2026-02-04T10:00:00+00:00")
    git!(dir, ["checkout", "-q", "main"])

    git!(
      dir,
      ["-c", "commit.gpgsign=false", "merge", "-q", "--no-ff", "side", "-m", "Merge side"],
      commit_env("Carol", "2026-02-05T10:00:00+00:00")
    )

    assert {:ok, history} = CLI.history(dir)
    assert history.shallow == false
    assert history.files == [".mailmap", "lib/a.ex", "lib/b.ex", "lib/c.ex"]
    assert length(history.commits) == 4

    first = Enum.find(history.commits, &(&1["subject"] == "first fix"))

    assert first == %{
             "hash" => first["hash"],
             "author" => "Canonical Alice",
             "date" => "2026-01-02",
             "subject" => "first fix",
             "merge" => false,
             "files" => [".mailmap", "lib/a.ex"]
           }

    merge = Enum.find(history.commits, &(&1["subject"] == "Merge side"))
    assert merge["merge"] == true
    assert merge["files"] == []

    assert Enum.map(history.commits, & &1["date"]) ==
             ["2026-01-02", "2026-02-03", "2026-02-04", "2026-02-05"]
  end

  test "history/1 run in a subdirectory keeps only that subtree, relative to it" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    git!(dir, ["init", "-q", "-b", "main"])
    commit!(dir, [{"lib/a.ex", "a\n"}, {"other/x.txt", "x\n"}], "one", "Bob", "2026-01-02T10:00:00+00:00")
    commit!(dir, [{"lib/b.ex", "b\n"}], "two", "Bob", "2026-01-03T10:00:00+00:00")
    commit!(dir, [{"other/y.txt", "y\n"}], "three", "Bob", "2026-01-04T10:00:00+00:00")

    assert {:ok, history} = CLI.history(Path.join(dir, "lib"))
    assert history.files == ["a.ex", "b.ex"]
    assert Enum.map(history.commits, &{&1["subject"], &1["files"]}) == [{"one", ["a.ex"]}, {"two", ["b.ex"]}]
  end

  test "history/1 reports a shallow clone" do
    parent = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(parent) end)
    source = Path.join(parent, "source")
    dest = Path.join(parent, "shallow")
    File.mkdir_p!(source)
    git!(source, ["init", "-q", "-b", "main"])
    commit!(source, [{"lib/a.ex", "a\n"}], "only", "Alice", "2026-01-02T10:00:00+00:00")
    commit!(source, [{"lib/b.ex", "b\n"}], "later", "Alice", "2026-01-03T10:00:00+00:00")
    git!(parent, ["clone", "-q", "--depth", "1", "file://#{source}", dest])

    assert {:ok, history} = CLI.history(dest)
    assert history.shallow == true
    assert length(history.commits) == 1
  end

  test "history/1 reports skipped reasons for unusable roots and git" do
    plain = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(plain) end)
    no_commit = Sandbox.git_repo_without_commit()
    on_exit(fn -> File.rm_rf!(no_commit) end)

    assert CLI.history(plain) == {:error, %{status: "skipped", message: "not a git repository"}}
    assert CLI.history(no_commit) == {:error, %{status: "skipped", message: "has no commit yet"}}

    assert CLI.history(Path.join(plain, "missing")) ==
             {:error, %{status: "skipped", message: "the directory does not exist"}}

    original = System.get_env("PATH")
    on_exit(fn -> System.put_env("PATH", original) end)
    bin = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(bin) end)
    System.put_env("PATH", bin)
    assert CLI.history(bin) == {:error, %{status: "skipped", message: "git is not installed"}}
  end

  test "parse_log/1 splits commits and files, sorts them and replaces invalid UTF-8" do
    output =
      <<0x1E, "h2", 0x1F, "Bob", 0x1F, "2026-02-03", 0x1F, "p1", 0x1F, "bad ", 0xFF,
        " subject", 0, "\n", "lib/b", 0xFF, ".ex", 0, "lib/a.ex", 0, "lib/a.ex", 0, 0x1E, "h3",
        0x1F, "Carol", 0x1F, "2026-02-04", 0x1F, "h2 x9", 0x1F, "Merge", 0, 0x1E, "h1", 0x1F,
        "Alice", 0x1F, "2026-02-03", 0x1F, "", 0x1F, "first", 0, "\n", "README.md", 0>>

    assert CLI.parse_log(output) == [
             %{"hash" => "h1", "author" => "Alice", "date" => "2026-02-03", "subject" => "first", "merge" => false, "files" => ["README.md"]},
             %{"hash" => "h2", "author" => "Bob", "date" => "2026-02-03", "subject" => "bad \uFFFD subject", "merge" => false, "files" => ["lib/a.ex", "lib/b\uFFFD.ex"]},
             %{"hash" => "h3", "author" => "Carol", "date" => "2026-02-04", "subject" => "Merge", "merge" => true, "files" => []}
           ]

    assert CLI.parse_log("") == []
  end

  test "ensure_clean/1 ignores the .gamio directory even without its .gitignore" do
    dir = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(dir) end)
    File.mkdir_p!(Path.join(dir, ".gamio"))
    File.write!(Path.join(dir, ".gamio/facts.db"), "db")

    {expected, 0} = System.cmd("git", ["rev-parse", "HEAD"], cd: dir)

    assert CLI.ensure_clean(dir) == {:ok, String.trim(expected)}
  end

  test "history/1 never counts a path under .gamio" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    git!(dir, ["init", "-q", "-b", "main"])
    commit!(dir, [{"lib/a.ex", "a"}], "add a", "Ana", "2026-01-01T10:00:00Z")
    commit!(dir, [{".gamio/x", "x"}], "store only", "Ana", "2026-01-02T10:00:00Z")

    commit!(
      dir,
      [{".gamio/x", "y"}, {"lib/a.ex", "b"}],
      "store and a",
      "Ana",
      "2026-01-03T10:00:00Z"
    )

    assert {:ok, history} = CLI.history(dir)

    assert Enum.map(history.commits, &{&1["subject"], &1["files"]}) == [
             {"add a", ["lib/a.ex"]},
             {"store and a", ["lib/a.ex"]}
           ]

    assert history.files == ["lib/a.ex"]
  end
```

   Keep the existing test `"ensure_clean/1 reports a dirty tree naming the
   changed paths"` unchanged: a change outside `.gamio/` still makes the
   tree dirty. The `.gamio` test shows the user's decision: during
   `collect`, the `.gamio` directory (the store) is always ignored. A
   commit that touches only `.gamio/` paths is not listed at all, because
   the pathspec leaves it with no file.
2. Run `mix test test/gamio/git/cli_test.exs`; the seven new tests fail:
   six with `UndefinedFunctionError` for `CLI.history/1` or
   `CLI.parse_log/1`, and the `.gamio` `ensure_clean/1` test with an
   `uncommitted changes: .gamio/facts.db.` error. That is the red check.
3. In `lib/gamio/ports/git.ex`, add one `@doc` and callback:

```elixir
  @doc """
  Reads the commits, their touched files, the tracked files and the shallow
  flag of the repository at the root, with paths relative to the root, or
  returns a status and a whole plain message when history cannot be read.
  """
  @callback history(String.t()) ::
              {:ok, %{shallow: boolean(), commits: [map()], files: [String.t()]}}
              | {:error, %{status: String.t(), message: String.t()}}
```

4. In `lib/gamio/git/cli.ex`, add the code below and make one edit to an
   existing function:
   - Add `@root_pathspec ["--", ".", ":(exclude).gamio"]` on the line after
     `@timeout 10`.
   - In the existing `changes/1`, replace
     `run(["status", "--porcelain", "--untracked-files=all"], root)` with
     `run(["status", "--porcelain", "--untracked-files=all" | @root_pathspec], root)`.
     `ensure_clean/1` then ignores every path under `<root>/.gamio/` (a
     deleted `.gamio/.gitignore` or a force-added store no longer makes the
     root dirty) and checks only the root's subtree.
   Keep every other existing function unchanged. The history reads use their own private `run_data/2`
   with a 120-second timeout (H9), never merge stderr into the parsed output
   (git's own stderr goes to Gamio's stderr, never to stdout), and pass
   `-c log.showSignature=false`. `--relative -- .` limits the log to the
   root's subtree and makes its paths relative to the root, the same as
   `git ls-files`; `":(exclude).gamio"` drops every path under
   `<root>/.gamio/` from the log and from the tracked files; `--full-history` keeps every commit that touched the
   subtree:

```elixir
  @history_timeout 120

  @log_args [
    "log",
    "--no-color",
    "--use-mailmap",
    "--no-renames",
    "--full-history",
    "--relative",
    "--date=short",
    "--format=%x1e%H%x1f%aN%x1f%ad%x1f%P%x1f%s",
    "--name-only",
    "-z",
    "--",
    ".",
    ":(exclude).gamio"
  ]

  @doc """
  Reads the commits, their touched files, the tracked files and the shallow
  flag of the repository at the root. Paths are relative to the root. When
  history cannot be read, returns `skipped` for a missing git, directory,
  repository or commit, and `failed` with the whole message otherwise.
  """
  @impl true
  @spec history(String.t()) ::
          {:ok, %{shallow: boolean(), commits: [map()], files: [String.t()]}}
          | {:error, %{status: String.t(), message: String.t()}}
  def history(root) do
    with {:ok, _sha} <- history_state(repo_state(root)),
         {:ok, shallow} <- shallow(root),
         {:ok, log} <- run_data(@log_args, root),
         {:ok, tracked} <- run_data(["ls-files", "-z" | @root_pathspec], root) do
      {:ok, %{shallow: shallow, commits: parse_log(log), files: split_paths(tracked)}}
    end
  end

  @doc """
  Parses the output of the history `git log` command into commit maps sorted
  by date and hash, each with its sorted unique files. Invalid UTF-8 in
  authors, subjects and paths becomes U+FFFD.
  """
  @spec parse_log(String.t()) :: [map()]
  def parse_log(output) do
    output
    |> String.split(<<0>>)
    |> Enum.reduce([], &log_chunk/2)
    |> Enum.map(fn commit -> Map.update!(commit, "files", &(&1 |> Enum.uniq() |> Enum.sort())) end)
    |> Enum.sort_by(&{&1["date"], &1["hash"]})
  end

  defp history_state({:ok, sha}), do: {:ok, sha}
  defp history_state({:error, "git is not installed"}), do: skipped("git is not installed")

  defp history_state({:error, "the directory does not exist"}),
    do: skipped("the directory does not exist")

  defp history_state({:error, "is not a git repository"}), do: skipped("not a git repository")
  defp history_state({:error, "has no commit yet"}), do: skipped("has no commit yet")
  defp history_state({:error, message}), do: {:error, %{status: "failed", message: message}}

  defp skipped(message), do: {:error, %{status: "skipped", message: message}}

  defp shallow(root) do
    case run_data(["rev-parse", "--is-shallow-repository"], root) do
      {:ok, output} -> {:ok, String.trim(output) == "true"}
      {:error, _failure} = error -> error
    end
  end

  defp log_chunk(<<0x1E, header::binary>>, commits), do: [commit(header) | commits]
  defp log_chunk(_chunk, []), do: []

  defp log_chunk(chunk, [current | rest] = commits) do
    case String.trim_leading(chunk, "\n") do
      "" -> commits
      path -> [Map.update!(current, "files", &[clean(path) | &1]) | rest]
    end
  end

  defp commit(header) do
    [hash, author, date, parents, subject] = String.split(header, <<0x1F>>, parts: 5)

    %{
      "hash" => hash,
      "author" => clean(author),
      "date" => date,
      "subject" => clean(subject),
      "merge" => length(String.split(parents, " ", trim: true)) > 1,
      "files" => []
    }
  end

  defp split_paths(output) do
    output
    |> String.split(<<0>>, trim: true)
    |> Enum.map(&clean/1)
    |> Enum.uniq()
    |> Enum.sort()
  end

  defp clean(text), do: String.replace_invalid(text)

  defp run_data(args, root) do
    full = ["-c", "log.showSignature=false" | args]
    task = Task.async(fn -> System.cmd("git", full, cd: root) end)

    case Task.yield(task, @history_timeout * 1000) || Task.shutdown(task, :brutal_kill) do
      {:ok, {output, 0}} -> {:ok, output}
      {:ok, {_output, status}} -> {:error, failed(h8(full, status))}
      nil -> {:error, failed(h9())}
    end
  end

  defp failed(message), do: %{status: "failed", message: message}

  defp h8(args, status),
    do: "git history failed: git #{Enum.join(args, " ")} exited with status #{status}."

  defp h9, do: "git history failed: timed out after #{@history_timeout} seconds."
```

5. Put the new module attributes next to the existing `@timeout 10`, the
   public functions after `head/1`, and the private functions after the
   existing private functions. Update the `@moduledoc` to:
   `Runs the git program: argument lists, explicit working directory, captured output, a 10-second timeout for the state checks and a 120-second timeout for the history reads.`
6. Format every edited file.

**Red check:** before Do.3–Do.4, the seven new tests fail as Do.2 says.
**Validate:** `mix test test/gamio/git/cli_test.exs && mix credo --strict`
**Expect:** exit 0, `0 failures`, and Credo's last line reads
`found no issues.`
**If it fails:** if the mailmap test still returns `"Alias Alice"`, the
format uses `%an` instead of `%aN`, `--use-mailmap` is missing, or the
`commit_env/2` email differs from `alias.alice@example.com`; if a merge
commit lists files, the output was split without respecting the `<<0x1E>>`
header boundary; if the subdirectory test lists `lib/a.ex` or `other/x.txt`,
`--relative -- .` is missing; if the `.gamio` tests list `.gamio/x` or
report `.gamio/facts.db` as a change, `":(exclude).gamio"` is missing from
`@log_args` or `@root_pathspec` is missing from the `status` or `ls-files`
call; if tracked files include empty strings, the
`ls-files -z` split omitted `trim: true`; a `FunctionClauseError` in
`System.cmd` means an `env` value is not a binary string.

### Step 2 — History test fixture and analysis snapshot fixture

**Covers:** setup (shared fixture for AC4–AC11)

**Files:**
- create `test/support/history_data.ex`
- create `test/support/history_data_test.exs`
- edit `test/support/analysis_data.ex`
- edit `test/support/analysis_data_test.exs`

**Do:**
1. Create `test/support/history_data_test.exs`:

```elixir
defmodule Gamio.Test.HistoryDataTest do
  use ExUnit.Case, async: true

  alias Gamio.Test.HistoryData

  test "sample/0 carries commits, files and noise cases" do
    history = HistoryData.sample()

    assert history["status"] == "ok"
    assert history["message"] == nil
    assert history["shallow"] == false
    assert length(history["commits"]) == 9
    assert length(history["files"]) == 8
    assert Enum.any?(history["commits"], &(&1["merge"] and &1["files"] == []))
    assert Enum.any?(history["commits"], &(&1["subject"] == "fix crash in a"))
    assert "lib/gone.ex" not in history["files"]
    assert "mix.lock" in history["files"]
  end
end
```

2. Run `mix test test/support/history_data_test.exs`; it fails with an
   undefined module. That is the red check.
3. Create `test/support/history_data.ex` defining
   `Gamio.Test.HistoryData` with `@moduledoc` and `@spec sample() :: map()`
   returning exactly:

```elixir
%{
  "status" => "ok",
  "message" => nil,
  "shallow" => false,
  "commits" => [
    %{"hash" => "c01", "author" => "Alice", "date" => "2024-01-10", "subject" => "initial import", "merge" => false, "files" => ["README.md", "lib/a.ex"]},
    %{"hash" => "c09", "author" => "Carol", "date" => "2026-05-01", "subject" => "old feature", "merge" => false, "files" => ["lib/c.ex"]},
    %{"hash" => "c02", "author" => "Alice", "date" => "2026-07-01", "subject" => "add feature", "merge" => false, "files" => ["lib/a.ex", "lib/b.ex"]},
    %{"hash" => "c03", "author" => "Bob", "date" => "2026-08-03", "subject" => "fix crash in a", "merge" => false, "files" => ["lib/a.ex", "mix.lock"]},
    %{"hash" => "c04", "author" => "Alice", "date" => "2026-09-05", "subject" => "hotfix urgent rollback", "merge" => false, "files" => ["_build/app.ex", "lib/b.ex"]},
    %{"hash" => "c05", "author" => "Bob", "date" => "2026-10-07", "subject" => "bug regression in b", "merge" => false, "files" => ["lib/b.ex", "lib/gone.ex"]},
    %{"hash" => "c06", "author" => "Carol", "date" => "2026-11-02", "subject" => "update docs (#42)", "merge" => false, "files" => ["doc/generated.html", "docs/guide.md"]},
    %{"hash" => "c07", "author" => "Alice", "date" => "2026-12-01", "subject" => "Merge pull request #7 from side", "merge" => true, "files" => []},
    %{"hash" => "c08", "author" => "Bob", "date" => "2026-12-10", "subject" => "emergency patch", "merge" => false, "files" => ["lib/a.ex", "lib/b.ex", "lib/c.ex"]}
  ],
  "files" => [
    "README.md",
    "_build/app.ex",
    "doc/generated.html",
    "docs/guide.md",
    "lib/a.ex",
    "lib/b.ex",
    "lib/c.ex",
    "mix.lock"
  ]
}
```

4. In `test/support/analysis_data.ex`, add `alias Gamio.Test.HistoryData`
   after the `@moduledoc` and add `"history" => HistoryData.sample()` as a
   key of the map returned by `sample/0`; change nothing else.
5. In `test/support/analysis_data_test.exs`, add `alias Gamio.Test.HistoryData`
   to the alias lines (or after `use ExUnit.Case` when there are none) and
   add to the existing first test:
   `assert data["history"] == HistoryData.sample()`; keep the existing
   `sample_with_imports` test unchanged.
6. Format every edited file.

**Red check:** before Do.3, the new test fails with an undefined module.
**Validate:** `mix test test/support/history_data_test.exs test/support/analysis_data_test.exs && mix credo --strict`
**Expect:** exit 0, `0 failures`, and Credo's last line reads `found no issues.`
**If it fails:** a fixture count mismatch means the commit list or files list
differs from Do.3; if the `sample_with_imports` test fails on a missing key,
`Map.merge` in `sample_with_imports/0` dropped `"history"`; restore it.

### Step 3 — Store schema version 3 and migrations

**Covers:** AC1 (store schema), AC2 (store status row), migration rules

**Files:**
- edit `lib/gamio/store/sqlite/schema.ex`
- edit `lib/gamio/store/sqlite.ex`
- edit `test/gamio/store/sqlite/schema_test.exs`
- edit `test/gamio/store/sqlite/reader_test.exs`
- edit `test/gamio/commands/collect_test.exs` — one assertion of feature 005's upgrade test

**Do:**
1. In `Gamio.Store.SQLite.Schema`, set `@version 3`. Put the four DDL strings
   in module attributes `@history_runs_ddl`, `@history_commits_ddl`,
   `@history_commit_files_ddl`, `@history_files_ddl`, append them to
   `@statements` before the meta insert, and change the meta insert to
   `INSERT INTO meta (key, value) VALUES ('schema_version', '3');`:

```sql
CREATE TABLE history_runs (
  run_id       INTEGER NOT NULL PRIMARY KEY REFERENCES runs(id),
  status       TEXT NOT NULL,
  message      TEXT,
  shallow      INTEGER NOT NULL CHECK (shallow IN (0, 1)),
  commit_count INTEGER NOT NULL,
  file_count   INTEGER NOT NULL
);
```

```sql
CREATE TABLE history_commits (
  run_id      INTEGER NOT NULL REFERENCES history_runs(run_id),
  commit_hash TEXT NOT NULL,
  author_name TEXT NOT NULL,
  authored_on TEXT NOT NULL,
  subject     TEXT NOT NULL,
  is_merge    INTEGER NOT NULL CHECK (is_merge IN (0, 1)),
  PRIMARY KEY (run_id, commit_hash)
);
```

```sql
CREATE TABLE history_commit_files (
  run_id      INTEGER NOT NULL,
  commit_hash TEXT NOT NULL,
  path        TEXT NOT NULL,
  PRIMARY KEY (run_id, commit_hash, path),
  FOREIGN KEY (run_id, commit_hash) REFERENCES history_commits(run_id, commit_hash)
);
```

```sql
CREATE TABLE history_files (
  run_id INTEGER NOT NULL REFERENCES history_runs(run_id),
  path   TEXT NOT NULL,
  PRIMARY KEY (run_id, path)
);
```

2. Keep the existing `@coverage_ddl`, `@issues_ddl` and `@dependency_ddl`
   attributes from feature 005 unchanged and replace
   `migration_statements/1` with:

```elixir
  @doc """
  Returns the statements that upgrade a store from the given schema version
  to the current one, or `:error` for an unknown version.
  """
  @spec migration_statements(pos_integer()) :: [String.t()] | :error
  def migration_statements(1) do
    [@coverage_ddl, @issues_ddl, @dependency_ddl, "UPDATE meta SET value = '2' WHERE key = 'schema_version';"] ++
      migration_statements(2)
  end

  def migration_statements(2) do
    [
      @history_runs_ddl,
      @history_commits_ddl,
      @history_commit_files_ddl,
      @history_files_ddl,
      "UPDATE meta SET value = '3' WHERE key = 'schema_version';"
    ]
  end

  def migration_statements(_version), do: :error
```

3. In `Gamio.Store.SQLite`, update the version classification and the write
   upgrade path:
   - Replace `classify_version/2` with:

```elixir
  defp classify_version(value, db_path) do
    case Integer.parse(value) do
      {3, ""} -> :ok
      {version, ""} when version in [1, 2] -> {:error, s6(db_path, version)}
      {version, ""} when version > 3 -> {:error, s3(db_path, version)}
      _other -> {:error, s2(db_path)}
    end
  end
```

   - Delete feature 005's one-argument `s6(path)` and put this
     two-argument helper in its place, so no unused `s6/1` is left:

```elixir
  defp s6(path, version),
    do:
      "The store at #{path} uses schema version #{version}; this Gamio needs schema version 3. Run gamio collect to upgrade."
```

   - Change the text of the existing `s3(path, version)` to S2 (it now says
     `supports (3)`).
   - In feature 005's `upgrade_or_check/3`, handle the stored versions
     `"1"`, `"2"` and `"3"`: `"3"` returns `:ok`; `"1"` and `"2"` parse to
     the integer and run every statement of
     `Schema.migration_statements(version)` between `BEGIN IMMEDIATE` and
     `COMMIT` with `Exqlite.Sqlite3.execute/2`, exactly as feature 005 runs
     `migration_statements(1)` today; on any error execute `ROLLBACK` and
     return `{:error, s7(db_path, reason)}` with
     `defp s7(path, reason), do: "Cannot upgrade the store at #{path}: #{format(reason)}."`
     (S3; it replaces the inline message feature 005 wrote, and `format/1`
     is the existing helper); every other value keeps feature 005's errors
     (`s2` for non-numeric or missing, `s3` for newer).
4. Update `test/gamio/store/sqlite/schema_test.exs`:
   - `@tables` becomes the 20 names:
     `meta runs run_sources phase_results phase_counts source_toolchains edge_kinds groups group_edges units unit_attributes symbols edges unresolved coverage issues history_runs history_commits history_commit_files history_files`.
   - Rename the create test to `"open_write creates the schema and records schema_version 3"`; assert `meta_value == "3"`.
   - Change the newer-version test to update meta to `'4'` and expect
     `The store at #{db_path} uses schema version 4, newer than this Gamio supports (3).`
   - Replace the version 1 upgrade test with
     `"open_write upgrades a version 1 store to version 3 keeping its rows"`:
     open write, execute `DROP TABLE history_commit_files`,
     `DROP TABLE history_commits`, `DROP TABLE history_files`,
     `DROP TABLE history_runs`, `DROP TABLE coverage`, `DROP TABLE issues`,
     `ALTER TABLE edge_kinds DROP COLUMN dependency` (feature 005's version 1
     store had no such column; the migration adds it back), set meta to
     `'1'`, insert a run row `(1, '/r', 'abc', 't', 't')`, close; open write
     and close; assert meta `'3'`, all 20 tables present,
     `PRAGMA table_info(edge_kinds)` lists a `dependency` column, and
     `SELECT COUNT(*) FROM runs` is 1 with root `'/r'`.
   - Add `"open_write upgrades a version 2 store to version 3 keeping its rows"`:
     open write, drop `history_commit_files`, `history_commits`,
     `history_files` and `history_runs`, set meta to `'2'`, insert a run row,
     close; open write and close; assert meta `'3'`, the four history tables
     exist, and the run row is preserved.
   - Add `"open_readonly rejects version 1 and version 2 stores with the
     upgrade message"`: create two minimal files with only the `meta` table
     and rows `('schema_version','1')` and `('schema_version','2')`; call
     `SQLite.open_readonly/1` and expect S1 with the stored version and 3.
5. Update `test/gamio/store/sqlite/reader_test.exs`:
   - The existing newer-version test updates meta to `'4'` and expects S2 with
     3.
   - The existing version 1 rejection test expects S1 with version 1 and 3;
     add a version 2 rejection case expecting S1 with version 2 and 3.
6. In `test/gamio/commands/collect_test.exs`, in the test
   `"collect upgrades a version 1 store keeping its runs"` (feature 005
   Step 13 Do.7; it already drops the `dependency` column), change the
   expected `meta` schema_version from `"2"` to `"3"` and add an assertion
   that the table `history_runs` exists; change nothing else.
7. Format every edited file.

**Red check:** before Do.1–Do.3, schema tests fail on `@version 2`, missing
history tables and old upgrade messages.
**Validate:** `mix test test/gamio/store/sqlite/schema_test.exs test/gamio/store/sqlite/reader_test.exs test/gamio/commands/collect_test.exs && mix credo --strict`
**Expect:** exit 0, `0 failures`, and Credo's last line reads `found no issues.`
**If it fails:** a `no such table` error after upgrade means the `"1"` branch
ran only `migration_statements(1)` from feature 005 or omitted the `++`
chain; a foreign-key error while inserting the test run row means the
`history_commits` foreign key references the wrong table; `classify_version`
returning `:ok` for version 2 means the accepted tuple still lists 2; an
`unused function s6/1` warning means feature 005's `s6/1` was kept.

### Step 4 — Writer stores history in the run transaction

**Covers:** AC1

**Files:**
- edit `lib/gamio/ports/fact_store.ex`
- edit `lib/gamio/store/sqlite/writer.ex`
- edit `test/gamio/store/sqlite/writer_test.exs`

**Do:**
1. In `test/gamio/store/sqlite/writer_test.exs`, add tests using a private
   `history_attrs/0` helper that returns
   `%{"status" => "ok", "message" => nil, "shallow" => false, "commits" => [%{"hash" => "c1", "author" => "Alice", "date" => "2026-01-02", "subject" => "fix", "merge" => false, "files" => ["lib/a.ex", "lib/b.ex"]}, %{"hash" => "c2", "author" => "Bob", "date" => "2026-01-03", "subject" => "merge", "merge" => true, "files" => []}], "files" => ["lib/a.ex", "lib/b.ex", "mix.lock"]}`
   and a private helper that writes one run with a history map (the file
   has no `attrs/0` helper; do not add one):

```elixir
  defp write_history(db_path, history) do
    Writer.write_run(
      db_path,
      %{
        root: "/r",
        git_sha: "abc",
        started_at: "2026-12-11T10:00:00Z",
        finished_at: "2026-12-11T10:00:01Z",
        history: history
      },
      [parsed_file()]
    )
  end
```

   The tests use `db_path = fresh_db()`, `write_history(db_path, history_attrs())`
   and the existing `rows/3` helper:
   - `"write_run stores history rows in the same transaction"`: assert row
     counts `history_runs 1`, `history_commits 2`, `history_commit_files 2`,
     `history_files 3`; assert `history_runs` row is
     `[1, "ok", nil, 0, 2, 3]`; assert the `history_commits` row for `c1` is
     `[1, "c1", "Alice", "2026-01-02", "fix", 0]` and for `c2` has merge 1;
     assert the `history_commit_files` rows are
     `[1, "c1", "lib/a.ex"]` and `[1, "c1", "lib/b.ex"]`; assert
     `history_files` paths are `["lib/a.ex", "lib/b.ex", "mix.lock"]`.
   - `"write_run without history leaves the history tables empty"`: call the
     existing `write(db_path, [parsed_file()])` helper (no `:history` key)
     and assert all four history table counts are 0.
   - `"a failing history insert rolls back the whole run"`: call
     `write_history/2` with `history_attrs()` whose `"commits"` value is
     replaced by its first commit repeated twice; assert the result is
     `{:error, "Cannot store the run: " <> _rest}` and all tables (`runs`,
     `history_runs`, `history_commits`) have 0 rows.
2. Run `mix test test/gamio/store/sqlite/writer_test.exs`; the new tests fail
   with missing history rows. That is the red check.
3. In `lib/gamio/ports/fact_store.ex`, add the history type and optional
   `:history` key:

```elixir
  @type history :: %{String.t() => term()}

  @type run_attrs :: %{
          required(:root) => String.t(),
          required(:git_sha) => String.t(),
          required(:started_at) => String.t(),
          required(:finished_at) => String.t(),
          optional(:history) => history()
        }
```

4. In `Gamio.Store.SQLite.Writer`:
   - In `in_transaction/3`, add `:ok <- insert_history(conn, run_id, attrs),`
     as the line right after `:ok <- insert_files(conn, run_id, files),` and
     before the `COMMIT` line, so the history rows are written after every
     facts row (including feature 005's `insert_issues/3`) inside the same
     transaction. `insert_files/3` does not change.
   - `insert_history/3` returns `:ok` when `Map.get(attrs, :history)` is
     `nil`; otherwise:
     1. Insert one `history_runs` row with SQL
        `INSERT INTO history_runs (run_id, status, message, shallow, commit_count, file_count) VALUES (?, ?, ?, ?, ?, ?)`
        binding `[run_id, history["status"], history["message"], bool(history["shallow"]), length(history["commits"]), length(history["files"])]`.
     2. Sort commits by `{commit["date"], commit["hash"]}` ascending and
        insert each into `history_commits (run_id, commit_hash, author_name, authored_on, subject, is_merge)`
        with `[run_id, commit["hash"], commit["author"], commit["date"], commit["subject"], bool(commit["merge"])]`.
     3. For each commit, sort and unique `commit["files"]` and insert into
        `history_commit_files (run_id, commit_hash, path)`.
     4. Sort and unique `history["files"]` and insert into
        `history_files (run_id, path)`.
   - Use the existing `insert_rows/3` and `bool/1` helpers; return the first
     error so the transaction rolls back.
5. Format every edited file.

**Red check:** before Do.3–Do.4, the new tests fail with zero history rows.
**Validate:** `mix compile --warnings-as-errors && mix format --check-formatted && mix test && mix credo --strict`
**Expect:** every command exits 0, `mix test` reports `0 failures`, and Credo's last line reads `found no issues.` This is the last step of PR 1.
**If it fails:** a foreign-key error on `history_commits` means
`history_runs` was inserted after commits; a merge flag of `"true"` in SQLite
means `bool/1` was not used; a rolled-back duplicate test that stores rows
means the history insert ran outside the existing transaction.

### Step 5 — Reader snapshot, run-scoped views and file-path join

**Covers:** AC1, AC12

**Files:**
- edit `lib/gamio/store/sqlite/reader.ex`
- edit `test/gamio/store/sqlite/reader_test.exs`

**Do:**
1. Add a private `write_with_history/2` helper to
   `Gamio.Store.SQLite.ReaderTest`:

```elixir
  defp write_with_history(db_path, history) do
    attrs = %{
      root: "/r",
      git_sha: "abc",
      started_at: "2026-12-22T10:00:00Z",
      finished_at: "2026-12-22T10:00:01Z",
      history: history
    }

    Writer.write_run(db_path, attrs, [parsed_file()])
  end
```

   Then add tests to `Gamio.Store.SQLite.ReaderTest` (alias
   `Gamio.Test.HistoryData` and `Gamio.Test.Exploration`):
   - `"analysis_data includes history status, commits with files and tracked files"`:
     write a run with `write_with_history(db_path, HistoryData.sample())`; assert
     `{:ok, data} = Reader.analysis_data(db_path, 1)`;
     `history = data["history"]`; assert `history["status"] == "ok"`,
     `history["message"] == nil`, `history["shallow"] == false`;
     assert `length(history["commits"]) == 9`; find the commit with
     `"hash" == "c08"` and assert it equals
     `%{"hash" => "c08", "author" => "Bob", "date" => "2026-12-10", "subject" => "emergency patch", "merge" => false, "files" => ["lib/a.ex", "lib/b.ex", "lib/c.ex"]}`;
     find `"c07"` and assert `"merge" == true` and `"files" == []`; assert
     `history["files"] == HistoryData.sample()["files"]`; assert
     `Reader.analysis_data(db_path, 1) == {:ok, data}`.
   - `"analysis_data history is nil without a history row and keeps skipped status"`:
     write a run with the existing helper (no history) and assert
     `Reader.analysis_data(db_path, 1) |> elem(1) |> Map.get("history") == nil`;
     get a second fresh database with `{_dir2, db_path2} = fresh_db()`, write
     `write_with_history(db_path2, %{"status" => "skipped", "message" => "not a git repository", "shallow" => false, "commits" => [], "files" => []})`
     and assert the snapshot history has that status, message, empty commits
     and empty files.
   - `"query joins history commit files to unit file paths in the same run"`:
     write one run with
     `Writer.write_run(db_path, %{root: "/r", git_sha: "abc", started_at: "2026-12-22T10:00:00Z", finished_at: "2026-12-22T10:00:01Z", history: %{"status" => "ok", "message" => nil, "shallow" => false, "commits" => [%{"hash" => "c1", "author" => "Alice", "date" => "2026-12-10", "subject" => "fix", "merge" => false, "files" => ["lib/shop/accounts.ex"]}], "files" => ["lib/shop/accounts.ex"]}}, [Exploration.facts()])`;
     call
     `Reader.query(db_path, 1, "SELECT hcf.path AS path, u.name AS unit FROM history_commit_files hcf JOIN units u ON u.file = hcf.path ORDER BY hcf.path, u.name", [], 100, 0)`;
     assert `{:ok, %{rows: [%{"path" => "lib/shop/accounts.ex", "unit" => "Shop.Accounts"}], total: 1, truncated: false}}`;
     also assert `Reader.query(db_path, 1, "SELECT COUNT(*) AS n FROM history_commits", [], 100, 0)` returns `n == 1`.
2. Run `mix test test/gamio/store/sqlite/reader_test.exs`; the new tests fail
   on `"history"` and missing views. That is the red check.
3. In `Gamio.Store.SQLite.Reader`:
   - In `query/6`, add `history_runs`, `history_commits`,
     `history_commit_files` and `history_files` to the run-scoped temp-view
     table list, each with column `run_id`.
   - In `analysis_data/2`, add a history read after the existing snapshot
     queries, using the existing private `query/3` helper and closing the
     connection on every path:
     1. `SELECT status, message, shallow FROM history_runs WHERE run_id = ?`
        with `[run_id]`. No rows → `"history" => nil`.
     2. With one row `[status, message, shallow]`, read
        `SELECT commit_hash, author_name, authored_on, subject, is_merge FROM history_commits WHERE run_id = ? ORDER BY authored_on, commit_hash`
        and map each row to `%{"hash" => commit_hash, "author" => author_name,
        "date" => authored_on, "subject" => subject, "merge" => is_merge == 1, "files" => []}`.
     3. Read `SELECT commit_hash, path FROM history_commit_files WHERE run_id = ? ORDER BY commit_hash, path`
        and attach each path to the commit map with that hash in `"files"`,
        preserving the commit order from step 2 and path order from this
        query.
     4. Read `SELECT path FROM history_files WHERE run_id = ? ORDER BY path`
        and map to `"files"`.
     5. Build `"history" => %{"status" => status, "message" => message,
        "shallow" => shallow == 1, "commits" => commits, "files" => files}`.
        Include `"history" => nil` when no row exists.
   - Any query error uses the existing `"The query failed: #{format(reason)}."`
     message and closes the connection.
4. Format every edited file.

**Red check:** before Do.3, the new tests fail with a `KeyError` on `"history"`
and `no such table` in the temp views.
**Validate:** `mix test test/gamio/store/sqlite/reader_test.exs && mix credo --strict`
**Expect:** exit 0, `0 failures`, and Credo's last line reads `found no issues.`
**If it fails:** if commit files appear under the wrong commit, the file rows
were attached by list position instead of matching `commit_hash`; if the join
returns no rows, `units.file` and `history_commit_files.path` are not both
relative paths in the fixture; check the exploration fixture's
`lib/shop/accounts.ex` path.

### Step 6 — Collect runs the history phase

**Covers:** AC1, AC2, AC3

**Files:**
- edit `lib/gamio/commands/collect.ex`
- edit `test/gamio/commands/collect_test.exs`
- edit `lib/gamio/api.ex` — the `collect` summary in `commands/0`
- edit `test/golden/help.json` — the same summary

**Do:**
1. Update `test/gamio/commands/collect_test.exs`:
   - Replace the tests `"refuses a directory that is not a repository"` and
     `"refuses a repository with no commit"` with:

```elixir
  test "collect in a non-git directory skips history and still stores the run" do
    root = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(root) end)
    File.write!(Path.join(root, "go.mod"), "module sample\n")
    bin = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(bin) end)
    Sandbox.write_executable(bin, "gamio-extract-go", fixture_body("valid_v1.jsonl"))

    with_path(bin, fn ->
      assert {:ok, %{data: data, warnings: []}} = call(root)
      assert data["git_sha"] == ""
      assert data["history"] == %{"status" => "skipped", "message" => "not a git repository", "counts" => %{"commit" => 0, "file" => 0}}
      assert data["sources"] != []
      assert File.exists?(Path.join(root, ".gamio/facts.db"))
    end)
  end

  test "collect in a repository with no commit skips history and stores the run" do
    root = Sandbox.git_repo_without_commit()
    on_exit(fn -> File.rm_rf!(root) end)
    File.write!(Path.join(root, "go.mod"), "module sample\n")
    bin = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(bin) end)
    Sandbox.write_executable(bin, "gamio-extract-go", fixture_body("valid_v1.jsonl"))

    with_path(bin, fn ->
      assert {:ok, %{data: data}} = call(root)
      assert data["git_sha"] == ""
      assert data["history"]["status"] == "skipped"
      assert data["history"]["message"] == "has no commit yet"
      assert data["history"]["counts"] == %{"commit" => 0, "file" => 0}
    end)
  end
```

   - Add these two tests:

```elixir
  test "collect stores history commits and touched files" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)
    File.write!(Path.join(root, "go.mod"), "module sample\n")
    File.mkdir_p!(Path.join(root, "lib"))
    File.write!(Path.join(root, "lib/sample.ex"), "x\n")
    track(root)
    bin = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(bin) end)
    Sandbox.write_executable(bin, "gamio-extract-go", fixture_body("valid_v1.jsonl"))

    with_path(bin, fn ->
      assert {:ok, %{data: data}} = call(root)
      assert data["history"]["status"] == "ok"
      assert data["history"]["message"] == nil
      assert data["history"]["counts"] == %{"commit" => 2, "file" => 2}
      db = Path.join(root, ".gamio/facts.db")
      assert {:ok, snapshot} = Reader.analysis_data(db, 1)
      assert snapshot["history"]["status"] == "ok"
      assert length(snapshot["history"]["commits"]) == 2
      latest = Enum.find(snapshot["history"]["commits"], &(&1["subject"] == "second"))
      assert latest["files"] == ["go.mod", "lib/sample.ex"]
    end)
  end

  test "collect in a shallow clone warns that history is incomplete" do
    parent = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(parent) end)
    source = Path.join(parent, "source")
    dest = Path.join(parent, "shallow")
    File.mkdir_p!(source)
    {_out, 0} = System.cmd("git", ["init", "-q", "-b", "main"], cd: source)
    File.write!(Path.join(source, "go.mod"), "module sample\n")
    {_out, 0} = System.cmd("git", ["add", "-A"], cd: source)
    {_out, 0} = System.cmd("git", ["-c", "user.name=Test", "-c", "user.email=test@example.com", "commit", "-q", "-m", "initial"], cd: source)
    {_out, 0} = System.cmd("git", ["clone", "-q", "--depth", "1", "file://#{source}", dest])
    bin = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(bin) end)
    Sandbox.write_executable(bin, "gamio-extract-go", fixture_body("valid_v1.jsonl"))

    with_path(bin, fn ->
      assert {:ok, %{data: data, warnings: warnings}} = call(dest)
      assert data["history"]["status"] == "ok"
      assert data["history"]["message"] == "shallow clone: history is incomplete"
      assert data["history"]["counts"] == %{"commit" => 1, "file" => 1}
      assert warnings == ["The git history in #{dest} is incomplete: the repository is a shallow clone."]
      db = Path.join(dest, ".gamio/facts.db")
      assert {:ok, snapshot} = Reader.analysis_data(db, 1)
      assert snapshot["history"]["shallow"] == true
    end)
  end
```

   - Keep every other existing collect test unchanged; the new history data
     key does not change the field assertions those tests make.
   - Add `alias Gamio.Commands.Collect` as the first alias line of the
     module, above the alias lines that features 002 and 005 left
     (`alias Gamio.Test.{ElixirProject, Sandbox}` and
     `alias Gamio.Store.SQLite.Reader`). Keep those lines; `Reader` is
     already aliased, so the tests below use it directly.

   - Add this test module right after the alias lines, and the test after
     it at the end of the module (before its final `end`). The fake adapter keeps the real
     git checks and makes only the history read fail:

```elixir
  defmodule FailingHistoryGit do
    @moduledoc false
    @behaviour Gamio.Ports.Git

    alias Gamio.Git.CLI

    @impl true
    def ensure_clean(root), do: CLI.ensure_clean(root)

    @impl true
    def head(root), do: CLI.head(root)

    @impl true
    def history(_root),
      do: {:error, %{status: "failed", message: "git history failed: timed out after 120 seconds."}}
  end
```

```elixir
  test "collect records a failed history phase and warns with its whole message" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)
    File.write!(Path.join(root, "go.mod"), "module sample\n")
    track(root)
    bin = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(bin) end)
    Sandbox.write_executable(bin, "gamio-extract-go", fixture_body("valid_v1.jsonl"))
    adapters = [store: Gamio.Store.SQLite, git: FailingHistoryGit]

    with_path(bin, fn ->
      assert {:ok, %{data: data, warnings: warnings}} =
               Collect.run([], %{"cwd" => root, "root" => root}, adapters)

      assert data["history"] == %{
               "status" => "failed",
               "message" => "git history failed: timed out after 120 seconds.",
               "counts" => %{"commit" => 0, "file" => 0}
             }

      assert warnings == [
               "The git history in #{root} could not be read: git history failed: timed out after 120 seconds."
             ]
    end)
  end
```

2. Run `mix test test/gamio/commands/collect_test.exs`; the new tests fail on
   missing `"history"` and the two old refusal tests fail because collect now
   stores the run. That is the red check.
3. `lib/gamio/commands/collect.ex` is the file that feature 005 Step 12
   wrote out in full. Make these exact edits to that text and change
   nothing else:
   - In the `@moduledoc`, replace the first paragraph
     `The \`collect\` command: checks a clean repository, runs one extractor per language and stores one run of all the facts files.`
     (it wraps over two lines) with
     `The \`collect\` command: checks the repository, runs one extractor per language, reads the git history and stores one run of all the facts files and the history.`
     Keep the second paragraph (`Elixir runs built in …`).
   - In the `run/3` `@doc`, replace the paragraph that starts
     `The repository must be clean before anything runs;` and ends
     `every path.` with:
     `A dirty repository is refused before anything runs. A root that is not a git repository, has no commit or has no git program still runs the extractors and stores a run with an empty git sha and a skipped history. A missing extractor, a non-zero exit, a timeout or a failed phase fails the whole collect and stores nothing; a failed history read does not fail the collect and adds a warning. The temporary directory of the extractors is removed on every path.`
   - In `collect/4`, replace the line
     `with {:ok, sha} <- adapters[:git].ensure_clean(root),` with
     `with {:ok, sha, skipped} <- git_state(root, adapters[:git]),` and
     replace `continue(paths, dir, root, sha, opts, adapters)` with
     `continue(paths, dir, root, {sha, skipped}, opts, adapters)`.
   - In `continue/6`, rename the parameter `sha` to `git` in the head
     (`defp continue(paths, dir, root, git, opts, adapters) do`) and in the
     call `store(files, root, git, opts, adapters)`.
   - Replace the whole `store/5` function and the whole `summary/4`
     function with the code below. `coverage_warning/2` stays as it is,
     between them; the warnings keep feature 005's order (facts files,
     then the coverage warning) and add the history warnings last.
     Put `git_state/2`, `history_result/3`, `history_map/5`, `h5/0`,
     `h6/1` and `h10/2` right after `summary/5`:

```elixir
  defp store(files, root, {sha, skipped}, opts, adapters) do
    db_path = Map.get(opts, "db") || Path.join(root, ".gamio/facts.db")
    ctx = Gamio.Context.new(db_path, adapters[:store], adapters[:git])
    {history, history_warnings} = history_result(root, skipped, adapters[:git])

    attrs = %{
      root: root,
      git_sha: sha,
      started_at: now(),
      finished_at: now(),
      history: history
    }

    with {:ok, %{run_id: run_id}} <- adapters[:store].write_run(ctx, attrs, files) do
      warnings =
        Enum.flat_map(files, & &1.warnings) ++ coverage_warning(files, opts) ++ history_warnings

      {:ok, %{data: summary(run_id, root, sha, files, history), warnings: warnings}}
    end
  end
```

```elixir
  defp summary(run_id, root, sha, files, history) do
    %{
      "run_id" => run_id,
      "root" => root,
      "git_sha" => sha,
      "sources" => Enum.map(files, &source/1),
      "counts" => sum_counts(files),
      "history" => %{
        "status" => history["status"],
        "message" => history["message"],
        "counts" => %{
          "commit" => length(history["commits"]),
          "file" => length(history["files"])
        }
      }
    }
  end

  defp git_state(root, git) do
    not_repo = "The root #{root} is not a git repository."
    no_commit = "The root #{root} has no commit yet."

    case git.ensure_clean(root) do
      {:ok, sha} -> {:ok, sha, nil}
      {:error, "git is not installed."} -> {:ok, "", "git is not installed"}
      {:error, ^not_repo} -> {:ok, "", "not a git repository"}
      {:error, ^no_commit} -> {:ok, "", "has no commit yet"}
      {:error, message} -> {:error, message}
    end
  end

  defp history_result(_root, skipped, _git) when is_binary(skipped) do
    {history_map("skipped", skipped, false, [], []), []}
  end

  defp history_result(root, nil, git) do
    case git.history(root) do
      {:ok, %{shallow: true, commits: commits, files: files}} ->
        {history_map("ok", h5(), true, commits, files), [h6(root)]}

      {:ok, %{shallow: false, commits: commits, files: files}} ->
        {history_map("ok", nil, false, commits, files), []}

      {:error, %{status: "failed", message: message}} ->
        {history_map("failed", message, false, [], []), [h10(root, message)]}

      {:error, %{status: status, message: message}} ->
        {history_map(status, message, false, [], []), []}
    end
  end

  defp history_map(status, message, shallow, commits, files) do
    %{
      "status" => status,
      "message" => message,
      "shallow" => shallow,
      "commits" => commits,
      "files" => files
    }
  end

  defp h5, do: "shallow clone: history is incomplete"

  defp h6(root),
    do: "The git history in #{root} is incomplete: the repository is a shallow clone."

  defp h10(root, message), do: "The git history in #{root} could not be read: #{message}"
```

   In `lib/gamio/api.ex` (`commands/0`) and in `test/golden/help.json`,
   replace the `collect` summary
   `Run the language extractors on a clean git repository and store one run.`
   with
   `Run the language extractors, read the git history and store one run; a dirty git repository is refused (the .gamio directory is ignored).`
   Change no other entry, usage or option.

   The history read happens in `store/5`, after the extractors ran and
   their facts files were read, so the extractor phases are never affected
   by it. On a project with an Elixir source and no `--coverage`, the
   warnings are the facts warnings, then W1, then the history warnings; the
   tests in Do.1 collect Go fixtures only, so they never see W1.
4. Format every edited file.

**Red check:** before Do.3, the new tests fail on missing `"history"` and the
old refusal tests fail on the new stored run.
**Validate:** `mix compile --warnings-as-errors && mix format --check-formatted && mix test && mix credo --strict`
**Expect:** every command exits 0, `mix test` reports `0 failures`, and Credo's last line reads `found no issues.` This is the last step of PR 2.
**If it fails:** if a dirty tree test now succeeds, `git_state/2` matched too
broadly; only the three exact skipped sentences are allowed. If `file_count`
is 0 on the history test, the files were not staged before `track/1` ran. If
the shallow test returns `status: "failed"`, `git clone --depth 1` ignored
the depth without the `file://` prefix; keep the `file://` URL.

### Step 7 — Shared pure history helpers

**Covers:** AC4, AC5, AC6, AC7, AC8, AC9, AC10, AC11 (shared rules)

**Files:**
- create `lib/gamio/analysis/history.ex`
- create `test/gamio/analysis/history_test.exs`

**Do:**
1. Create `test/gamio/analysis/history_test.exs`. Every expected value
   comes from `Gamio.Test.HistoryData.sample/0` (Step 2): its newest commit
   is `c08` on 2026-12-10, so the default window is 2025-12-10 to
   2026-12-10 (`Date.add/2` with -365 days):

```elixir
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
             {:error, ~s{Unknown parameter "nope" for analysis "history.churn_hotspots".}}

    assert History.prepare(data, %{"limit" => 5}, @id, false) ==
             {:error, ~s{Unknown parameter "limit" for analysis "history.churn_hotspots".}}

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
```

2. Run `mix test test/gamio/analysis/history_test.exs`; it fails with an
   undefined module. That is the red check.
3. Create `lib/gamio/analysis/history.ex` with exactly this content. It
   carries the decisions of the window (365 days ending at the newest commit
   or at `until`), the noise rule, the still-exists rule (a file counts only
   when it is in `history["files"]`), the signal order of the read-first
   list, the author cap of 20 (the authors with the most commits, ties by
   name, listed by name), `authors_for_50pct`, the month list and the HP
   messages. It never parses `limit`: feature 004's `gamio analyze`
   validates and applies it, so `prepare/4` only allows the key for a
   ranked analysis:

```elixir
defmodule Gamio.Analysis.History do
  @moduledoc """
  Shared pure rules of the five history analyses: parameters and the time
  window anchored at the newest commit, path matching, the noise rule, the
  still-exists rule, churn and bug-fix counts, firefighting commits, author
  slices, the squash-merge hint and the shared read-first finding.
  """

  alias Gamio.Analysis.{Finding, Params}

  @noise_names [
    "package-lock.json",
    "yarn.lock",
    "pnpm-lock.yaml",
    "Gemfile.lock",
    "mix.lock",
    "poetry.lock",
    "Cargo.lock",
    "go.sum",
    "composer.lock",
    "erl_crash.dump"
  ]
  @noise_suffixes [".min.js", ".min.css", ".snap", ".beam"]
  @noise_dirs ["node_modules", "vendor", "dist", "build", "_build", "deps", "cover", "doc"]
  @bugfix ~r/fix|bug|broken|hotfix|regression/i
  @firefighting ~r/revert|hotfix|emergency|rollback/i
  @pr_suffix ~r/\(#\d+\)\z/
  @author_cap 20

  @doc "Metadata of the `since` parameter."
  @spec since_meta() :: map()
  def since_meta do
    %{
      "name" => "since",
      "type" => "string",
      "required" => false,
      "default" => nil,
      "description" =>
        "Start date of the window as YYYY-MM-DD; default: 365 days before the newest commit."
    }
  end

  @doc "Metadata of the `until` parameter."
  @spec until_meta() :: map()
  def until_meta do
    %{
      "name" => "until",
      "type" => "string",
      "required" => false,
      "default" => nil,
      "description" => "End date of the window as YYYY-MM-DD; default: the newest commit date."
    }
  end

  @doc "Metadata of the `path` parameter."
  @spec path_meta() :: map()
  def path_meta do
    %{
      "name" => "path",
      "type" => "string",
      "required" => false,
      "default" => nil,
      "description" => "Relative path prefix limiting commits and files to that subtree."
    }
  end

  @doc """
  Validates the parameters and the run's history and resolves the window.
  `ranked` is true for an analysis that accepts the `limit` key; the
  analysis never reads it, because `gamio analyze` applies the limit.
  """
  @spec prepare(map(), map(), String.t(), boolean()) :: {:ok, map()} | {:error, String.t()}
  def prepare(run_data, params, analysis_id, ranked) do
    allowed = if ranked, do: ["since", "until", "path", "limit"], else: ["since", "until", "path"]

    with :ok <- Params.validate_keys(params, analysis_id, allowed),
         {:ok, since} <- date_param(params, "since", analysis_id),
         {:ok, until} <- date_param(params, "until", analysis_id),
         {:ok, path} <- path_param(params, analysis_id),
         {:ok, history} <- fetch_history(run_data, analysis_id) do
      window(history, since, until, path, analysis_id)
    end
  end

  @doc "Returns true for lockfiles, vendored, generated and build files."
  @spec noise?(String.t()) :: boolean()
  def noise?(path) do
    segments = String.split(path, "/")
    base = List.last(segments)
    dirs = Enum.drop(segments, -1)

    base in @noise_names or String.ends_with?(base, @noise_suffixes) or
      String.contains?(path, "CHANGELOG") or Enum.any?(dirs, &(&1 in @noise_dirs))
  end

  @doc "Returns true when `file` is `path` or lies under it; `nil` matches every file."
  @spec path_match?(String.t(), String.t() | nil) :: boolean()
  def path_match?(_file, nil), do: true
  def path_match?(file, path), do: file == path or String.starts_with?(file, path <> "/")

  @doc "Returns true when the commit's date lies inside the window, both ends included."
  @spec in_window?(map(), map()) :: boolean()
  def in_window?(commit, opts),
    do: commit["date"] >= opts["since"] and commit["date"] <= opts["until"]

  @doc "Returns the commits that touch `path`; every commit when `path` is `nil`."
  @spec in_path_commits(map(), String.t() | nil) :: [map()]
  def in_path_commits(history, nil), do: history["commits"]

  def in_path_commits(history, path) do
    Enum.filter(history["commits"], fn commit ->
      Enum.any?(commit["files"], &path_match?(&1, path))
    end)
  end

  @doc "Counts, per live file, the commits in the window and path that touched it."
  @spec churn_counts(map(), map()) :: %{String.t() => pos_integer()}
  def churn_counts(history, opts), do: count_files(history, opts, nil)

  @doc "Counts, per live file, the bug-fix commits in the window and path that touched it."
  @spec bugfix_counts(map(), map()) :: %{String.t() => pos_integer()}
  def bugfix_counts(history, opts), do: count_files(history, opts, @bugfix)

  @doc "Returns the firefighting commits in the window and path, newest first."
  @spec firefighting_commits(map(), map()) :: [map()]
  def firefighting_commits(history, opts) do
    history
    |> in_path_commits(opts["path"])
    |> Enum.filter(&(in_window?(&1, opts) and Regex.match?(@firefighting, &1["subject"])))
    |> Enum.sort_by(&{&1["date"], &1["hash"]}, :desc)
  end

  @doc "Returns up to five files to read first, each with the sorted signals that named it."
  @spec read_first(map(), map()) :: [map()]
  def read_first(history, opts) do
    churn = churn_counts(history, opts)
    bugs = bugfix_counts(history, opts)

    fires =
      for commit <- firefighting_commits(history, opts),
          file <- commit["files"],
          live?(file, history, opts),
          into: MapSet.new(),
          do: file

    (Map.keys(churn) ++ Map.keys(bugs) ++ MapSet.to_list(fires))
    |> Enum.uniq()
    |> Enum.map(&read_first_entry(&1, churn, bugs, fires))
    |> Enum.sort_by(fn {key, _entry} -> key end)
    |> Enum.take(5)
    |> Enum.map(fn {_key, entry} -> entry end)
  end

  @doc "Builds the shared read-first finding of an analysis."
  @spec read_first_finding(String.t(), map(), map()) :: Gamio.Analysis.finding()
  def read_first_finding(analysis_id, history, opts) do
    files = read_first(history, opts)
    evidence = Enum.map(files, &%{"file" => &1["file"], "line" => nil})

    rationale =
      case files do
        [] ->
          "No files carry history signals in the window."

        _files ->
          "Read these #{length(files)} files first; each entry lists the history signals that named it."
      end

    Finding.new(
      analysis_id <> ":read_first",
      "low",
      "Files to read first",
      "Read first",
      %{"files" => files},
      evidence,
      rationale
    )
  end

  @doc "Returns every author of the commits, sorted by name, with commit count and share."
  @spec shares([map()]) :: [map()]
  def shares([]), do: []

  def shares(commits) do
    total = length(commits)

    commits
    |> Enum.frequencies_by(& &1["author"])
    |> Enum.sort()
    |> Enum.map(fn {author, count} ->
      %{"author" => author, "commits" => count, "share" => Float.round(count / total, 3)}
    end)
  end

  @doc """
  Summarises the authors of the commits: the commit count, the number of
  authors, how many authors make at least half of the commits, and at most
  20 authors (those with the most commits, ties by name) listed by name.
  """
  @spec author_slice([map()]) :: map()
  def author_slice(commits) do
    all = shares(commits)

    listed =
      all
      |> Enum.sort_by(&{-&1["commits"], &1["author"]})
      |> Enum.take(@author_cap)
      |> Enum.sort_by(& &1["author"])

    %{
      "commits" => length(commits),
      "authors_total" => length(all),
      "authors_for_50pct" => authors_for_half(all, length(commits)),
      "authors" => listed
    }
  end

  @doc "Returns every month from the month of `since` to the month of `until`, as YYYY-MM."
  @spec months(String.t(), String.t()) :: [String.t()]
  def months(since, until) do
    last = year_month(until)

    since
    |> year_month()
    |> Stream.iterate(&next_month/1)
    |> Enum.take_while(&(&1 <= last))
    |> Enum.map(fn {year, month} ->
      "#{year}-#{month |> Integer.to_string() |> String.pad_leading(2, "0")}"
    end)
  end

  @doc "Counts the newest 200 commit subjects that end with a pull-request number."
  @spec squash_hint(map()) :: non_neg_integer()
  def squash_hint(history) do
    history["commits"]
    |> Enum.sort_by(&{&1["date"], &1["hash"]}, :desc)
    |> Enum.take(200)
    |> Enum.count(&Regex.match?(@pr_suffix, &1["subject"]))
  end

  defp date_param(params, key, analysis_id) do
    with {:ok, value} when is_binary(value) <- Map.fetch(params, key),
         {:ok, date} <- Date.from_iso8601(value) do
      {:ok, date}
    else
      :error ->
        {:ok, nil}

      _invalid ->
        {:error, ~s{Analysis "#{analysis_id}" parameter "#{key}" needs a YYYY-MM-DD date.}}
    end
  end

  defp path_param(params, analysis_id) do
    case Map.fetch(params, "path") do
      :error ->
        {:ok, nil}

      {:ok, value} when is_binary(value) ->
        relative_path(String.trim_trailing(value, "/"), analysis_id)

      {:ok, _other} ->
        {:error, hp4(analysis_id)}
    end
  end

  defp relative_path(path, analysis_id) do
    segments = String.split(path, "/")

    if path == "" or String.starts_with?(path, "/") or
         Enum.any?(segments, &(&1 in ["", ".", ".."])) do
      {:error, hp4(analysis_id)}
    else
      {:ok, path}
    end
  end

  defp fetch_history(%{"history" => %{"status" => "ok", "commits" => [_ | _]} = history}, _id),
    do: {:ok, history}

  defp fetch_history(%{"history" => %{"status" => status, "message" => message}}, analysis_id)
       when status in ["skipped", "failed"] do
    {:error,
     ~s{Analysis "#{analysis_id}" needs git history, but the run's history phase was #{status} (#{message}). Run gamio collect in a git repository.}}
  end

  defp fetch_history(_run_data, analysis_id) do
    {:error,
     ~s{Analysis "#{analysis_id}" needs git history, but the run has none. Run gamio collect in a git repository.}}
  end

  defp window(history, since, until, path, analysis_id) do
    newest = history["commits"] |> Enum.map(& &1["date"]) |> Enum.max()
    until_date = until || Date.from_iso8601!(newest)
    since_date = since || Date.add(until_date, -365)

    if Date.compare(since_date, until_date) == :gt do
      {:error, ~s{Analysis "#{analysis_id}" parameter "since" must not be after "until".}}
    else
      {:ok,
       %{
         "history" => history,
         "since" => Date.to_iso8601(since_date),
         "until" => Date.to_iso8601(until_date),
         "path" => path
       }}
    end
  end

  defp count_files(history, opts, pattern) do
    for commit <- in_path_commits(history, opts["path"]),
        in_window?(commit, opts),
        pattern == nil or Regex.match?(pattern, commit["subject"]),
        file <- commit["files"],
        live?(file, history, opts),
        reduce: %{} do
      counts -> Map.update(counts, file, 1, &(&1 + 1))
    end
  end

  defp live?(file, history, opts) do
    path_match?(file, opts["path"]) and not noise?(file) and file in history["files"]
  end

  defp read_first_entry(file, churn, bugs, fires) do
    churn_count = Map.get(churn, file, 0)
    bug_count = Map.get(bugs, file, 0)

    signals =
      [
        {"bugfixes", bug_count > 0},
        {"churn", churn_count > 0},
        {"firefighting", MapSet.member?(fires, file)},
        {"risk_overlap", churn_count > 0 and bug_count > 0}
      ]
      |> Enum.filter(fn {_name, on} -> on end)
      |> Enum.map(fn {name, _on} -> name end)

    key = {-length(signals), -(churn_count * bug_count), -churn_count, -bug_count, file}
    {key, %{"file" => file, "signals" => signals}}
  end

  defp authors_for_half(shares, total) do
    shares
    |> Enum.map(& &1["commits"])
    |> Enum.sort(:desc)
    |> Enum.reduce_while({0, 0}, fn count, {sum, authors} ->
      if sum * 2 >= total, do: {:halt, {sum, authors}}, else: {:cont, {sum + count, authors + 1}}
    end)
    |> elem(1)
  end

  defp year_month(date) do
    {:ok, parsed} = Date.from_iso8601(date)
    {parsed.year, parsed.month}
  end

  defp next_month({year, 12}), do: {year + 1, 1}
  defp next_month({year, month}), do: {year, month + 1}

  defp hp4(analysis_id),
    do: ~s{Analysis "#{analysis_id}" parameter "path" needs a non-empty relative path.}
end
```

4. Format every edited file.

**Red check:** before Do.3, the new test fails with an undefined module.
**Validate:** `mix compile --warnings-as-errors && mix format --check-formatted && mix test && mix credo --strict`
**Expect:** every command exits 0, `mix test` reports `0 failures`, and Credo's last line reads `found no issues.` This is the last step of PR 3.
**If it fails:** if `until_only` resolves `since` to `2025-11-01`, the
default used 366 days or a calendar month instead of `Date.add(until, -365)`;
if `read_first` orders `lib/a.ex` before `lib/b.ex`, the risk-overlap score
tie-breaker is missing; if `noise?("docs/guide.md")` is true, directory
matching used `String.contains?` instead of exact segments; if Credo reports
a line or nesting issue, split the line or extract a private helper without
changing any public name, message or result.

### Step 8 — Churn hotspots analysis

**Covers:** AC4, AC9, AC11

**Files:**
- create `lib/gamio/analysis/history_churn_hotspots.ex`
- create `test/gamio/analysis/history_churn_hotspots_test.exs`

**Do:**
1. Create `test/gamio/analysis/history_churn_hotspots_test.exs`:

```elixir
defmodule Gamio.Analysis.HistoryChurnHotspotsTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.HistoryChurnHotspots
  alias Gamio.Test.AnalysisData

  test "starts with read-first, then ranks every live file in the window" do
    assert {:ok, findings} = HistoryChurnHotspots.run(AnalysisData.sample(), %{})

    assert Enum.map(findings, & &1["subject"]) ==
             ["Read first", "lib/b.ex", "lib/a.ex", "lib/c.ex", "docs/guide.md"]

    assert Enum.map(findings, & &1["id"]) == [
             "history.churn_hotspots:read_first",
             "history.churn_hotspots:lib/b.ex",
             "history.churn_hotspots:lib/a.ex",
             "history.churn_hotspots:lib/c.ex",
             "history.churn_hotspots:docs/guide.md"
           ]

    assert Enum.at(findings, 1) == %{
             "id" => "history.churn_hotspots:lib/b.ex",
             "severity" => "low",
             "title" => "Churn hotspot",
             "subject" => "lib/b.ex",
             "metrics" => %{"commits" => 4, "evidence_total" => 1},
             "evidence" => [%{"file" => "lib/b.ex", "line" => nil}],
             "rationale" => "lib/b.ex was touched by 4 commits in the window."
           }

    assert List.last(findings)["rationale"] ==
             "docs/guide.md was touched by 1 commit in the window."

    assert length(hd(findings)["metrics"]["files"]) == 4
  end

  test "accepts limit but returns every finding, because analyze applies the limit" do
    assert HistoryChurnHotspots.run(AnalysisData.sample(), %{"limit" => 2}) ==
             HistoryChurnHotspots.run(AnalysisData.sample(), %{})
  end

  test "path and window parameters narrow the ranking" do
    assert {:ok, findings} = HistoryChurnHotspots.run(AnalysisData.sample(), %{"path" => "lib"})

    assert Enum.map(findings, & &1["subject"]) == [
             "Read first",
             "lib/b.ex",
             "lib/a.ex",
             "lib/c.ex"
           ]

    assert {:ok, windowed} =
             HistoryChurnHotspots.run(AnalysisData.sample(), %{
               "since" => "2026-09-01",
               "until" => "2026-10-31"
             })

    assert Enum.map(windowed, & &1["subject"]) == ["Read first", "lib/b.ex"]
    assert List.last(windowed)["metrics"] == %{"commits" => 2, "evidence_total" => 1}
  end

  test "invalid parameters and missing history are refused with exact messages" do
    assert HistoryChurnHotspots.run(AnalysisData.sample(), %{"nope" => 1}) ==
             {:error, ~s{Unknown parameter "nope" for analysis "history.churn_hotspots".}}

    assert HistoryChurnHotspots.run(%{"history" => nil}, %{}) ==
             {:error,
              ~s{Analysis "history.churn_hotspots" needs git history, but the run has none. Run gamio collect in a git repository.}}
  end

  test "catalog metadata declares the question, parameters and languages" do
    assert HistoryChurnHotspots.id() == "history.churn_hotspots"
    assert HistoryChurnHotspots.languages() == ["*"]
    desc = HistoryChurnHotspots.describe()
    assert desc["question"] == "Which files changed most in the window?"
    assert Enum.map(desc["parameters"], & &1["name"]) == ["since", "until", "path", "limit"]
  end
end
```

2. Run `mix test test/gamio/analysis/history_churn_hotspots_test.exs`; it fails with an
   undefined module. That is the red check.
3. Create `lib/gamio/analysis/history_churn_hotspots.ex` with exactly this content. Like every
   analysis (feature 004), `run/2` returns every finding in its final order
   and never cuts them; the shared read-first finding comes first so that
   the limit `gamio analyze` applies never removes it:

```elixir
defmodule Gamio.Analysis.HistoryChurnHotspots do
  @moduledoc """
  The `history.churn_hotspots` analysis: the shared read-first finding, then
  every live file ranked by the commits that touched it in the window. It
  returns every finding; `gamio analyze` applies the limit.
  """

  @behaviour Gamio.Analysis

  alias Gamio.Analysis.{Finding, History, Params}

  @impl true
  @spec id() :: String.t()
  def id, do: "history.churn_hotspots"

  @impl true
  @spec languages() :: [String.t()]
  def languages, do: ["*"]

  @impl true
  @spec describe() :: map()
  def describe do
    %{
      "question" => "Which files changed most in the window?",
      "parameters" => [
        History.since_meta(),
        History.until_meta(),
        History.path_meta(),
        Params.limit_meta(10)
      ]
    }
  end

  @impl true
  @spec run(map(), map()) :: {:ok, [Gamio.Analysis.finding()]} | {:error, String.t()}
  def run(data, params) do
    with {:ok, opts} <- History.prepare(data, params, id(), true) do
      history = opts["history"]

      ranked =
        history
        |> History.churn_counts(opts)
        |> Enum.sort_by(fn {file, count} -> {-count, file} end)
        |> Enum.map(&finding/1)

      {:ok, [History.read_first_finding(id(), history, opts) | ranked]}
    end
  end

  defp finding({file, count}) do
    Finding.new(
      "history.churn_hotspots:" <> file,
      severity(count),
      "Churn hotspot",
      file,
      %{"commits" => count},
      [%{"file" => file, "line" => nil}],
      "#{file} was touched by #{count} #{if count == 1, do: "commit", else: "commits"} in the window."
    )
  end

  defp severity(count) when count >= 20, do: "high"
  defp severity(count) when count >= 10, do: "medium"
  defp severity(_count), do: "low"
end
```

4. Format every edited file.

**Red check:** before Do.3, the new test fails with an undefined module.
**Validate:** `mix test test/gamio/analysis/history_churn_hotspots_test.exs && mix credo --strict`
**Expect:** exit 0, `0 failures`, and Credo's last line reads `found no issues.`
**If it fails:** if `lib/gone.ex` or `mix.lock` appears, `History.churn_counts/2` was bypassed; if `Read first` is not the first finding, the read-first finding was appended instead of prepended; if `"evidence_total"` is missing from `metrics`, feature 004's `Finding.new/7` does not add it: stop and report.

### Step 9 — Bug clusters analysis

**Covers:** AC6, AC9, AC11

**Files:**
- create `lib/gamio/analysis/history_bug_clusters.ex`
- create `test/gamio/analysis/history_bug_clusters_test.exs`

**Do:**
1. Create `test/gamio/analysis/history_bug_clusters_test.exs`:

```elixir
defmodule Gamio.Analysis.HistoryBugClustersTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.HistoryBugClusters
  alias Gamio.Test.AnalysisData

  test "lists bug-fix files and risk overlap ordered by churn times bug-fix commits" do
    assert {:ok, [read_first, finding]} = HistoryBugClusters.run(AnalysisData.sample(), %{})

    assert finding == %{
             "id" => "history.bug_clusters",
             "severity" => "medium",
             "title" => "Bug-fix clusters",
             "subject" => "Bug-fix clusters",
             "metrics" => %{
               "bugfix_top" => [
                 %{"file" => "lib/b.ex", "bugfixes" => 2},
                 %{"file" => "lib/a.ex", "bugfixes" => 1}
               ],
               "bugfix_total" => 2,
               "risk_overlap" => [
                 %{"file" => "lib/b.ex", "churn" => 4, "bugfixes" => 2, "score" => 8},
                 %{"file" => "lib/a.ex", "churn" => 3, "bugfixes" => 1, "score" => 3}
               ],
               "risk_overlap_total" => 2,
               "evidence_total" => 2
             },
             "evidence" => [
               %{"file" => "lib/a.ex", "line" => nil},
               %{"file" => "lib/b.ex", "line" => nil}
             ],
             "rationale" =>
               "2 files appear in both the churn and bug-fix lists; bug-fix subjects match fix, bug, broken, hotfix or regression ignoring case."
           }

    assert read_first["id"] == "history.bug_clusters:read_first"
    assert length(read_first["metrics"]["files"]) == 4
  end

  test "each list holds at most 20 files and carries its total" do
    files = for n <- 1..25, do: "lib/f#{String.pad_leading(Integer.to_string(n), 2, "0")}.ex"

    commits =
      Enum.map(files, fn file ->
        %{
          "hash" => "h-" <> file,
          "author" => "Dana",
          "date" => "2026-06-01",
          "subject" => "fix " <> file,
          "merge" => false,
          "files" => [file]
        }
      end)

    history = %{
      "status" => "ok",
      "message" => nil,
      "shallow" => false,
      "commits" => commits,
      "files" => files
    }

    assert {:ok, [_read_first, finding]} = HistoryBugClusters.run(%{"history" => history}, %{})
    assert length(finding["metrics"]["bugfix_top"]) == 20
    assert finding["metrics"]["bugfix_total"] == 25
    assert length(finding["metrics"]["risk_overlap"]) == 20
    assert finding["metrics"]["risk_overlap_total"] == 25
    assert hd(finding["metrics"]["bugfix_top"]) == %{"file" => "lib/f01.ex", "bugfixes" => 1}
    assert length(finding["evidence"]) == 20
    assert finding["metrics"]["evidence_total"] == 20
    assert finding["severity"] == "low"
  end

  test "invalid parameters and missing history fail" do
    assert HistoryBugClusters.run(AnalysisData.sample(), %{"limit" => 5}) ==
             {:error, ~s{Unknown parameter "limit" for analysis "history.bug_clusters".}}

    assert HistoryBugClusters.run(AnalysisData.sample(), %{"until" => "nope"}) ==
             {:error,
              ~s{Analysis "history.bug_clusters" parameter "until" needs a YYYY-MM-DD date.}}

    assert HistoryBugClusters.run(%{"history" => nil}, %{}) ==
             {:error,
              ~s{Analysis "history.bug_clusters" needs git history, but the run has none. Run gamio collect in a git repository.}}
  end

  test "catalog metadata declares the question, parameters and languages" do
    assert HistoryBugClusters.id() == "history.bug_clusters"
    assert HistoryBugClusters.languages() == ["*"]
    desc = HistoryBugClusters.describe()
    assert desc["question"] == "Which files collect bug-fix commits and risk overlap?"
    assert Enum.map(desc["parameters"], & &1["name"]) == ["since", "until", "path"]
  end
end
```

2. Run `mix test test/gamio/analysis/history_bug_clusters_test.exs`; it fails with an
   undefined module. That is the red check.
3. Create `lib/gamio/analysis/history_bug_clusters.ex` with exactly this content. Like every
   analysis (feature 004), `run/2` returns every finding in its final order
   and never cuts them; the shared read-first finding comes first so that
   the limit `gamio analyze` applies never removes it:

```elixir
defmodule Gamio.Analysis.HistoryBugClusters do
  @moduledoc """
  The `history.bug_clusters` analysis: the shared read-first finding, then
  one finding with the files that collect bug-fix commits and their overlap
  with churn. Each list holds at most 20 files and carries its total.
  """

  @behaviour Gamio.Analysis

  alias Gamio.Analysis.{Finding, History}

  @list_cap 20

  @impl true
  @spec id() :: String.t()
  def id, do: "history.bug_clusters"

  @impl true
  @spec languages() :: [String.t()]
  def languages, do: ["*"]

  @impl true
  @spec describe() :: map()
  def describe do
    %{
      "question" => "Which files collect bug-fix commits and risk overlap?",
      "parameters" => [
        History.since_meta(),
        History.until_meta(),
        History.path_meta()
      ]
    }
  end

  @impl true
  @spec run(map(), map()) :: {:ok, [Gamio.Analysis.finding()]} | {:error, String.t()}
  def run(data, params) do
    with {:ok, opts} <- History.prepare(data, params, id(), false) do
      history = opts["history"]
      churn = History.churn_counts(history, opts)
      bugs = History.bugfix_counts(history, opts)

      bugfix =
        bugs
        |> Enum.sort_by(fn {file, count} -> {-count, file} end)
        |> Enum.map(fn {file, count} -> %{"file" => file, "bugfixes" => count} end)

      overlap =
        bugs
        |> Enum.filter(fn {file, _count} -> Map.has_key?(churn, file) end)
        |> Enum.map(fn {file, count} ->
          %{
            "file" => file,
            "churn" => churn[file],
            "bugfixes" => count,
            "score" => churn[file] * count
          }
        end)
        |> Enum.sort_by(&{-&1["score"], &1["file"]})

      {:ok, [History.read_first_finding(id(), history, opts), finding(bugfix, overlap)]}
    end
  end

  defp finding(bugfix, overlap) do
    max_score = overlap |> Enum.map(& &1["score"]) |> Enum.max(fn -> 0 end)
    bugfix_top = Enum.take(bugfix, @list_cap)
    overlap_top = Enum.take(overlap, @list_cap)
    evidence = Enum.map(bugfix_top ++ overlap_top, &%{"file" => &1["file"], "line" => nil})
    noun = if length(overlap) == 1, do: "file appears", else: "files appear"

    metrics = %{
      "bugfix_top" => bugfix_top,
      "bugfix_total" => length(bugfix),
      "risk_overlap" => overlap_top,
      "risk_overlap_total" => length(overlap)
    }

    Finding.new(
      "history.bug_clusters",
      severity(max_score),
      "Bug-fix clusters",
      "Bug-fix clusters",
      metrics,
      evidence,
      "#{length(overlap)} #{noun} in both the churn and bug-fix lists; " <>
        "bug-fix subjects match fix, bug, broken, hotfix or regression ignoring case."
    )
  end

  defp severity(score) when score >= 20, do: "high"
  defp severity(score) when score >= 5, do: "medium"
  defp severity(_score), do: "low"
end
```

4. Format every edited file.

**Red check:** before Do.3, the new test fails with an undefined module.
**Validate:** `mix test test/gamio/analysis/history_bug_clusters_test.exs && mix credo --strict`
**Expect:** exit 0, `0 failures`, and Credo's last line reads `found no issues.`
**If it fails:** if `lib/a.ex` sorts before `lib/b.ex` in `risk_overlap`, the score sort was ascending; if `lib/gone.ex` appears in bug fixes, the live filter was skipped; if a list holds 25 files, the 20-file cap was not applied.

### Step 10 — Bus factor analysis

**Covers:** AC5, AC9, AC10, AC11

**Files:**
- create `lib/gamio/analysis/history_bus_factor.ex`
- create `test/gamio/analysis/history_bus_factor_test.exs`

**Do:**
1. Create `test/gamio/analysis/history_bus_factor_test.exs`:

```elixir
defmodule Gamio.Analysis.HistoryBusFactorTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.HistoryBusFactor
  alias Gamio.Test.AnalysisData

  test "reports window, all-time and recent six-month shares without ranking people" do
    assert {:ok, [read_first, finding]} = HistoryBusFactor.run(AnalysisData.sample(), %{})

    assert finding["id"] == "history.bus_factor"
    assert finding["severity"] == "medium"
    assert finding["title"] == "Bus factor"
    assert finding["subject"] == "Author concentration"
    assert finding["evidence"] == []

    assert finding["metrics"] == %{
             "window" => %{
               "commits" => 7,
               "authors_total" => 3,
               "authors_for_50pct" => 2,
               "authors" => [
                 %{"author" => "Alice", "commits" => 2, "share" => 0.286},
                 %{"author" => "Bob", "commits" => 3, "share" => 0.429},
                 %{"author" => "Carol", "commits" => 2, "share" => 0.286}
               ]
             },
             "all_time" => %{
               "commits" => 8,
               "authors_total" => 3,
               "authors_for_50pct" => 2,
               "authors" => [
                 %{"author" => "Alice", "commits" => 3, "share" => 0.375},
                 %{"author" => "Bob", "commits" => 3, "share" => 0.375},
                 %{"author" => "Carol", "commits" => 2, "share" => 0.25}
               ]
             },
             "recent_6mo" => %{
               "commits" => 6,
               "authors_total" => 3,
               "authors_for_50pct" => 1,
               "authors" => [
                 %{"author" => "Alice", "commits" => 2, "share" => 0.333},
                 %{"author" => "Bob", "commits" => 3, "share" => 0.5},
                 %{"author" => "Carol", "commits" => 1, "share" => 0.167}
               ]
             },
             "evidence_total" => 0
           }

    assert finding["rationale"] ==
             "The window has 7 non-merge commits by 3 authors; 2 of them account for at least half of the commits, and the largest single-author share is 42.9%. Author concentration is a risk to the project, not a ranking of people. Automated commits and mass refactors can skew shares. 1 of the newest 200 commit subjects end with a pull-request number; authorship may reflect whoever merged the pull request."

    refute finding["rationale"] =~ "Alice"
    assert read_first["id"] == "history.bus_factor:read_first"
  end

  test "adds the short-window caveat and handles a single-author window" do
    assert {:ok, [_read_first, finding]} =
             HistoryBusFactor.run(AnalysisData.sample(), %{
               "since" => "2026-12-01",
               "until" => "2026-12-15"
             })

    assert finding["severity"] == "high"

    assert finding["metrics"]["window"] == %{
             "commits" => 1,
             "authors_total" => 1,
             "authors_for_50pct" => 1,
             "authors" => [%{"author" => "Bob", "commits" => 1, "share" => 1.0}]
           }

    assert finding["rationale"] =~ "the largest single-author share is 100.0%."

    assert finding["rationale"] =~
             "The window is shorter than three months, so bus factor is noisy."
  end

  test "adds the pull-request caveat only when recent subjects end with a PR number" do
    history = AnalysisData.sample()["history"]

    commits =
      Enum.map(history["commits"], fn commit ->
        if commit["subject"] == "update docs (#42)",
          do: %{commit | "subject" => "update docs"},
          else: commit
      end)

    data = put_in(AnalysisData.sample(), ["history", "commits"], commits)
    assert {:ok, [_, finding]} = HistoryBusFactor.run(data, %{})
    refute finding["rationale"] =~ "pull-request number"
  end

  test "catalog metadata declares the question, parameters and languages" do
    assert HistoryBusFactor.id() == "history.bus_factor"
    assert HistoryBusFactor.languages() == ["*"]
    desc = HistoryBusFactor.describe()
    assert desc["question"] == "How concentrated is authorship, and what risk does it show?"
    assert Enum.map(desc["parameters"], & &1["name"]) == ["since", "until", "path"]
  end
end
```

2. Run `mix test test/gamio/analysis/history_bus_factor_test.exs`; it fails with an
   undefined module. That is the red check.
3. Create `lib/gamio/analysis/history_bus_factor.ex` with exactly this content. Like every
   analysis (feature 004), `run/2` returns every finding in its final order
   and never cuts them; the shared read-first finding comes first so that
   the limit `gamio analyze` applies never removes it:

```elixir
defmodule Gamio.Analysis.HistoryBusFactor do
  @moduledoc """
  The `history.bus_factor` analysis: how concentrated authorship is, as a
  risk to the project. Authors are listed by name, never ranked.
  """

  @behaviour Gamio.Analysis

  alias Gamio.Analysis.{Finding, History}

  @impl true
  @spec id() :: String.t()
  def id, do: "history.bus_factor"

  @impl true
  @spec languages() :: [String.t()]
  def languages, do: ["*"]

  @impl true
  @spec describe() :: map()
  def describe do
    %{
      "question" => "How concentrated is authorship, and what risk does it show?",
      "parameters" => [History.since_meta(), History.until_meta(), History.path_meta()]
    }
  end

  @impl true
  @spec run(map(), map()) :: {:ok, [Gamio.Analysis.finding()]} | {:error, String.t()}
  def run(data, params) do
    with {:ok, opts} <- History.prepare(data, params, id(), false) do
      history = opts["history"]
      all = history |> History.in_path_commits(opts["path"]) |> Enum.reject(& &1["merge"])
      recent_since = opts["until"] |> Date.from_iso8601!() |> Date.add(-182) |> Date.to_iso8601()

      metrics = %{
        "window" => History.author_slice(Enum.filter(all, &History.in_window?(&1, opts))),
        "all_time" => History.author_slice(all),
        "recent_6mo" =>
          History.author_slice(
            Enum.filter(all, &(&1["date"] >= recent_since and &1["date"] <= opts["until"]))
          )
      }

      {:ok, [History.read_first_finding(id(), history, opts), finding(metrics, history, opts)]}
    end
  end

  defp finding(metrics, history, opts) do
    window = metrics["window"]
    max_share = window["authors"] |> Enum.map(& &1["share"]) |> Enum.max(fn -> 0.0 end)

    Finding.new(
      "history.bus_factor",
      severity(max_share),
      "Bus factor",
      "Author concentration",
      metrics,
      [],
      rationale(window, max_share, history, opts)
    )
  end

  defp rationale(window, max_share, history, opts) do
    span = Date.diff(Date.from_iso8601!(opts["until"]), Date.from_iso8601!(opts["since"]))
    hint = History.squash_hint(history)

    [
      "The window has #{window["commits"]} non-merge commits by #{window["authors_total"]} authors; " <>
        "#{window["authors_for_50pct"]} of them account for at least half of the commits, " <>
        "and the largest single-author share is #{Float.round(max_share * 100, 1)}%.",
      "Author concentration is a risk to the project, not a ranking of people.",
      if(span < 90, do: "The window is shorter than three months, so bus factor is noisy."),
      "Automated commits and mass refactors can skew shares.",
      if(hint > 0,
        do:
          "#{hint} of the newest 200 commit subjects end with a pull-request number; " <>
            "authorship may reflect whoever merged the pull request."
      )
    ]
    |> Enum.reject(&is_nil/1)
    |> Enum.join(" ")
  end

  defp severity(share) when share >= 0.6, do: "high"
  defp severity(share) when share >= 0.4, do: "medium"
  defp severity(_share), do: "low"
end
```

4. Format every edited file.

**Red check:** before Do.3, the new test fails with an undefined module.
**Validate:** `mix test test/gamio/analysis/history_bus_factor_test.exs && mix credo --strict`
**Expect:** exit 0, `0 failures`, and Credo's last line reads `found no issues.`
**If it fails:** if merge commits are counted, the `Enum.reject` on `"merge"` is missing; if authors are ordered by share, `History.author_slice/1` was bypassed; if the severity is `"high"` on the default window, it was computed from all three slices instead of the window only.

### Step 11 — Momentum analysis

**Covers:** AC7, AC9, AC11

**Files:**
- create `lib/gamio/analysis/history_momentum.ex`
- create `test/gamio/analysis/history_momentum_test.exs`

**Do:**
1. Create `test/gamio/analysis/history_momentum_test.exs`:

```elixir
defmodule Gamio.Analysis.HistoryMomentumTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.HistoryMomentum
  alias Gamio.Test.AnalysisData

  test "counts monthly commits in the window, empty months included, and all-time first and last dates" do
    assert {:ok, [read_first, finding]} = HistoryMomentum.run(AnalysisData.sample(), %{})

    assert finding == %{
             "id" => "history.momentum",
             "severity" => "low",
             "title" => "Project momentum",
             "subject" => "Commit activity",
             "metrics" => %{
               "monthly_commits" => [
                 %{"month" => "2025-12", "commits" => 0},
                 %{"month" => "2026-01", "commits" => 0},
                 %{"month" => "2026-02", "commits" => 0},
                 %{"month" => "2026-03", "commits" => 0},
                 %{"month" => "2026-04", "commits" => 0},
                 %{"month" => "2026-05", "commits" => 1},
                 %{"month" => "2026-06", "commits" => 0},
                 %{"month" => "2026-07", "commits" => 1},
                 %{"month" => "2026-08", "commits" => 1},
                 %{"month" => "2026-09", "commits" => 1},
                 %{"month" => "2026-10", "commits" => 1},
                 %{"month" => "2026-11", "commits" => 1},
                 %{"month" => "2026-12", "commits" => 2}
               ],
               "first_commit" => "2024-01-10",
               "last_commit" => "2026-12-10",
               "window_commits" => 8,
               "evidence_total" => 0
             },
             "evidence" => [],
             "rationale" =>
               "The window has 8 commits over 13 months, 6 of them without commits; the first commit is 2024-01-10 and the last is 2026-12-10."
           }

    assert read_first["id"] == "history.momentum:read_first"
  end

  test "adds the short-window caveat and validates parameters" do
    assert {:ok, [_, finding]} =
             HistoryMomentum.run(AnalysisData.sample(), %{
               "since" => "2026-11-01",
               "until" => "2026-12-15"
             })

    assert finding["metrics"]["monthly_commits"] == [
             %{"month" => "2026-11", "commits" => 1},
             %{"month" => "2026-12", "commits" => 2}
           ]

    assert finding["metrics"]["first_commit"] == "2024-01-10"
    assert finding["metrics"]["last_commit"] == "2026-12-10"

    assert finding["rationale"] =~
             "The window is shorter than three months, so momentum is noisy."

    assert HistoryMomentum.run(AnalysisData.sample(), %{"until" => "2026/12/15"}) ==
             {:error, ~s{Analysis "history.momentum" parameter "until" needs a YYYY-MM-DD date.}}

    assert HistoryMomentum.run(%{"history" => nil}, %{}) ==
             {:error,
              ~s{Analysis "history.momentum" needs git history, but the run has none. Run gamio collect in a git repository.}}
  end

  test "catalog metadata declares the question, parameters and languages" do
    assert HistoryMomentum.id() == "history.momentum"
    assert HistoryMomentum.languages() == ["*"]
    desc = HistoryMomentum.describe()
    assert desc["question"] == "How has commit activity changed over time?"
    assert Enum.map(desc["parameters"], & &1["name"]) == ["since", "until", "path"]
  end
end
```

2. Run `mix test test/gamio/analysis/history_momentum_test.exs`; it fails with an
   undefined module. That is the red check.
3. Create `lib/gamio/analysis/history_momentum.ex` with exactly this content. Like every
   analysis (feature 004), `run/2` returns every finding in its final order
   and never cuts them; the shared read-first finding comes first so that
   the limit `gamio analyze` applies never removes it:

```elixir
defmodule Gamio.Analysis.HistoryMomentum do
  @moduledoc "The `history.momentum` analysis: commits per month in the window and the first and last commit dates."

  @behaviour Gamio.Analysis

  alias Gamio.Analysis.{Finding, History}

  @impl true
  @spec id() :: String.t()
  def id, do: "history.momentum"

  @impl true
  @spec languages() :: [String.t()]
  def languages, do: ["*"]

  @impl true
  @spec describe() :: map()
  def describe do
    %{
      "question" => "How has commit activity changed over time?",
      "parameters" => [History.since_meta(), History.until_meta(), History.path_meta()]
    }
  end

  @impl true
  @spec run(map(), map()) :: {:ok, [Gamio.Analysis.finding()]} | {:error, String.t()}
  def run(data, params) do
    with {:ok, opts} <- History.prepare(data, params, id(), false) do
      history = opts["history"]
      path_commits = History.in_path_commits(history, opts["path"])
      window_commits = Enum.filter(path_commits, &History.in_window?(&1, opts))
      counts = Enum.frequencies_by(window_commits, &String.slice(&1["date"], 0, 7))

      monthly =
        Enum.map(History.months(opts["since"], opts["until"]), fn month ->
          %{"month" => month, "commits" => Map.get(counts, month, 0)}
        end)

      dates = Enum.map(path_commits, & &1["date"])

      metrics = %{
        "monthly_commits" => monthly,
        "first_commit" => Enum.min(dates, fn -> nil end),
        "last_commit" => Enum.max(dates, fn -> nil end),
        "window_commits" => length(window_commits)
      }

      {:ok, [History.read_first_finding(id(), history, opts), finding(metrics, opts)]}
    end
  end

  defp finding(metrics, opts) do
    monthly = metrics["monthly_commits"]
    empty = Enum.count(monthly, &(&1["commits"] == 0))
    span = Date.diff(Date.from_iso8601!(opts["until"]), Date.from_iso8601!(opts["since"]))

    rationale =
      "The window has #{metrics["window_commits"]} commits over #{length(monthly)} months, " <>
        "#{empty} of them without commits; the first commit is #{metrics["first_commit"] || "unknown"} " <>
        "and the last is #{metrics["last_commit"] || "unknown"}." <>
        if(span < 90,
          do: " The window is shorter than three months, so momentum is noisy.",
          else: ""
        )

    Finding.new(
      "history.momentum",
      "low",
      "Project momentum",
      "Commit activity",
      metrics,
      [],
      rationale
    )
  end
end
```

4. Format every edited file.

**Red check:** before Do.3, the new test fails with an undefined module.
**Validate:** `mix test test/gamio/analysis/history_momentum_test.exs && mix credo --strict`
**Expect:** exit 0, `0 failures`, and Credo's last line reads `found no issues.`
**If it fails:** if `first_commit` is `2026-05-01`, first/last were computed from window commits instead of `path_commits`; if empty months are missing, `History.months/2` was not used.

### Step 12 — Firefighting analysis

**Covers:** AC8, AC9, AC11

**Files:**
- create `lib/gamio/analysis/history_firefighting.ex`
- create `test/gamio/analysis/history_firefighting_test.exs`

**Do:**
1. Create `test/gamio/analysis/history_firefighting_test.exs`:

```elixir
defmodule Gamio.Analysis.HistoryFirefightingTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.HistoryFirefighting
  alias Gamio.Test.AnalysisData

  test "counts subject matches, caps examples at 15 and calls small counts unreliable" do
    assert {:ok, [read_first, finding]} = HistoryFirefighting.run(AnalysisData.sample(), %{})

    assert finding == %{
             "id" => "history.firefighting",
             "severity" => "low",
             "title" => "Firefighting commits",
             "subject" => "Emergency and revert commits",
             "metrics" => %{
               "count" => 2,
               "examples" => [
                 %{"hash" => "c08", "date" => "2026-12-10", "subject" => "emergency patch"},
                 %{"hash" => "c04", "date" => "2026-09-05", "subject" => "hotfix urgent rollback"}
               ],
               "window_commits" => 8,
               "evidence_total" => 0
             },
             "evidence" => [],
             "rationale" =>
               "Only 2 commits in the window match revert, hotfix, emergency or rollback; this signal is unreliable and does not prove the project is stable."
           }

    assert read_first["id"] == "history.firefighting:read_first"
  end

  test "reports a reliable count with at most 15 examples" do
    commits = AnalysisData.sample()["history"]["commits"]

    extra =
      for n <- 1..20 do
        day = String.pad_leading(Integer.to_string(n), 2, "0")

        %{
          "hash" => "x" <> day,
          "author" => "Dave",
          "date" => "2026-12-" <> day,
          "subject" => "revert change #{n}",
          "merge" => false,
          "files" => ["lib/a.ex"]
        }
      end

    data = put_in(AnalysisData.sample(), ["history", "commits"], commits ++ extra)
    assert {:ok, [_, finding]} = HistoryFirefighting.run(data, %{})
    assert finding["metrics"]["count"] == 22
    assert length(finding["metrics"]["examples"]) == 15
    assert hd(finding["metrics"]["examples"])["hash"] == "x20"
    assert finding["severity"] == "high"

    assert finding["rationale"] ==
             "22 commits in the window match revert, hotfix, emergency or rollback; commit-message-based signals depend on message discipline."
  end

  test "catalog metadata declares the question, parameters and languages" do
    assert HistoryFirefighting.id() == "history.firefighting"
    assert HistoryFirefighting.languages() == ["*"]
    desc = HistoryFirefighting.describe()
    assert desc["question"] == "How many emergency or revert commits appear in the window?"
    assert Enum.map(desc["parameters"], & &1["name"]) == ["since", "until", "path"]
  end
end
```

2. Run `mix test test/gamio/analysis/history_firefighting_test.exs`; it fails with an
   undefined module. That is the red check.
3. Create `lib/gamio/analysis/history_firefighting.ex` with exactly this content. Like every
   analysis (feature 004), `run/2` returns every finding in its final order
   and never cuts them; the shared read-first finding comes first so that
   the limit `gamio analyze` applies never removes it:

```elixir
defmodule Gamio.Analysis.HistoryFirefighting do
  @moduledoc "The `history.firefighting` analysis: revert, hotfix, emergency and rollback commits in the window."

  @behaviour Gamio.Analysis

  alias Gamio.Analysis.{Finding, History}

  @impl true
  @spec id() :: String.t()
  def id, do: "history.firefighting"

  @impl true
  @spec languages() :: [String.t()]
  def languages, do: ["*"]

  @impl true
  @spec describe() :: map()
  def describe do
    %{
      "question" => "How many emergency or revert commits appear in the window?",
      "parameters" => [History.since_meta(), History.until_meta(), History.path_meta()]
    }
  end

  @impl true
  @spec run(map(), map()) :: {:ok, [Gamio.Analysis.finding()]} | {:error, String.t()}
  def run(data, params) do
    with {:ok, opts} <- History.prepare(data, params, id(), false) do
      history = opts["history"]
      matches = History.firefighting_commits(history, opts)

      window_commits =
        history
        |> History.in_path_commits(opts["path"])
        |> Enum.count(&History.in_window?(&1, opts))

      examples =
        matches
        |> Enum.take(15)
        |> Enum.map(&%{"hash" => &1["hash"], "date" => &1["date"], "subject" => &1["subject"]})

      metrics = %{
        "count" => length(matches),
        "examples" => examples,
        "window_commits" => window_commits
      }

      {:ok, [History.read_first_finding(id(), history, opts), finding(metrics)]}
    end
  end

  defp finding(metrics) do
    count = metrics["count"]

    rationale =
      if count <= 2 do
        "Only #{count} commits in the window match revert, hotfix, emergency or rollback; " <>
          "this signal is unreliable and does not prove the project is stable."
      else
        "#{count} commits in the window match revert, hotfix, emergency or rollback; " <>
          "commit-message-based signals depend on message discipline."
      end

    Finding.new(
      "history.firefighting",
      severity(count),
      "Firefighting commits",
      "Emergency and revert commits",
      metrics,
      [],
      rationale
    )
  end

  defp severity(count) when count >= 6, do: "high"
  defp severity(count) when count >= 3, do: "medium"
  defp severity(_count), do: "low"
end
```

4. Format every edited file.

**Red check:** before Do.3, the new test fails with an undefined module.
**Validate:** `mix test test/gamio/analysis/history_firefighting_test.exs && mix credo --strict`
**Expect:** exit 0, `0 failures`, and Credo's last line reads `found no issues.`
**If it fails:** if examples are ordered oldest first, `firefighting_commits` sorted ascending; if a count of 2 claims stability, the `count <= 2` branch is missing.

### Step 13 — Catalog and analyze tests for the five history analyses

**Covers:** AC4–AC11 (catalog wiring and missing history errors)

**Files:**
- edit `lib/gamio/analysis/catalog.ex`
- edit `test/gamio/analysis/catalog_test.exs`
- edit `test/gamio/commands/analyze_test.exs`

**Do:**
1. In `Gamio.Analysis.Catalog`, alias the five modules
   `HistoryBugClusters`, `HistoryBusFactor`, `HistoryChurnHotspots`,
   `HistoryFirefighting`, `HistoryMomentum` and add them to `@analyses` in
   sorted id order: after `DataEctoGraph` and before
   `HygieneDeadCandidates`, in this order: `HistoryBugClusters`,
   `HistoryBusFactor`, `HistoryChurnHotspots`, `HistoryFirefighting`,
   `HistoryMomentum`. Keep the rest unchanged.
2. Update `test/gamio/analysis/catalog_test.exs`:
   - `@all_ids` becomes the 16 sorted ids:
     `boundaries.cross_app`, `boundaries.namespace_leaks`,
     `complexity.hotspots`, `coupling.compile_time_chains`,
     `coupling.cycles`, `coupling.hubs`, `data.ecto_graph`,
     `history.bug_clusters`, `history.bus_factor`,
     `history.churn_hotspots`, `history.firefighting`, `history.momentum`,
     `hygiene.dead_candidates`, `hygiene.undocumented_public`,
     `risk.untested_complexity`, `size.largest_modules`.
   - `@universal_ids` becomes the 12 sorted ids: the existing 7 universal ids
     plus `history.bug_clusters`, `history.bus_factor`,
     `history.churn_hotspots`, `history.firefighting`, `history.momentum`.
   - In the `list/1` test that asserts
     `Enum.map(entries, & &1["id"]) == @all_ids`, keep the body unchanged;
     only the lists change.
   - Keep the sample selection in the two loop tests; `AnalysisData.sample()`
     and `AnalysisData.sample_with_imports()` now both carry history, so all
     16 analyses return findings.
3. Update `test/gamio/commands/analyze_test.exs`:
   - Make sure the module has the aliases `Gamio.Store.SQLite.Writer`,
     `Gamio.Test.Exploration`, `Gamio.Test.HistoryData` and
     `Gamio.Test.Sandbox`; add each one that is missing as its own
     `alias` line next to the existing aliases, in alphabetical order.
   - In `"an unknown analysis id names the id and the valid analyses"` replace
     the expected valid list with the 16 sorted ids from Do.2.
   - Add these two tests:

```elixir
  test "history analyses fail with a missing-history message on a run without history" do
    {dir, db} = seed()

    for id <- [
          "history.bug_clusters",
          "history.bus_factor",
          "history.churn_hotspots",
          "history.firefighting",
          "history.momentum"
        ] do
      assert call(db, dir, [id], %{"run" => "1"}) ==
               {:error,
                ~s{Analysis "#{id}" needs git history, but the run has none. Run gamio collect in a git repository.}}
    end
  end

  test "analyze runs a history analysis on a stored history run" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "history.db")

    attrs = %{
      root: "/tmp/gamio-exploration-root",
      git_sha: "abc123",
      started_at: "2026-12-22T10:00:00Z",
      finished_at: "2026-12-22T10:00:01Z",
      history: HistoryData.sample()
    }

    assert {:ok, %{run_id: 1}} = Writer.write_run(db, attrs, [Exploration.facts()])

    before = {File.read!(db), dir |> File.ls!() |> Enum.sort()}
    assert {:ok, %{data: data, warnings: []}} = call(db, dir, ["history.churn_hotspots"], %{"run" => "1"})
    assert data["analysis"] == "history.churn_hotspots"
    assert hd(data["findings"])["id"] == "history.churn_hotspots:read_first"
    assert Enum.at(data["findings"], 1)["subject"] == "lib/b.ex"
    assert data["total"] == 5
    assert data["truncated"] == false

    assert {:ok, %{data: limited}} =
             call(db, dir, ["history.churn_hotspots"], %{"run" => "1", "params" => ~s({"limit":2})})

    assert Enum.map(limited["findings"], & &1["subject"]) == ["Read first", "lib/b.ex"]
    assert limited["total"] == 5
    assert limited["truncated"] == true
    assert {File.read!(db), dir |> File.ls!() |> Enum.sort()} == before
  end
```

4. Format every edited file.

**Red check:** before Do.1, catalog tests fail with 11 ids and unknown
analysis; the missing-history test fails because the modules do not exist.
**Validate:** `mix test test/gamio/analysis/catalog_test.exs test/gamio/commands/analyze_test.exs && mix credo --strict`
**Expect:** exit 0, `0 failures`, and Credo's last line reads `found no issues.`
**If it fails:** an id order mismatch means `@analyses` order differs from
sorted id; a catalog loop failing on a history analysis means
`AnalysisData.sample/0` or `sample_with_imports/0` lost the `"history"` key;
an `analysis_data` function clause error means Step 5's snapshot callback was
not implemented.

### Step 14 — Query schema metadata and describe goldens

**Covers:** AC12 (describe/query metadata)

**Files:**
- edit `lib/gamio/query/schema.ex`
- edit `test/gamio/query/schema_test.exs`
- edit `test/gamio/commands/describe_test.exs`
- edit `test/golden/describe.json`

**Do:**
1. In `Gamio.Query.Schema`, append four table tuples after `issues` in this
   order: `history_runs`, `history_commits`, `history_commit_files`,
   `history_files`, with these exact meanings and columns (each column tuple
   is `{name, type, unit, nullable, meaning}`):
   - `history_runs` meaning `"One history collection result per run; runs without history have no row."`:
     `{"run_id", "INTEGER", nil, false, "The run the history belongs to."}`,
     `{"status", "TEXT", nil, false, "Phase status: ok, skipped or failed."}`,
     `{"message", "TEXT", nil, true, "Plain message for skipped or shallow history; null for an ordinary ok history."}`,
     `{"shallow", "INTEGER", nil, false, "1 when the repository was a shallow clone, 0 otherwise."}`,
     `{"commit_count", "INTEGER", "commits", false, "Number of stored commits."}`,
     `{"file_count", "INTEGER", "files", false, "Number of tracked files at collection."}`.
   - `history_commits` meaning `"Commits collected for a run, with mailmap author names and dates."`:
     `{"run_id", "INTEGER", nil, false, "The run the commit belongs to."}`,
     `{"commit_hash", "TEXT", nil, false, "Full commit hash."}`,
     `{"author_name", "TEXT", nil, false, "Author name after git's mailmap."}`,
     `{"authored_on", "TEXT", nil, false, "Author date as YYYY-MM-DD."}`,
     `{"subject", "TEXT", nil, false, "Commit subject line."}`,
     `{"is_merge", "INTEGER", nil, false, "1 for a merge commit, 0 otherwise."}`.
   - `history_commit_files` meaning `"Files touched by each collected commit; merge commits have no rows."`:
     `{"run_id", "INTEGER", nil, false, "The run the commit belongs to."}`,
     `{"commit_hash", "TEXT", nil, false, "Commit hash from history_commits."}`,
     `{"path", "TEXT", nil, false, "File path relative to the project root."}`.
   - `history_files` meaning `"Files tracked at collection, used to count only files that still exist."`:
     `{"run_id", "INTEGER", nil, false, "The run the files belong to."}`,
     `{"path", "TEXT", nil, false, "Tracked file path relative to the project root."}`.
2. Update `test/gamio/query/schema_test.exs`:
   - `@table_names` becomes the 20 names in schema order:
     `meta runs run_sources phase_results phase_counts source_toolchains edge_kinds groups group_edges units unit_attributes symbols edges unresolved coverage issues history_runs history_commits history_commit_files history_files`.
   - Rename the test to `tables/0 returns twenty tables in schema order with complete column metadata`; the flattened column count becomes `126` (109 after feature 005, plus 17 history columns).
   - Add assertions: `Schema.table("history_runs")["columns"] |> length() == 6`; `Schema.table("history_commits")["meaning"] == "Commits collected for a run, with mailmap author names and dates."`; `Schema.table("history_runs")["columns"] |> Enum.find(&(&1["name"] == "message")) |> Map.get("nullable") == true`.
3. Update `test/gamio/commands/describe_test.exs`:
   - In the plain describe test, `length(data["tables"]) == 20`; the analyses
     id list becomes the 16 sorted ids from Step 13 Do.2.
   - In `"describe --topic returns one section or one table"`, `length(tables["tables"]) == 20` and `length(analyses["analyses"]) == 16`; add a
     `topic: "table:history_runs"` call asserting
     `table["table"]["name"] == "history_runs"`.
   - In `"an unknown topic names the valid topics"` update the sorted table
     list in the expected message to:
     `coverage, edge_kinds, edges, group_edges, groups, history_commit_files, history_commits, history_files, history_runs, issues, meta, phase_counts, phase_results, run_sources, runs, source_toolchains, symbols, unit_attributes, units, unresolved`.
4. Update `test/golden/describe.json`:
   - Append these four table objects to the `"tables"` array after the
     `issues` object:

```json
      {
        "name": "history_runs",
        "meaning": "One history collection result per run; runs without history have no row.",
        "columns": [
          {"name": "run_id", "type": "INTEGER", "unit": null, "meaning": "The run the history belongs to.", "nullable": false},
          {"name": "status", "type": "TEXT", "unit": null, "meaning": "Phase status: ok, skipped or failed.", "nullable": false},
          {"name": "message", "type": "TEXT", "unit": null, "meaning": "Plain message for skipped or shallow history; null for an ordinary ok history.", "nullable": true},
          {"name": "shallow", "type": "INTEGER", "unit": null, "meaning": "1 when the repository was a shallow clone, 0 otherwise.", "nullable": false},
          {"name": "commit_count", "type": "INTEGER", "unit": "commits", "meaning": "Number of stored commits.", "nullable": false},
          {"name": "file_count", "type": "INTEGER", "unit": "files", "meaning": "Number of tracked files at collection.", "nullable": false}
        ]
      },
      {
        "name": "history_commits",
        "meaning": "Commits collected for a run, with mailmap author names and dates.",
        "columns": [
          {"name": "run_id", "type": "INTEGER", "unit": null, "meaning": "The run the commit belongs to.", "nullable": false},
          {"name": "commit_hash", "type": "TEXT", "unit": null, "meaning": "Full commit hash.", "nullable": false},
          {"name": "author_name", "type": "TEXT", "unit": null, "meaning": "Author name after git's mailmap.", "nullable": false},
          {"name": "authored_on", "type": "TEXT", "unit": null, "meaning": "Author date as YYYY-MM-DD.", "nullable": false},
          {"name": "subject", "type": "TEXT", "unit": null, "meaning": "Commit subject line.", "nullable": false},
          {"name": "is_merge", "type": "INTEGER", "unit": null, "meaning": "1 for a merge commit, 0 otherwise.", "nullable": false}
        ]
      },
      {
        "name": "history_commit_files",
        "meaning": "Files touched by each collected commit; merge commits have no rows.",
        "columns": [
          {"name": "run_id", "type": "INTEGER", "unit": null, "meaning": "The run the commit belongs to.", "nullable": false},
          {"name": "commit_hash", "type": "TEXT", "unit": null, "meaning": "Commit hash from history_commits.", "nullable": false},
          {"name": "path", "type": "TEXT", "unit": null, "meaning": "File path relative to the project root.", "nullable": false}
        ]
      },
      {
        "name": "history_files",
        "meaning": "Files tracked at collection, used to count only files that still exist.",
        "columns": [
          {"name": "run_id", "type": "INTEGER", "unit": null, "meaning": "The run the files belong to.", "nullable": false},
          {"name": "path", "type": "TEXT", "unit": null, "meaning": "Tracked file path relative to the project root.", "nullable": false}
        ]
      },
```

   - Insert these five analysis entries into the `"analyses"` array in sorted
     id order, after `data.ecto_graph` and before `hygiene.dead_candidates`:

```json
      {
        "id": "history.bug_clusters",
        "question": "Which files collect bug-fix commits and risk overlap?",
        "languages": ["*"],
        "parameters": [
          {"name": "since", "type": "string", "required": false, "default": null, "description": "Start date of the window as YYYY-MM-DD; default: 365 days before the newest commit."},
          {"name": "until", "type": "string", "required": false, "default": null, "description": "End date of the window as YYYY-MM-DD; default: the newest commit date."},
          {"name": "path", "type": "string", "required": false, "default": null, "description": "Relative path prefix limiting commits and files to that subtree."}
        ]
      },
      {
        "id": "history.bus_factor",
        "question": "How concentrated is authorship, and what risk does it show?",
        "languages": ["*"],
        "parameters": [
          {"name": "since", "type": "string", "required": false, "default": null, "description": "Start date of the window as YYYY-MM-DD; default: 365 days before the newest commit."},
          {"name": "until", "type": "string", "required": false, "default": null, "description": "End date of the window as YYYY-MM-DD; default: the newest commit date."},
          {"name": "path", "type": "string", "required": false, "default": null, "description": "Relative path prefix limiting commits and files to that subtree."}
        ]
      },
      {
        "id": "history.churn_hotspots",
        "question": "Which files changed most in the window?",
        "languages": ["*"],
        "parameters": [
          {"name": "since", "type": "string", "required": false, "default": null, "description": "Start date of the window as YYYY-MM-DD; default: 365 days before the newest commit."},
          {"name": "until", "type": "string", "required": false, "default": null, "description": "End date of the window as YYYY-MM-DD; default: the newest commit date."},
          {"name": "path", "type": "string", "required": false, "default": null, "description": "Relative path prefix limiting commits and files to that subtree."},
          {"name": "limit", "type": "integer", "required": false, "default": 10, "description": "Maximum number of findings to return (1 to 1000)."}
        ]
      },
      {
        "id": "history.firefighting",
        "question": "How many emergency or revert commits appear in the window?",
        "languages": ["*"],
        "parameters": [
          {"name": "since", "type": "string", "required": false, "default": null, "description": "Start date of the window as YYYY-MM-DD; default: 365 days before the newest commit."},
          {"name": "until", "type": "string", "required": false, "default": null, "description": "End date of the window as YYYY-MM-DD; default: the newest commit date."},
          {"name": "path", "type": "string", "required": false, "default": null, "description": "Relative path prefix limiting commits and files to that subtree."}
        ]
      },
      {
        "id": "history.momentum",
        "question": "How has commit activity changed over time?",
        "languages": ["*"],
        "parameters": [
          {"name": "since", "type": "string", "required": false, "default": null, "description": "Start date of the window as YYYY-MM-DD; default: 365 days before the newest commit."},
          {"name": "until", "type": "string", "required": false, "default": null, "description": "End date of the window as YYYY-MM-DD; default: the newest commit date."},
          {"name": "path", "type": "string", "required": false, "default": null, "description": "Relative path prefix limiting commits and files to that subtree."}
        ]
      },
```

5. Format every edited file.

**Red check:** before Do.1–Do.4, schema and describe tests fail on 16 tables,
11 analyses and the missing history table entries.
**Validate:** `mix test test/gamio/query/schema_test.exs test/gamio/commands/describe_test.exs && mix credo --strict`
**Expect:** exit 0, `0 failures`, and Credo's last line reads `found no issues.`
**If it fails:** a decoded golden mismatch names the first differing table or
analysis; copy the literal strings from Do.1 and Do.4 exactly. A column count
mismatch means one history table column tuple has the wrong arity.

### Step 15 — Format and lint all changed code

**Covers:** setup (quality gates)

**Files:**
- edit every file created or edited in Steps 1–14 — formatting and lint fixes only

**Do:**
1. Run `mix format` on the repository; it formats only the new and changed
   files because the rest is already formatted by the base.
2. Run `mix credo --strict`. Every earlier step already ran it, so it should
   report no issue. Fix any violation by editing code in the files created
   or edited in Steps 1–14. Do not add a `.credo.exs`, disable a check
   inline, delete a test or weaken an assertion. When a violation cannot be
   fixed under these rules, stop and report the violation text and file.
3. Run `mix test`; all tests must pass, including the help golden test,
   whose only change is the `collect` summary from Step 6.
4. Run `mix test --cover` and compare the `Total` line with the baseline
   recorded in §3; it must not be lower.

**Validate:** `mix compile --warnings-as-errors && mix format --check-formatted && mix test && mix credo --strict`
**Expect:** every command exits 0, `mix test` reports `0 failures`, Credo's last line reads `found no issues.`, and the coverage `Total` from Do.4 is not below the §3 baseline.
**If it fails:** a Credo complexity violation in `history.ex` is fixed by
extracting small private helpers while keeping every public function name,
signature, message and order; a Credo nesting violation in an analysis is
fixed by extracting the finding builder private function; never change test
assertions.

### Step 16 — Update architecture.md

**Covers:** docs

**Files:**
- edit `.opencode/docs/architecture.md`

**Do:**
Each edit below names the text to find by its first words, as features
002, 003, 004 and 005 left it. If one of them is not in the file, stop and
report the nearest lines; do not reword anything else.
1. Run `mix test` and note the test count `NNN`; run `mix test --cover` and
   note the `Total` percentage `NN.NN` and today's date `YYYY-MM-DD` for the
   substitutions below.
2. In §1's current-state table, replace
   `| Git history collection and analyses | not started |` with
   `| Git history collection and analyses | built |`.
3. In §1, replace the whole bullet that starts with `- Last reconciled:`
   (feature 005 left it on one line) with one line:
   `- Last reconciled: YYYY-MM-DD, after feature 006 (git history).`

4. In §3 under Facts store, replace the sentence
   `History tables are added by feature 006. Git history is language-neutral, so the core collects it itself, not an extractor.`
   with exactly:

```
History tables are built by feature 006: `history_runs`, `history_commits`, `history_commit_files` and `history_files`. Git history is language-neutral, so the core collects it itself, not an extractor.
```

5. In §3 under Domain, after the bullet that starts with
   ``- `Gamio.Analysis.Finding` and `Gamio.Analysis.Params` `` (feature 004
   wrote it; add after its last line), add:

```
- `Gamio.Analysis.History` — shared pure history rules under
  `lib/gamio/analysis/history.ex`: window resolution anchored at the newest
  commit, path matching, the noise rule, live-file filtering, churn and
  bug-fix counts, firefighting commits, author shares, squash-merge hint and
  the shared read-first finding. The five history analyses
  `Gamio.Analysis.HistoryChurnHotspots`, `HistoryBusFactor`,
  `HistoryBugClusters`, `HistoryMomentum` and `HistoryFirefighting` live
  under `lib/gamio/analysis/` and implement `Gamio.Analysis` (feature 006).
```

6. In §3 under Ports, replace the whole `Gamio.Ports.Git` bullet (three lines; it
   starts ``- `Gamio.Ports.Git` — implemented by `Gamio.Git.CLI`, which runs the `git` program``
   and ends `feature 006 reads history).`) with:

```
- `Gamio.Ports.Git` — implemented by `Gamio.Git.CLI`, which runs the `git` program
  with argument lists and an explicit working directory. Feature 001 reads
  HEAD and checks cleanliness with a 10-second timeout; feature 006 reads
  commits, touched files, tracked files and the shallow flag with a
  120-second timeout, stdout only, paths relative to the root and invalid
  UTF-8 replaced by U+FFFD. The clean check and every history read ignore
  the `.gamio` directory (pathspec `-- . ":(exclude).gamio"`). File:
  `lib/gamio/ports/git.ex`.
```

7. In §3's analysis catalog table, replace the single row
   `| Five history analyses (churn hotspots, bus factor, bug clusters, momentum, firefighting) | How has the project changed, and where is the risk in its history? | any | 006 |`
   with these five rows:

```
| `history.churn_hotspots` | Which files changed most in the window? | any | 006 |
| `history.bus_factor` | How concentrated is authorship, and what risk does it show? | any | 006 |
| `history.bug_clusters` | Which files collect bug-fix commits and risk overlap? | any | 006 |
| `history.momentum` | How has commit activity changed over time? | any | 006 |
| `history.firefighting` | How many emergency or revert commits appear in the window? | any | 006 |
```

8. In §4's table, replace the Git row rule cell with:
   `Runs git with argument lists, an explicit working directory, captured output and a timeout; the only place that runs git; reads HEAD, cleanliness, commits, touched files, tracked files and the shallow flag`.
9. In §6's command-surface table, in the `collect` row, replace the last
   cell `A run summary and the result of each phase` with:
   `A run summary, the result of each phase and the history phase status, message and counts`.
10. In §7, in the sentence that contains `mix test --cover`, ` on ` and a
    date (written as `NN.NN% on YYYY-MM-DD`), replace the percentage and
    the date with the `Total` percentage and date read in Do.1. Replace the
    number after `Today's suite: ` with `NNN`; keep the rest of that
    sentence, including feature 005's golden-file list, unchanged. In §2,
    replace the number after `Today the suite has ` with the same `NNN`.
11. In §8, replace the authors bullet sentence (it wraps across three
    lines)
    `History analyses keep author names as git records them, but findings and reports describe concentration risk to the project. No output ranks a person.`
    with:
    `History analyses keep author names resolved through git's mailmap, count every non-merge commit including automated authors, and describe concentration risk to the project. No output ranks a person.`
12. In §8, in the `Ownership and the write boundary` bullet, replace this
    exact sentence that feature 005 added (it may wrap across lines):
    `A version 1 store is upgraded to version 2 only by collect's write transaction; read-only commands reject version 1 until then.`
    with:
    `A version 1 or version 2 store is upgraded to version 3 only by collect's write transaction; read-only commands reject older versions until then.`

**Validate:** `grep -n "Git history collection and analyses | built" .opencode/docs/architecture.md && grep -n "Gamio.Analysis.History" .opencode/docs/architecture.md && grep -n "history.churn_hotspots" .opencode/docs/architecture.md && grep -n "resolved through git's mailmap" .opencode/docs/architecture.md && grep -n "upgraded to version 3 only by collect" .opencode/docs/architecture.md && grep -n "after feature 006" .opencode/docs/architecture.md && grep -n "120-second timeout" .opencode/docs/architecture.md && mix compile --warnings-as-errors && mix format --check-formatted && mix test && mix credo --strict`

**Expect:** every grep prints at least one line, every command exits 0, `mix test` reports `0 failures`, and Credo's last line reads `found no issues.` This is the last step of PR 4.
**If it fails:** stop and report the surrounding lines that differ; do not
reword architecture beyond the edits above.

## 5. Final validation

Run every check in order after the last step. All must pass. Paste the
summary line of each.

| # | Command | Expect |
| --- | --- | --- |
| 1 | `mix deps.get` | exit 0 |
| 2 | `mix compile --warnings-as-errors` | exit 0, no warnings |
| 3 | `mix format --check-formatted` | exit 0 |
| 4 | `mix credo --strict` | exit 0, last line `found no issues.` |
| 5 | `mix test` | exit 0, `0 failures` |
| 6 | `mix test --cover` | `Total` line at least the baseline recorded in §3 |
| 7 | `mix escript.build` | exit 0, `./gamio` exists |
| 8 | `./gamio __no_such_command__` | exit 1, one JSON document with `"ok":false` |
| 9 | `mix docs` | exit 0 |
| 10 | `grep -rn "to_atom" lib priv test/support` | no lines |
| 11 | `grep -rn "System.cmd\|Code.eval_string\|Mix.Shell.cmd" lib/gamio/analysis lib/gamio/domain lib/gamio/query lib/gamio/render` | no lines |
| 12 | `grep -rn "IO.puts\|IO.write" lib/gamio/commands lib/gamio/analysis lib/gamio/domain` | no lines |

Acceptance criteria. Each one must be proven by a check that passed. Same
mapping as the product doc §3, with the exact commands.

| AC | Proven by | Command | Expect |
| --- | --- | --- | --- |
| AC1 | `Gamio.Git.CLITest` "history/1 reads commits, mailmap authors, merge flags, files and shallow state"; `Gamio.Store.SQLite.WriterTest` "write_run stores history rows in the same transaction"; `Gamio.Commands.CollectTest` "collect stores history commits and touched files" | `mix test test/gamio/git/cli_test.exs test/gamio/store/sqlite/writer_test.exs test/gamio/commands/collect_test.exs` | exit 0 |
| AC2 | `Gamio.Commands.CollectTest` "collect in a non-git directory skips history and still stores the run" | `mix test test/gamio/commands/collect_test.exs` | exit 0 |
| AC3 | `Gamio.Commands.CollectTest` "collect in a shallow clone warns that history is incomplete" and "collect records a failed history phase and warns with its whole message"; `Gamio.Git.CLITest` "history/1 reports a shallow clone" | `mix test test/gamio/commands/collect_test.exs test/gamio/git/cli_test.exs` | exit 0 |
| AC4 | `Gamio.Analysis.HistoryChurnHotspotsTest` ranking, path and window tests; `Gamio.Commands.AnalyzeTest` "analyze runs a history analysis on a stored history run" (limit, total, truncated) | `mix test test/gamio/analysis/history_churn_hotspots_test.exs test/gamio/commands/analyze_test.exs` | exit 0 |
| AC5 | `Gamio.Analysis.HistoryBusFactorTest` share and short-window tests | `mix test test/gamio/analysis/history_bus_factor_test.exs` | exit 0 |
| AC6 | `Gamio.Analysis.HistoryBugClustersTest` bug-fix and risk-overlap tests | `mix test test/gamio/analysis/history_bug_clusters_test.exs` | exit 0 |
| AC7 | `Gamio.Analysis.HistoryMomentumTest` monthly and all-time date tests | `mix test test/gamio/analysis/history_momentum_test.exs` | exit 0 |
| AC8 | `Gamio.Analysis.HistoryFirefightingTest` unreliable and 15-example tests | `mix test test/gamio/analysis/history_firefighting_test.exs` | exit 0 |
| AC9 | `Gamio.Analysis.HistoryTest` "counts, firefighting, read_first, shares and squash hint follow the fixture"; first-finding (`read_first`) assertions in all five history analysis test files | `mix test test/gamio/analysis/history_test.exs test/gamio/analysis/history_churn_hotspots_test.exs test/gamio/analysis/history_bus_factor_test.exs test/gamio/analysis/history_bug_clusters_test.exs test/gamio/analysis/history_momentum_test.exs test/gamio/analysis/history_firefighting_test.exs` | exit 0 |
| AC10 | `Gamio.Analysis.HistoryBusFactorTest` "adds the pull-request caveat only when recent subjects end with a PR number" | `mix test test/gamio/analysis/history_bus_factor_test.exs` | exit 0 |
| AC11 | `Gamio.Analysis.CatalogTest` determinism test covering 16 analyses; `Gamio.Analysis.HistoryTest` determinism assertion | `mix test test/gamio/analysis/catalog_test.exs test/gamio/analysis/history_test.exs` | exit 0 |
| AC12 | `Gamio.Store.SQLite.ReaderTest` "query joins history commit files to unit file paths in the same run"; `Gamio.Git.CLITest` "history/1 run in a subdirectory keeps only that subtree, relative to it" | `mix test test/gamio/store/sqlite/reader_test.exs test/gamio/git/cli_test.exs` | exit 0 |
