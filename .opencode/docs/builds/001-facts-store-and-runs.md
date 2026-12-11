# Build: 001 — Facts store and runs

<!--
File name: .opencode/docs/builds/001-facts-store-and-runs.md, same NNN and name
as the product doc. Written by plan-feature after both interviews. Executed by
implement-feature, top to bottom, with no design decisions of its own. The
status of the feature lives in the product doc only.
-->

**Product doc:** `.opencode/docs/features/001-facts-store-and-runs.md`
**Planned:** 2026-12-11 at commit 940351e
**Steps:** 20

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
   dependency it does not list; a validation fails 3 times; a step asks for a
   human check.
10. A report gives: the step number, the instruction, what you found (file and
    line, or the command output), and the smallest change that would fix it.
    Then wait for the user.
11. Function bodies are the only thing you design. Keep them short, readable
    top to bottom, and in the style of the files in §2.2.

## 2. Context

### 2.1 Goal

Give agents a facts store where every collection is a new run that never
changes an earlier one: the facts-file reader, the versioned SQLite store, and
the `ingest`, `collect` and `runs` commands, so an agent can snapshot a
project and tell whether its facts are stale.

### 2.2 Read before step 1

- `lib/gamio/api.ex` — the `{:ok, result} | {:error, message}` contract, the
  dispatch clauses and the fallback clause; this is the nearest existing
  implementation you extend in steps 15–17.
- `lib/gamio/interface/cli.ex` — argument splitting, the one-JSON-document
  rule, the only `System.halt/1`; you extend it in steps 14 and 18.
- `test/gamio/api_test.exs` and `test/gamio/interface/cli_test.exs` — the test
  style: assert on `Jason.decode!/1` of the returned JSON, one describe per
  function, no third-party assertion library.
- `test/golden/cli_unknown_command.json` — golden files are compared after
  decoding.
- `mix.exs` — escript options, dependencies, the Elixir pin; edited in steps
  2 and 18.
- `deps/exqlite/lib/exqlite/sqlite3.ex` — the exact store API: `open/2` with
  `mode: :readonly` or the default `[:readwrite, :create]`; `execute/2`
  returns `:ok` or `{:error, reason}`; `prepare/2`, `bind/2`, `step/2`,
  `fetch_all/2`, `release/2`, `close/1`, `last_insert_rowid/1`. `bind/2`
  converts `true`/`false` to the text `"true"`/`"false"` — never bind a
  boolean; bind 1/0. `bind/2` raises `ArgumentError` when the argument count
  does not match the placeholders.
- `.github/workflows/ci.yml` — the step style you extend in step 19.
- `.opencode/docs/architecture.md` — the commands, rules and contracts quoted
  in §2.4.
- `.opencode/docs/facts-format.md` — the file format and reading rules this
  build implements and, in step 1, finalises.

### 2.3 Commands

| Purpose | Command | Pass |
| --- | --- | --- |
| Run one test file | `mix test {{path}}` | exit 0, all tests in the file pass |
| Run all tests | `mix test` | exit 0, `0 failures` in the summary |
| Lint | `mix credo --strict` | exit 0, no issues |
| Format check | `mix format --check-formatted` | exit 0 |
| Compile | `mix compile --warnings-as-errors` | exit 0 |
| Build escript | `mix escript.build` | exit 0, `./gamio` exists |
| Docs | `mix docs` | exit 0, `doc/index.html` exists |
| Coverage | `mix test --cover` | exit 1 is expected below 90%; read the `Total` line |

### 2.4 Conventions

1. **Dependencies point inward.** The command modules depend on the `Gamio.FactStore` and `Gamio.Git` behaviours, never on `Gamio.Store.SQLite` or `Gamio.Git.CLI`. `Gamio.API` is the only place that names the concrete adapters. Adapters declare `@behaviour` and mark callbacks `@impl true`.
2. **No atom from input.** Option keys are strings in a map; nothing built from argv, file content or database values becomes an atom. Atoms in parsed records exist because literals in `Gamio.Facts` name them.
3. **Read-only by default.** The store reader opens with `mode: :readonly`; only `write_run` writes.
4. **One JSON document.** Success is `{"ok": true, "data": ...}` optionally with a top-level `"warnings"` key when the list is non-empty; failure is `{"ok": false, "error": ...}`. Exit status 0/1. Nothing else on stdout.
5. **Failures are values.** Branch with `with` and pattern matching, never `try`/`rescue`. `raise` only for programmer errors. At the API boundary the reason is a plain string.
6. **Jason is called in exactly three modules:** `Gamio.Facts` (decoding), `Gamio.Store.SQLite.Writer` (encoding `unit_attributes` JSON rows) and `Gamio.Interface.CLI` (encoding the output document). Tests may call `Jason.decode!/1`.
7. **`File` and `System.cmd` live only in:** `lib/gamio/extract/`, `lib/gamio/store/sqlite/`, `lib/gamio/git/`, `lib/gamio/facts/reader.ex` and `lib/gamio/interface/`. `Gamio.API` and the command modules call none of them (`Path` is fine everywhere). Test files may use `File` freely.
8. **Elixir ~> 1.17.** No function or option newer than Elixir 1.17; the suite must pass on all four CI rows.
9. **Exqlite is referenced only inside `lib/gamio/store/sqlite/`.** Production code nowhere else. Test files under `test/gamio/store/` may call `Exqlite.Sqlite3` directly to assert stored rows.
10. **`System.halt/1` only in `main/1`**; the escript's stdout carries only the JSON document (extractor and git output are captured).
11. **Documentation.** Every module has `@moduledoc` (or `@moduledoc false`); every public function has `@doc` and `@spec`. Atoms are lower-case.
12. **Tests mirror `lib/`**, grouped in `describe "name/arity"`. Fixture projects and repositories are generated by the test run; no binary database is committed. Golden JSON is compared after decoding. Tests that change `PATH`, the current directory or shared directories are `async: false`; all tests in this build except pure ones are `async: false`.
13. **Booleans in the store are 1/0.** The writer converts; the columns carry `CHECK (... IN (0, 1))`.
14. **Short commit-worthy steps.** Change only the listed files; a step is one commit and the pull requests are the marked groups.

### 2.5 Message catalog

Every string below is the exact text; a step that uses one references its id.

Reader (`Gamio.Facts.parse/1`):
- R1 `facts file line N: the first record must be a header.`
- R2 `facts file line N: expected a JSON object with a string "record" key.`
- R3 `facts file line N: only the first record may be a header.`
- R4 `facts file line N: unknown schema_version V; this Gamio reads schema_version 1.` (`V` is the decoded value as JSON text, e.g. `2`)
- R5 `facts file line N: record "T" is missing the required field "F".`
- R6 `facts file line N: T.F must be X.` with `X` one of: `a string`, `an integer`, `a boolean`, `an object`, `a string or null`, `an integer or null`, `a boolean or null`, `an object or null`, `"ok", "failed" or "skipped"`, `an object whose values are strings`, `an object whose values are integers`, `an object with a string name and an integer or null arity, or null`
- R7 `facts file line N: T.F refers to W "name" that the file does not define.` with `W` one of `unit`, `group`
- R8 `facts file line N: edge uses kind "K" that no edge_kind record declares.`
- R9 `facts file line N: duplicate T; the first is on line M.`
- R10 `facts file line N: invalid JSON.`
- W1 `ignored C record(s) of unknown type "T".` (per type, sorted by type)
- W2 `ignored unknown field "T.F" (C records).` (per field, sorted)

Git (`Gamio.Git.CLI`):
- G1 `git is not installed.`
- G2 `The root ROOT does not exist.`
- G3 `The root ROOT is not a git repository.`
- G4 `The root ROOT has no commit yet.`
- G5 `The root ROOT has uncommitted changes: P1, P2 (and C more).` (paths sorted; at most 10 shown; the trailing clause appears only when more than 10)
- G6 `timed out after 10 seconds.` (returned by `head/1` as a reason)

Extractors (`Gamio.Extract`, `Gamio.Extract.Runner`):
- X1 `No supported language found in ROOT: looked for mix.exs (elixir) and go.mod (go).`
- X2 `No extractor for LANG: gamio-extract-LANG was not found on PATH.`
- X3 `The extractor for "LANG" (EXE) exited with status S: OUTPUT` (`OUTPUT` is the captured output, trimmed, capped at 2000 characters, followed by ` ... (truncated)` when longer)
- X4 `The extractor for "LANG" (EXE) timed out after SECONDS seconds.`
- X5 `Option --language needs a lower-case language id, got "VALUE".`

Options and commands:
- O1 `Unknown option --NAME for command "COMMAND".`
- O2 `Option --NAME needs a value.`
- O3a `Command "COMMAND" takes no arguments.`
- O3b `Command "ingest" takes one argument: the facts file.`
- O4 `Option --limit needs a positive integer.`
- O5 `Unknown option --cwd.`
- O6 `Unsupported option ELEMENT; use --name value.`
- O7 `Unknown option ELEMENT.`
- A1 `The working directory is missing from the options.`
- P1 `Cannot ingest the facts file: PHASES` and P2 `Cannot collect: PHASES`, where `PHASES` joins `phase "NAME" failed` or `phase "NAME" failed: MESSAGE` with `; ` in file order

Store:
- S1 `No store at PATH. Run gamio collect first.`
- S2 `The file at PATH is not a Gamio store.`
- S3 `The store at PATH uses schema version N, newer than this Gamio supports (1).`
- S4 `Cannot open the store at PATH: REASON.`
- S5 `Cannot store the run: REASON.`

Other:
- F1 `Cannot read PATH: REASON.` (from `:file.format_error/1`)
- N1 `Cannot load exqlite: the running program is not an escript.`
- N2 `Cannot load exqlite: the escript has no archive section.`
- N3 `Cannot load exqlite: the escript archive holds no exqlite/ entries.`
- N4 `Cannot load exqlite: extraction failed: REASON.`
- N5 `Cannot load exqlite: cannot point the code path at EBIN.`
- N6 `Cannot load exqlite: the extracted library is missing at PRIV.`
- W3 `could not read HEAD in ROOT: REASON.` (the `runs` warning, one per distinct root in order of appearance)

## 3. Preconditions

Check these before step 1. If one fails, stop and report. Do not fix it.

| Check | Command | Expect |
| --- | --- | --- |
| Clean working tree | `git status --short` | empty output (if not, ask the user whether to continue) |
| Base is green | `mix test` | exit 0, `0 failures` (baseline: 6 tests) |
| Elixir | `elixir --version` | an Elixir 1.17+ version |
| git | `git --version` | exit 0, a version line |
| Dependencies | `mix deps.get` | exit 0 |

## 4. Steps

The steps build five pull requests, in order; each group must stay as one
review unit. The executor runs the steps and does not commit; the maintainer
opens one pull request per group. The feature is larger than the 300-line
rule, which is allowed because most of each group is tests, fixtures and
scaffolding (design rule 14).

In every step with a **Red check**: write the test file(s) first (executor
rule 4), run the red check, and only then write the code the step describes.
The red state is any failure of the new tests — the module does not exist
yet, or the command is not registered yet.

**Pull request 1 — the facts reader** (steps 1–5).
**Pull request 2 — the store** (steps 6–9).
**Pull request 3 — git and extractors** (steps 10–12).
**Pull request 4 — the commands** (steps 13–17).
**Pull request 5 — escript, CI and docs** (steps 18–20).

### Step 1 — Finalise the facts reading rules

**Covers:** setup
**Files:**
- edit `.opencode/docs/facts-format.md`

**Do:**
1. Replace the line `- Schema version: **1** (draft; feature 001 builds the reader, feature 002\n  builds the first writer, the Elixir extractor).` with `- Schema version: **1** (final: feature 001 built the reader, feature 002 builds the first writer, the Elixir extractor).`
2. Replace the whole `## 3. Reading rules (what the core does)` bullet list with:

```
- A file whose `header.schema_version` the core does not know is rejected
  whole, with a message naming the version.
- A record type the core does not know, or a field it does not know, is
  ignored and reported as a warning; this keeps newer extractors usable by
  older cores within one schema version.
- Every field listed in section 2 is required; a field whose type allows
  `null` may hold `null` but must be present.
- A record that misses a required field, holds a field of the wrong type, or
  references a unit or group the file does not define, fails ingestion of the
  whole file with a message naming the line number. Nothing from that file is
  stored.
- The first non-blank line must be the `header` record, and only the first;
  a `phase.status` outside `ok`, `failed` or `skipped` fails the whole file.
- A record whose natural key (the key named in section 2) repeats an earlier
  record of the same type, and an `edge` whose `kind` no `edge_kind` record
  declares, fail ingestion of the whole file with a message naming the line
  number.
- Blank lines are skipped; line numbers in messages always refer to the
  original file. Records may appear in any order; the core stores them in the
  type order of section 2.
- Strings stay strings. The core never turns a value from this file into an
  atom (design rule 11).
```

**Validate:** `grep -n "final: feature 001 built the reader" .opencode/docs/facts-format.md && grep -n "A record whose natural key" .opencode/docs/facts-format.md`
**Expect:** both lines print.
**If it fails:** check the replacement text matches exactly, including the line wraps.

### Step 2 — Test helpers: sandbox and support path

**Covers:** setup
**Files:**
- edit `mix.exs` — add `elixirc_paths` to `project/0` and the private function
- create `test/support/sandbox.ex`
- create `test/support/sandbox_test.exs`

**Do:**
1. In `mix.exs`, add `elixirc_paths: elixirc_paths(Mix.env()),` to the `project/0` list (after `deps: deps(),`) and add:

```elixir
  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]
```

2. Create `test/support/sandbox.ex`:

```elixir
defmodule Gamio.Test.Sandbox do
  @moduledoc """
  Test helpers that generate temporary directories and git repositories.

  Generated directories live under the system temp directory and are removed
  by each test's `on_exit`.
  """

  @spec tmp_dir() :: String.t()
  def tmp_dir do
    path = Path.join(System.tmp_dir!(), "gamio-test-#{System.unique_integer([:positive, :monotonic])}")
    File.mkdir_p!(path)
    path
  end

  @spec git_repo() :: String.t()
  def git_repo do
    dir = tmp_dir()
    {_out, 0} = System.cmd("git", ["init", "-q"], cd: dir)
    commit(dir, "initial")
    dir
  end

  @spec git_repo_without_commit() :: String.t()
  def git_repo_without_commit do
    dir = tmp_dir()
    {_out, 0} = System.cmd("git", ["init", "-q"], cd: dir)
    dir
  end

  @spec commit(String.t()) :: :ok
  def commit(dir) do
    commit(dir, "second")
  end

  defp commit(dir, message) do
    {_out, 0} =
      System.cmd(
        "git",
        ["-c", "user.email=test@example.com", "-c", "user.name=Test", "commit", "-q", "--allow-empty", "-m", message],
        cd: dir
      )

    :ok
  end

  @spec path_with_git() :: String.t()
  def path_with_git do
    Path.dirname(System.find_executable("git"))
  end

  @spec write_executable(String.t(), String.t(), String.t()) :: String.t()
  def write_executable(dir, name, body) do
    path = Path.join(dir, name)
    File.write!(path, body)
    File.chmod!(path, 0o755)
    path
  end

  @spec fixture(String.t()) :: String.t()
  def fixture(name), do: Path.expand("test/fixtures/facts/#{name}")
end
```

3. Create `test/support/sandbox_test.exs` (plain `use ExUnit.Case`, no `async`):

```elixir
defmodule Gamio.Test.SandboxTest do
  use ExUnit.Case

  alias Gamio.Test.Sandbox

  test "tmp_dir/0 returns a fresh directory that exists" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)

    assert File.dir?(dir)
  end

  test "git_repo/0 returns a repository with one clean commit" do
    dir = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(dir) end)

    {out, 0} = System.cmd("git", ["rev-parse", "HEAD"], cd: dir)
    refute String.trim(out) == ""
    {out, 0} = System.cmd("git", ["status", "--porcelain"], cd: dir)
    assert out == ""
  end
end
```

**Red check:** run `mix test test/support/sandbox_test.exs` after writing the tests and before the module — it fails with `module Gamio.Test.Sandbox is not loaded`.
**Validate:** `mix test test/support/sandbox_test.exs`
**Expect:** exit 0, `2 tests, 0 failures`.
**If it fails:** confirm `elixirc_paths` is set and the `System.cmd` calls return `{output, status}` tuples matched as written.

### Step 3 — Facts file fixtures

**Covers:** AC1, AC3, AC4, AC5
**Files:**
- create `test/fixtures/facts/valid_v1.jsonl`
- create `test/fixtures/facts/unknown_version.jsonl`
- create `test/fixtures/facts/missing_field.jsonl`
- create `test/fixtures/facts/dangling_reference.jsonl`
- create `test/fixtures/facts/failed_phase.jsonl`
- create `test/fixtures/facts/unknown_record_and_field.jsonl`
- create `test/fixtures/facts/duplicate_unit.jsonl`
- create `test/fixtures/facts/undeclared_edge_kind.jsonl`

**Do:** create each file with exactly the lines below (one JSON object per line, `\n` endings). Line numbers matter for the assertions.

`valid_v1.jsonl`:
```
{"record":"header","schema_version":1,"language":"elixir","extractor":"gamio-extract-elixir","extractor_version":"0.1.0","toolchain":{"elixir":"1.17.3","otp":"27"},"root":"/tmp/gamio-fixture-root","created_at":"2026-12-11T10:00:00Z"}
{"record":"phase","name":"source","status":"ok","message":null,"counts":{"unit":2,"symbol":3}}
{"record":"phase","name":"beam","status":"skipped","message":"no compiled files","counts":{}}
{"record":"edge_kind","name":"remote_call","compile_time":false,"meaning":"a call to another module"}
{"record":"edge_kind","name":"import","compile_time":true,"meaning":"an imported module"}
{"record":"group","name":"my_app","kind":"otp_app","path":".","external":false}
{"record":"group_edge","from":"my_app","to":"my_app","kind":"in_umbrella"}
{"record":"unit","name":"MyApp.Accounts","kind":"module","group":"my_app","file":"lib/my_app/accounts.ex","line":1,"loc":20,"documented":true,"attributes":{"struct":true,"behaviours":["GenServer"]}}
{"record":"unit","name":"MyApp.Repo","kind":"module","group":"my_app","file":"lib/my_app/repo.ex","line":1,"loc":5,"documented":false,"attributes":{}}
{"record":"symbol","unit":"MyApp.Accounts","name":"create_user","arity":1,"kind":"def","public":true,"file":"lib/my_app/accounts.ex","line_start":5,"line_end":10,"loc":6,"complexity":3,"documented":true,"specced":false}
{"record":"symbol","unit":"MyApp.Accounts","name":"validate","arity":2,"kind":"defp","public":false,"file":"lib/my_app/accounts.ex","line_start":12,"line_end":16,"loc":5,"complexity":2,"documented":false,"specced":null}
{"record":"symbol","unit":"MyApp.Repo","name":"insert","arity":2,"kind":"def","public":true,"file":"lib/my_app/repo.ex","line_start":2,"line_end":4,"loc":3,"complexity":1,"documented":false,"specced":false}
{"record":"edge","kind":"remote_call","from_unit":"MyApp.Accounts","from_symbol":{"name":"create_user","arity":1},"to_unit":"MyApp.Repo","to_symbol":{"name":"insert","arity":2},"file":"lib/my_app/accounts.ex","line":7}
{"record":"edge","kind":"import","from_unit":"MyApp.Accounts","from_symbol":null,"to_unit":"MyApp.Repo","to_symbol":null,"file":"lib/my_app/accounts.ex","line":2}
{"record":"unresolved","phase":"source","ref":"NotACode.Thing","reason":"module not found","file":"lib/my_app/accounts.ex","line":8}
```

`unknown_version.jsonl`:
```
{"record":"header","schema_version":2,"language":"elixir","extractor":"gamio-extract-elixir","extractor_version":"0.1.0","toolchain":{"elixir":"1.17.3","otp":"27"},"root":"/tmp/gamio-fixture-root","created_at":"2026-12-11T10:00:00Z"}
```

`missing_field.jsonl`:
```
{"record":"header","schema_version":1,"language":"elixir","extractor":"gamio-extract-elixir","extractor_version":"0.1.0","toolchain":{"elixir":"1.17.3","otp":"27"},"root":"/tmp/gamio-fixture-root","created_at":"2026-12-11T10:00:00Z"}
{"record":"unit","name":"MyApp.Accounts","group":"my_app","file":null,"line":null,"loc":1,"documented":false,"attributes":{}}
```

`dangling_reference.jsonl`:
```
{"record":"header","schema_version":1,"language":"elixir","extractor":"gamio-extract-elixir","extractor_version":"0.1.0","toolchain":{"elixir":"1.17.3","otp":"27"},"root":"/tmp/gamio-fixture-root","created_at":"2026-12-11T10:00:00Z"}
{"record":"symbol","unit":"Missing.Module","name":"x","arity":0,"kind":"def","public":true,"file":"a.ex","line_start":1,"line_end":1,"loc":1,"complexity":1,"documented":false,"specced":false}
```

`failed_phase.jsonl`:
```
{"record":"header","schema_version":1,"language":"elixir","extractor":"gamio-extract-elixir","extractor_version":"0.1.0","toolchain":{"elixir":"1.17.3","otp":"27"},"root":"/tmp/gamio-fixture-root","created_at":"2026-12-11T10:00:00Z"}
{"record":"phase","name":"beam","status":"failed","message":"compiled files are missing","counts":{}}
```

`unknown_record_and_field.jsonl`:
```
{"record":"header","schema_version":1,"language":"elixir","extractor":"gamio-extract-elixir","extractor_version":"0.1.0","toolchain":{"elixir":"1.17.3","otp":"27"},"root":"/tmp/gamio-fixture-root","created_at":"2026-12-11T10:00:00Z"}
{"record":"coverage","file":"a.ex","covered":1}
{"record":"group","name":"my_app","kind":"otp_app","path":".","external":false}
{"record":"unit","name":"MyApp.Repo","kind":"module","group":"my_app","file":"lib/my_app/repo.ex","line":1,"loc":5,"documented":false,"attributes":{},"arity_hint":0}
```

`duplicate_unit.jsonl`:
```
{"record":"header","schema_version":1,"language":"elixir","extractor":"gamio-extract-elixir","extractor_version":"0.1.0","toolchain":{"elixir":"1.17.3","otp":"27"},"root":"/tmp/gamio-fixture-root","created_at":"2026-12-11T10:00:00Z"}
{"record":"group","name":"my_app","kind":"otp_app","path":".","external":false}
{"record":"unit","name":"MyApp.Repo","kind":"module","group":"my_app","file":"lib/my_app/repo.ex","line":1,"loc":5,"documented":false,"attributes":{}}
{"record":"unit","name":"MyApp.Repo","kind":"module","group":"my_app","file":"lib/my_app/repo.ex","line":1,"loc":5,"documented":false,"attributes":{}}
```

`undeclared_edge_kind.jsonl`:
```
{"record":"header","schema_version":1,"language":"elixir","extractor":"gamio-extract-elixir","extractor_version":"0.1.0","toolchain":{"elixir":"1.17.3","otp":"27"},"root":"/tmp/gamio-fixture-root","created_at":"2026-12-11T10:00:00Z"}
{"record":"group","name":"my_app","kind":"otp_app","path":".","external":false}
{"record":"unit","name":"MyApp.Repo","kind":"module","group":"my_app","file":"lib/my_app/repo.ex","line":1,"loc":5,"documented":false,"attributes":{}}
{"record":"edge","kind":"unknown_kind","from_unit":"MyApp.Repo","from_symbol":null,"to_unit":"MyApp.Repo","to_symbol":null,"file":"lib/my_app/repo.ex","line":1}
```

**Validate:** `ls test/fixtures/facts/ | wc -l | tr -d ' '`
**Expect:** prints `8`.
**If it fails:** one file is missing or misplaced; check the names exactly.

### Step 4 — The facts reader

**Covers:** AC1, AC3, AC5
**Files:**
- create `lib/gamio/facts.ex`
- create `test/gamio/facts_test.exs`

**Do:**
1. Create `lib/gamio/facts.ex` with the module `Gamio.Facts`, `@moduledoc` explaining it decodes and validates facts-file lines into records and never reads a file, and:

```elixir
@type header :: %{
        schema_version: 1,
        language: String.t(),
        extractor: String.t(),
        extractor_version: String.t(),
        toolchain: %{String.t() => String.t()},
        root: String.t(),
        created_at: String.t()
      }
@type file :: %{
        header: header(),
        phases: [map()],
        edge_kinds: [map()],
        groups: [map()],
        group_edges: [map()],
        units: [map()],
        symbols: [map()],
        edges: [map()],
        unresolved: [map()],
        counts: %{String.t() => non_neg_integer()},
        warnings: [String.t()]
      }
@spec parse([String.t()]) :: {:ok, file()} | {:error, String.t()}
def parse(lines)
```

2. Implement `parse/1` with exactly this behavior:
   - Walk the lines with their 1-based position. Skip lines whose `String.trim/1` is `""`; numbering always refers to the original file.
   - The first non-blank line: decode with `Jason.decode/1` (R10 on error); the result must be a map with a `"record"` string (R2); the type must be `"header"` (R1). Validate the header fields.
   - Every later non-blank line: decode (R10); must be a map with a `"record"` string (R2). A type of `"header"` is R3. An unknown type is dropped and counted for W1. A known type is validated: every field of the table below must be present (R5) with the given type (R6); unknown fields are dropped and counted for W2 as `"type.field"`; `from_symbol`/`to_symbol` objects check `name` (string, present) and `arity` (integer or null, present), and warn W2 as `"edge.from_symbol.X"` / `"edge.to_symbol.X"` for other keys.
   - Field tables (required unless the type says `or null`):
     - `header`: `schema_version` integer (must equal 1 → R4 with the decoded value printed as JSON text), `language` string, `extractor` string, `extractor_version` string, `toolchain` object whose values are strings, `root` string, `created_at` string.
     - `phase`: `name` string, `status` string one of `"ok"`, `"failed"`, `"skipped"`, `message` string or null, `counts` object whose values are integers.
     - `edge_kind`: `name` string, `compile_time` boolean, `meaning` string.
     - `group`: `name` string, `kind` string, `path` string, `external` boolean.
     - `group_edge`: `from` string, `to` string, `kind` string.
     - `unit`: `name` string, `kind` string, `group` string, `file` string or null, `line` integer or null, `loc` integer, `documented` boolean, `attributes` object (values are any JSON and are not validated further).
     - `symbol`: `unit` string, `name` string, `arity` integer or null, `kind` string, `public` boolean, `file` string, `line_start` integer, `line_end` integer, `loc` integer, `complexity` integer or null, `documented` boolean, `specced` boolean or null.
     - `edge`: `kind` string, `from_unit` string, `from_symbol` object or null, `to_unit` string, `to_symbol` object or null, `file` string, `line` integer or null.
     - `unresolved`: `phase` string, `ref` string, `reason` string, `file` string or null, `line` integer or null.
   - Parsed records keep atom keys (literals only) and their decoded values; `attributes`, `toolchain`, `counts` and the symbol objects keep string keys. Field values are never turned into atoms.
   - After all lines: reference checks with R7 — `symbol.unit` (unit), `unit.group` (group), `group_edge.from` and `group_edge.to` (group), `edge.from_unit` and `edge.to_unit` (unit) must name a record of the same type defined anywhere in the file; `edge.kind` must be declared by an `edge_kind` (R8). The line number is the record's own line.
   - After all lines: duplicate natural keys with R9, per type, keyed as: `phase` by `name`; `edge_kind` by `name`; `group` by `name`; `group_edge` by `{from, to, kind}`; `unit` by `name`; `symbol` by `{unit, name, arity, kind}`; `edge` by `{kind, from_unit, from_symbol, to_unit, to_symbol, file}` where a null symbol is `:none` and a present one is `{name, arity}`; `unresolved` by `{phase, file, line, ref}`. The first line number of each key is kept; the second occurrence is R9.
   - On any rejection, return `{:error, message}` and validate nothing further — exactly one message.
   - On success, return `{:ok, file}` with the records in the type order `phases`, `edge_kinds`, `groups`, `group_edges`, `units`, `symbols`, `edges`, `unresolved`, each in file order; `counts` with all eight keys (0 when absent); `warnings` sorted alphabetically, W1 grouped by type and W2 grouped by field.

3. Create `test/gamio/facts_test.exs` (`use ExUnit.Case, async: true`), `alias Gamio.Facts`, a private helper `parse_fixture(name)` that reads `Gamio.Test.Sandbox.fixture(name)` with `File.read!`, splits on `"\n"` and calls `Facts.parse/1`, and a private helper `header_line(version)` that returns `~s({"record":"header","schema_version":#{version},"language":"elixir","extractor":"e","extractor_version":"1","toolchain":{},"root":"/r","created_at":"2026-12-11T10:00:00Z"})` — `valid_header_line()` is `header_line(1)` and `bad_version_header_line()` is `header_line(9)`. These tests:
   - `"parse/1 returns the header, records and counts for a valid file"` — `{:ok, file}` from `valid_v1.jsonl`; `file.header.language == "elixir"`; `length(file.phases) == 2`; `length(file.units) == 2`; `length(file.symbols) == 3`; `length(file.edges) == 2`; `file.counts == %{"phase" => 2, "edge_kind" => 2, "group" => 1, "group_edge" => 1, "unit" => 2, "symbol" => 3, "edge" => 2, "unresolved" => 1}`; `file.warnings == []`.
   - `"parse/1 rejects an unknown schema_version naming the version"` — `{:error, ~s(facts file line 1: unknown schema_version 2; this Gamio reads schema_version 1.)}` from `unknown_version.jsonl`.
   - `"parse/1 rejects a record missing a required field naming the line"` — `{:error, ~s(facts file line 2: record "unit" is missing the required field "kind".)}` from `missing_field.jsonl`.
   - `"parse/1 rejects a reference to an undefined unit naming the line"` — `{:error, ~s(facts file line 2: symbol.unit refers to unit "Missing.Module" that the file does not define.)}` from `dangling_reference.jsonl`.
   - `"parse/1 rejects a duplicate natural key naming both lines"` — `{:error, ~s(facts file line 4: duplicate unit; the first is on line 3.)}` from `duplicate_unit.jsonl`.
   - `"parse/1 rejects an edge kind that no edge_kind record declares"` — `{:error, ~s(facts file line 4: edge uses kind "unknown_kind" that no edge_kind record declares.)}` from `undeclared_edge_kind.jsonl`.
   - `"parse/1 rejects a line that is not a JSON object"` — `Facts.parse([valid_header_line(), "not json"])` → `{:error, ~s(facts file line 2: invalid JSON.)}`.
   - `"parse/1 rejects a header after the first record"` — a two-element list whose first element is the valid header line and whose second element is the same header line → `{:error, ~s(facts file line 2: only the first record may be a header.)}`.
   - `"parse/1 warns about unknown record types and unknown fields"` — from `unknown_record_and_field.jsonl`: `{:ok, file}` with `file.warnings == [~s(ignored 1 record(s) of unknown type "coverage".), ~s(ignored unknown field "unit.arity_hint" (1 records).)]`, `file.counts["unit"] == 1`, and `file.units == [%{name: "MyApp.Repo", kind: "module", group: "my_app", file: "lib/my_app/repo.ex", line: 1, loc: 5, documented: false, attributes: %{}}]`.
   - `"parse/1 skips blank lines and numbers correctly"` — `Facts.parse(["", valid_header_line()])` → `{:ok, file}`; and `Facts.parse(["", bad_version_header_line()])` → `{:error, ~s(facts file line 2: unknown schema_version 9; this Gamio reads schema_version 1.)}` where the two helper lines are the fixture header with `schema_version` 1 and 9.
   - `"parse/1 rejects a phase status outside ok, failed and skipped"` — a header plus `{"record":"phase","name":"p","status":"weird","message":null,"counts":{}}` → `{:error, ~s(facts file line 2: phase.status must be "ok", "failed" or "skipped".)}`.
   - `"parse/1 rejects a field of the wrong type naming the line"` — a header plus a unit whose `loc` is `"many"` → `{:error, ~s(facts file line 2: unit.loc must be an integer.)}`.

**Red check:** run `mix test test/gamio/facts_test.exs` after writing the tests and before the module — they fail with `module Gamio.Facts is not loaded`.
**Validate:** `mix test test/gamio/facts_test.exs`
**Expect:** exit 0, `12 tests, 0 failures`.
**If it fails:** compare the exact strings in the catalog; a message mismatch is usually a quote or word difference — the strings are the contract, fix the module, not the test.

### Step 5 — The facts file reader

**Covers:** AC1 (the reading half)
**Files:**
- create `lib/gamio/facts/reader.ex`
- create `test/gamio/facts/reader_test.exs`

**Do:**
1. Create `lib/gamio/facts/reader.ex` with the module `Gamio.Facts.Reader` and:

```elixir
@spec read(String.t()) :: {:ok, [String.t()]} | {:error, String.t()}
def read(path)
```

   Behavior: `File.read(path)`; `{:ok, content}` → `{:ok, String.split(content, "\n")}` (blank lines kept, so numbering stays exact); `{:error, reason}` → `{:error, F1}` with `PATH = path` and `REASON = :file.format_error(reason)`.
2. Create `test/gamio/facts/reader_test.exs` (`use ExUnit.Case, async: true`), `alias Gamio.Facts.Reader`:
   - `"read/1 returns the lines of a file"` — write a two-line file into a `Gamio.Test.Sandbox.tmp_dir()` (clean up with `on_exit`), assert `{:ok, ["a", "b"]}` for content `"a\nb\n"`.
   - `"read/1 returns an error naming the path when the file does not exist"` — `{:error, message} = Reader.read("/definitely/not/here.jsonl")`; `assert message =~ "/definitely/not/here.jsonl"`; `assert message =~ "no such file or directory"`.

**Red check:** run `mix test test/gamio/facts/reader_test.exs` before the module — it fails with `module Gamio.Facts.Reader is not loaded`.
**Validate:** `mix test test/gamio/facts/reader_test.exs`
**Expect:** exit 0, `2 tests, 0 failures`.
**If it fails:** confirm `String.split(content, "\n")` keeps the trailing empty line (no trimming).

### Step 6 — The store port and the context

**Covers:** setup
**Files:**
- create `lib/gamio/ports/fact_store.ex`
- create `lib/gamio/context.ex`
- create `test/gamio/context_test.exs`

**Do:**
1. Create `lib/gamio/ports/fact_store.ex` with the module `Gamio.FactStore`, `@moduledoc` "The behaviour every fact store implements; the SQLite store implements it today." and:

```elixir
@type run_attrs :: %{
        root: String.t(),
        git_sha: String.t(),
        started_at: String.t(),
        finished_at: String.t()
      }
@callback write_run(Gamio.Context.t(), run_attrs(), [Gamio.Facts.file()]) ::
            {:ok, %{run_id: pos_integer()}} | {:error, String.t()}
@callback list_runs(Gamio.Context.t(), pos_integer()) ::
            {:ok, %{runs: [map()], total: non_neg_integer()}} | {:error, String.t()}
```

2. Create `lib/gamio/context.ex` with the module `Gamio.Context`, `@moduledoc` "The explicit context threaded through every call: the database path and the port implementations, resolved once at the API edge. It is never read from the application environment." and:

```elixir
defstruct [:db_path, :store, :git]

@type t :: %__MODULE__{db_path: String.t(), store: module(), git: module()}

@spec new(String.t(), module(), module()) :: t()
def new(db_path, store, git), do: %__MODULE__{db_path: db_path, store: store, git: git}
```

3. Create `test/gamio/context_test.exs` (`use ExUnit.Case, async: true`), `alias Gamio.Context`:
   - `"new/3 builds a context with the database path, store and git"` — `assert Context.new("/tmp/x.db", Gamio.Store.SQLite, Gamio.Git.CLI) == %Context{db_path: "/tmp/x.db", store: Gamio.Store.SQLite, git: Gamio.Git.CLI}`.

**Red check:** run `mix test test/gamio/context_test.exs` before the module — it fails with `module Gamio.Context is not loaded`.
**Validate:** `mix test test/gamio/context_test.exs`
**Expect:** exit 0, `1 test, 0 failures`.
**If it fails:** check the struct field order in the expected value matches the `defstruct`.

### Step 7 — The SQLite adapter and the schema

**Covers:** setup
**Files:**
- create `lib/gamio/store/sqlite.ex`
- create `lib/gamio/store/sqlite/schema.ex`
- create `test/gamio/store/sqlite/schema_test.exs`

**Do:**
1. Create `lib/gamio/store/sqlite/schema.ex` with the module `Gamio.Store.SQLite.Schema`, `@moduledoc` "The store's versioned schema: the table definitions and the schema version marker." and:

```elixir
@version 1

@spec statements() :: [String.t()]
def statements

@spec version() :: pos_integer()
def version, do: @version
```

   `statements/0` returns this exact list in order (each string exactly as written, including the `INSERT` at the end):

```sql
CREATE TABLE meta (
  key   TEXT NOT NULL PRIMARY KEY,
  value TEXT NOT NULL
);

CREATE TABLE runs (
  id          INTEGER PRIMARY KEY AUTOINCREMENT,
  root        TEXT NOT NULL,
  git_sha     TEXT NOT NULL,
  started_at  TEXT NOT NULL,
  finished_at TEXT NOT NULL
);

CREATE TABLE run_sources (
  run_id            INTEGER NOT NULL REFERENCES runs(id),
  language          TEXT NOT NULL,
  extractor         TEXT NOT NULL,
  extractor_version TEXT NOT NULL,
  source_root       TEXT NOT NULL,
  created_at        TEXT NOT NULL,
  PRIMARY KEY (run_id, language)
);

CREATE TABLE phase_results (
  run_id   INTEGER NOT NULL,
  language TEXT NOT NULL,
  name     TEXT NOT NULL,
  position INTEGER NOT NULL,
  status   TEXT NOT NULL,
  message  TEXT,
  PRIMARY KEY (run_id, language, name),
  FOREIGN KEY (run_id, language) REFERENCES run_sources(run_id, language)
);

CREATE TABLE phase_counts (
  run_id      INTEGER NOT NULL,
  language    TEXT NOT NULL,
  phase_name  TEXT NOT NULL,
  record_type TEXT NOT NULL,
  count       INTEGER NOT NULL,
  PRIMARY KEY (run_id, language, phase_name, record_type),
  FOREIGN KEY (run_id, language) REFERENCES run_sources(run_id, language),
  FOREIGN KEY (run_id, language, phase_name) REFERENCES phase_results(run_id, language, name)
);

CREATE TABLE source_toolchains (
  run_id   INTEGER NOT NULL,
  language TEXT NOT NULL,
  tool     TEXT NOT NULL,
  version  TEXT NOT NULL,
  PRIMARY KEY (run_id, language, tool),
  FOREIGN KEY (run_id, language) REFERENCES run_sources(run_id, language)
);

CREATE TABLE edge_kinds (
  run_id       INTEGER NOT NULL,
  language     TEXT NOT NULL,
  name         TEXT NOT NULL,
  compile_time INTEGER NOT NULL CHECK (compile_time IN (0, 1)),
  meaning      TEXT NOT NULL,
  PRIMARY KEY (run_id, language, name),
  FOREIGN KEY (run_id, language) REFERENCES run_sources(run_id, language)
);

CREATE TABLE groups (
  run_id   INTEGER NOT NULL,
  language TEXT NOT NULL,
  name     TEXT NOT NULL,
  kind     TEXT NOT NULL,
  path     TEXT NOT NULL,
  external INTEGER NOT NULL CHECK (external IN (0, 1)),
  PRIMARY KEY (run_id, language, name),
  FOREIGN KEY (run_id, language) REFERENCES run_sources(run_id, language)
);

CREATE TABLE group_edges (
  run_id     INTEGER NOT NULL,
  language   TEXT NOT NULL,
  from_group TEXT NOT NULL,
  to_group   TEXT NOT NULL,
  kind       TEXT NOT NULL,
  PRIMARY KEY (run_id, language, from_group, to_group, kind),
  FOREIGN KEY (run_id, language) REFERENCES run_sources(run_id, language),
  FOREIGN KEY (run_id, language, from_group) REFERENCES groups(run_id, language, name),
  FOREIGN KEY (run_id, language, to_group) REFERENCES groups(run_id, language, name)
);

CREATE TABLE units (
  run_id     INTEGER NOT NULL,
  language   TEXT NOT NULL,
  name       TEXT NOT NULL,
  kind       TEXT NOT NULL,
  group_name TEXT NOT NULL,
  file       TEXT,
  line       INTEGER,
  loc        INTEGER NOT NULL,
  documented INTEGER NOT NULL CHECK (documented IN (0, 1)),
  PRIMARY KEY (run_id, language, name),
  FOREIGN KEY (run_id, language) REFERENCES run_sources(run_id, language),
  FOREIGN KEY (run_id, language, group_name) REFERENCES groups(run_id, language, name)
);

CREATE TABLE unit_attributes (
  run_id     INTEGER NOT NULL,
  language   TEXT NOT NULL,
  unit_name  TEXT NOT NULL,
  key        TEXT NOT NULL,
  position   INTEGER NOT NULL,
  value_type TEXT NOT NULL,
  value      TEXT,
  PRIMARY KEY (run_id, language, unit_name, key, position),
  FOREIGN KEY (run_id, language) REFERENCES run_sources(run_id, language),
  FOREIGN KEY (run_id, language, unit_name) REFERENCES units(run_id, language, name)
);

CREATE TABLE symbols (
  run_id      INTEGER NOT NULL,
  language    TEXT NOT NULL,
  unit_name   TEXT NOT NULL,
  name        TEXT NOT NULL,
  arity       INTEGER,
  kind        TEXT NOT NULL,
  public      INTEGER NOT NULL CHECK (public IN (0, 1)),
  file        TEXT NOT NULL,
  line_start  INTEGER NOT NULL,
  line_end    INTEGER NOT NULL,
  loc         INTEGER NOT NULL,
  complexity  INTEGER,
  documented  INTEGER NOT NULL CHECK (documented IN (0, 1)),
  specced     INTEGER,
  PRIMARY KEY (run_id, language, unit_name, name, arity, kind),
  FOREIGN KEY (run_id, language) REFERENCES run_sources(run_id, language),
  FOREIGN KEY (run_id, language, unit_name) REFERENCES units(run_id, language, name)
);

CREATE TABLE edges (
  run_id            INTEGER NOT NULL,
  language          TEXT NOT NULL,
  kind              TEXT NOT NULL,
  from_unit         TEXT NOT NULL,
  from_symbol_name  TEXT,
  from_symbol_arity INTEGER,
  to_unit           TEXT NOT NULL,
  to_symbol_name    TEXT,
  to_symbol_arity   INTEGER,
  file              TEXT NOT NULL,
  line              INTEGER,
  PRIMARY KEY (run_id, language, kind, from_unit, from_symbol_name, from_symbol_arity, to_unit, to_symbol_name, to_symbol_arity, file),
  FOREIGN KEY (run_id, language) REFERENCES run_sources(run_id, language),
  FOREIGN KEY (run_id, language, kind) REFERENCES edge_kinds(run_id, language, name),
  FOREIGN KEY (run_id, language, from_unit) REFERENCES units(run_id, language, name),
  FOREIGN KEY (run_id, language, to_unit) REFERENCES units(run_id, language, name)
);

CREATE TABLE unresolved (
  run_id   INTEGER NOT NULL,
  language TEXT NOT NULL,
  phase    TEXT NOT NULL,
  file     TEXT,
  line     INTEGER,
  ref      TEXT NOT NULL,
  reason   TEXT NOT NULL,
  PRIMARY KEY (run_id, language, phase, file, line, ref),
  FOREIGN KEY (run_id, language) REFERENCES run_sources(run_id, language)
);

INSERT INTO meta (key, value) VALUES ('schema_version', '1');
```

2. Create `lib/gamio/store/sqlite.ex` with the module `Gamio.Store.SQLite`, `@moduledoc` "The SQLite fact store: it owns opening the file, creating the schema and wiring the writer and the reader. The only place that references Exqlite." `@behaviour Gamio.FactStore`, and these functions:

```elixir
@impl true
@spec write_run(Gamio.Context.t(), Gamio.FactStore.run_attrs(), [Gamio.Facts.file()]) ::
        {:ok, %{run_id: pos_integer()}} | {:error, String.t()}
def write_run(ctx, attrs, files)

@impl true
@spec list_runs(Gamio.Context.t(), pos_integer()) ::
        {:ok, %{runs: [map()], total: non_neg_integer()}} | {:error, String.t()}
def list_runs(ctx, limit)

@spec open_readonly(String.t()) :: {:ok, Exqlite.Sqlite3.db()} | {:error, String.t()}
def open_readonly(db_path)

@spec close(Exqlite.Sqlite3.db()) :: :ok
def close(conn), do: Exqlite.Sqlite3.close(conn)
```

   Behavior:
   - `write_run/3`: `prepare_dir(ctx.db_path)`, then `Gamio.Store.SQLite.Writer.write_run(ctx.db_path, attrs, files)` (step 8 implements the Writer).
   - `list_runs/2`: `Gamio.Store.SQLite.Reader.list_runs(ctx.db_path, limit)` (step 9 implements the Reader).
   - `prepare_dir/1` (private): `dir = Path.dirname(db_path)`; when `File.dir?(dir)` is false, `File.mkdir_p!(dir)` and, only then, when `Path.basename(dir) == ".gamio"` and `Path.join(dir, ".gitignore")` does not exist, write `"*\n"` to it. Always `:ok`.
   - `open_readonly(db_path)`: when `File.exists?(db_path)` is false → `{:error, S1}`. Otherwise `Exqlite.Sqlite3.open(db_path, mode: :readonly)`; on `{:ok, conn}` run `check_schema(conn, db_path)`, closing the connection on error; on `{:error, reason}` → `{:error, S4}`.
   - `check_schema/2` (private): list table names with `prepare/2` + `fetch_all/2` of `SELECT name FROM sqlite_master WHERE type = 'table'`. No tables → `:ok` (an empty store). `"meta"` absent but tables present → `{:error, S2}`. `"meta"` present → read `SELECT value FROM meta WHERE key = 'schema_version'`; no row → `{:error, S2}`; `{n, ""} = Integer.parse(value)` with `n == 1` → `:ok`, `n > 1` → `{:error, S3}`, anything else → `{:error, S2}`.
   - `open_write(db_path)` (public, with `@doc`: "Opens the store for writing, creating it and its schema when absent."): `Exqlite.Sqlite3.open(db_path)` (default mode creates the file); on `{:error, reason}` → `{:error, S4}`; on `{:ok, conn}` run `execute(conn, "PRAGMA foreign_keys=ON")` and then `ensure_schema(conn, db_path)`, closing the connection on any error.
   - `ensure_schema/2` (private): the same table check; no tables → execute every `Schema.statements/0` in order and `:ok`; `"meta"` checks exactly as `check_schema/2`; tables without `"meta"` → `{:error, S2}`.

```elixir
@spec open_write(String.t()) :: {:ok, Exqlite.Sqlite3.db()} | {:error, String.t()}
def open_write(db_path)
```

3. Create `test/gamio/store/sqlite/schema_test.exs` (`use ExUnit.Case`, no async — it writes files), with `alias Gamio.Store.SQLite` and `alias Gamio.Store.SQLite.Schema`, and a private helper `table_names(db_path)` that opens the file with `Exqlite.Sqlite3.open(db_path)` and returns the fetched `SELECT name FROM sqlite_master WHERE type = 'table'` names. Tests (each with a `Gamio.Test.Sandbox.tmp_dir()` db path and `on_exit` cleanup):
   - `"open_write creates the schema and records schema_version 1"` — open, assert the meta value is `"1"` and the table names include all fourteen tables, close.
   - `"open_write reopens an existing store without recreating the schema"` — open, close, open again, close; the second open succeeds.
   - `"open_write creates the parent directory and a self-ignoring .gitignore when it creates .gamio"` — db path `<dir>/.gamio/facts.db` where `<dir>` is new; after `open_write`/`close`, `File.read!(<dir>/.gamio/.gitignore) == "*\n"`.
   - `"open_write refuses a file with tables but no meta table"` — create a db with `CREATE TABLE other (x)` first, then `open_write` → `{:error, ~s(The file at PATH is not a Gamio store.)}` with the actual path.
   - `"open_readonly reports a newer schema version"` — create a store, `UPDATE meta SET value = '2' WHERE key = 'schema_version'`, then `open_readonly` → `{:error, ~s(The store at PATH uses schema version 2, newer than this Gamio supports (1).)}`.
   - `"open_readonly reports the path when the file does not exist"` — `open_readonly(Path.join(dir, "none.db"))` → `{:error, ~s(No store at PATH. Run gamio collect first.)}`.
   - `"open_readonly accepts a file with no tables as an empty store"` — an empty file created with `File.touch!/1` → `{:ok, conn}`, then close.

**Red check:** run `mix test test/gamio/store/sqlite/schema_test.exs` before the modules — it fails with `module Gamio.Store.SQLite is not loaded`.
**Validate:** `mix test test/gamio/store/sqlite/schema_test.exs`
**Expect:** exit 0, `7 tests, 0 failures`.
**If it fails:** a failing `open` is usually a SQL typo — check each statement string against the schema above character by character.

### Step 8 — The batch writer

**Covers:** AC2, AC17
**Files:**
- create `lib/gamio/store/sqlite/writer.ex`
- create `test/gamio/store/sqlite/writer_test.exs`

**Do:**
1. Create `lib/gamio/store/sqlite/writer.ex` with the module `Gamio.Store.SQLite.Writer`, `@moduledoc` "Writes one run of parsed facts files in one transaction, with prepared statements and the attribute encoding." and:

```elixir
@spec write_run(String.t(), Gamio.FactStore.run_attrs(), [Gamio.Facts.file()]) ::
        {:ok, %{run_id: pos_integer()}} | {:error, String.t()}
def write_run(db_path, attrs, files)
```

   Behavior:
   - `with {:ok, conn} <- Gamio.Store.SQLite.open_write(db_path)` then `execute(conn, "BEGIN IMMEDIATE")`, then the inserts below, then `execute(conn, "COMMIT")`; `{:ok, run_id} = Exqlite.Sqlite3.last_insert_rowid(conn)` (after the `runs` insert) → `close(conn)` → `{:ok, %{run_id: run_id}}`.
   - On any `{:error, reason}` from an insert, `execute(conn, "ROLLBACK")` (ignore its result), `close(conn)` and return `{:error, S5}` with `REASON = to_string(reason)`. Every path closes the connection; `close/1` rolls back an open transaction, so a raise also leaves the store unchanged.
   - Prepare each INSERT statement once, then per row `bind(stmt, values)` and `step(conn, stmt)`, and `release(conn, stmt)` after each batch. Bind booleans as 1/0 and `nil` as `nil`; never bind the atoms `true`/`false`.
   - Insert order and exact statements (values in the listed column order):
     1. `INSERT INTO runs (root, git_sha, started_at, finished_at) VALUES (?, ?, ?, ?)` — `[attrs.root, attrs.git_sha, attrs.started_at, attrs.finished_at]`; then `last_insert_rowid/1`.
     2. Per file, in the given file order: `INSERT INTO run_sources (run_id, language, extractor, extractor_version, source_root, created_at) VALUES (?, ?, ?, ?, ?, ?)` — `[run_id, header.language, header.extractor, header.extractor_version, header.root, header.created_at]`.
     3. Per file: `INSERT INTO source_toolchains (run_id, language, tool, version) VALUES (?, ?, ?, ?)` — one row per `{tool, version}` of `Enum.sort(header.toolchain)`.
     4. Per file: `INSERT INTO phase_results (run_id, language, name, position, status, message) VALUES (?, ?, ?, ?, ?, ?)` — one row per phase, `position` its 0-based index in the file's phase list.
     5. Per file: `INSERT INTO phase_counts (run_id, language, phase_name, record_type, count) VALUES (?, ?, ?, ?, ?)` — one row per `{record_type, count}` of `Enum.sort(phase.counts)`.
     6. Per file: `INSERT INTO edge_kinds (run_id, language, name, compile_time, meaning) VALUES (?, ?, ?, ?, ?)` — `compile_time` as 1/0.
     7. Per file: `INSERT INTO groups (run_id, language, name, kind, path, external) VALUES (?, ?, ?, ?, ?, ?)` — `external` as 1/0.
     8. Per file: `INSERT INTO group_edges (run_id, language, from_group, to_group, kind) VALUES (?, ?, ?, ?, ?)`.
     9. Per file: `INSERT INTO units (run_id, language, name, kind, group_name, file, line, loc, documented) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)` — `documented` as 1/0.
     10. Per file: `INSERT INTO unit_attributes (run_id, language, unit_name, key, position, value_type, value) VALUES (?, ?, ?, ?, ?, ?, ?)` — for each `{key, value}` of `Enum.sort(unit.attributes)`, encoded by these exact rules:
         - a string → one row `{position: 0, value_type: "string", value: the string}`;
         - an integer → `{0, "integer", Integer.to_string(i)}`;
         - a boolean → `{0, "boolean", "true" | "false"}`;
         - `nil` → `{0, "null", nil}`;
         - an empty list → `{0, "json", "[]"}`;
         - a list whose every element is a string, integer, boolean or `nil` → one row per element with `position` 0-based, same scalar encoding;
         - anything else (an object, a float, or a list containing a non-scalar) → `{0, "json", Jason.encode!(sorted(value))}` where `sorted` sorts every object's keys recursively into a `Jason.OrderedObject` (maps first, then lists elementwise, other values as-is).
     11. Per file: `INSERT INTO symbols (run_id, language, unit_name, name, arity, kind, public, file, line_start, line_end, loc, complexity, documented, specced) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)` — `public` and `documented` as 1/0; `specced` as 1/0/`nil`.
     12. Per file: `INSERT INTO edges (run_id, language, kind, from_unit, from_symbol_name, from_symbol_arity, to_unit, to_symbol_name, to_symbol_arity, file, line) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)` — `nil` symbol → `nil, nil`, else its `name` and `arity`.
     13. Per file: `INSERT INTO unresolved (run_id, language, phase, file, line, ref, reason) VALUES (?, ?, ?, ?, ?, ?, ?)`.

2. Create `test/gamio/store/sqlite/writer_test.exs` (`use ExUnit.Case`, no async), with helpers: `parsed_file/0` = `"test/fixtures/facts/valid_v1.jsonl" |> File.read!() |> String.split("\n") |> Gamio.Facts.parse() |> elem(1)`; `write(db_path, files)` = `Gamio.Store.SQLite.Writer.write_run(db_path, %{root: "/r", git_sha: "abc", started_at: "2026-12-11T10:00:00Z", finished_at: "2026-12-11T10:00:01Z"}, files)`; `rows(db_path, sql, params)` opens the db with `Exqlite.Sqlite3.open(db_path)`, prepares, binds, `fetch_all/2`, closes and returns the rows. Tests (each with a fresh tmp db and `on_exit` cleanup):
   - `"write_run stores every record type of a parsed file"` — one call; assert `rows` counts: runs 1, run_sources 1, source_toolchains 2, phase_results 2, phase_counts 3, edge_kinds 2, groups 1, group_edges 1, units 2, unit_attributes 3, symbols 3, edges 2, unresolved 1; and the runs row holds root `/r`, git_sha `abc`.
   - `"write_run stores attribute scalars, lists and objects per the hybrid encoding"` — from the fixture: `MyApp.Accounts` has rows `{"struct", 0, "boolean", "true"}` and `{"behaviours", 0, "string", "GenServer"}`; `MyApp.Repo` has zero attribute rows.
   - `"write_run appends without touching earlier runs"` — two calls; the first run's row counts are unchanged (query with `WHERE run_id = 1`) and run 2 has the same counts; `rows("SELECT COUNT(*) FROM runs", [])` is `[[2]]`.
   - `"write_run rolls back on a constraint failure leaving the store unchanged"` — hand-build a file map: `%{header: %{schema_version: 1, language: "elixir", extractor: "e", extractor_version: "1", toolchain: %{}, root: "/r", created_at: "t"}, phases: [], edge_kinds: [], groups: [], group_edges: [], units: [%{name: "X", kind: "module", group: "ghost", file: nil, line: nil, loc: 1, documented: false, attributes: %{}}], symbols: [], edges: [], unresolved: [], counts: %{}, warnings: []}`; the call returns `{:error, "Cannot store the run: " <> _}` (assert with `=~ "Cannot store the run"`), and `rows("SELECT COUNT(*) FROM runs", [])` is `[[0]]`.

**Red check:** run `mix test test/gamio/store/sqlite/writer_test.exs` before the module — it fails with `module Gamio.Store.SQLite.Writer is not loaded`.
**Validate:** `mix test test/gamio/store/sqlite/writer_test.exs`
**Expect:** exit 0, `4 tests, 0 failures`.
**If it fails:** a row-count mismatch is usually a bind in the wrong column order — compare each INSERT's column list with its bind list, one statement at a time.

### Step 9 — The read-only reader

**Covers:** AC13 (the data half)
**Files:**
- create `lib/gamio/store/sqlite/reader.ex`
- create `test/gamio/store/sqlite/reader_test.exs`

**Do:**
1. Create `lib/gamio/store/sqlite/reader.ex` with the module `Gamio.Store.SQLite.Reader`, `@moduledoc` "Read-only queries over the store: runs, their languages and the total." and:

```elixir
@spec list_runs(String.t(), pos_integer()) ::
        {:ok, %{runs: [map()], total: non_neg_integer()}} | {:error, String.t()}
def list_runs(db_path, limit)
```

   Behavior: `with {:ok, conn} <- Gamio.Store.SQLite.open_readonly(db_path)`; run `SELECT COUNT(*) FROM runs` → `total`; run `SELECT id, root, git_sha, started_at, finished_at FROM runs ORDER BY id DESC LIMIT ?` bound with `[limit]` → rows; when there are rows, run `SELECT run_id, language FROM run_sources WHERE run_id IN (<one ? per id>) ORDER BY run_id, language` → group languages per run; build `runs` as one map per row: `%{"id" => id, "root" => root, "git_sha" => sha, "started_at" => s, "finished_at" => f, "languages" => languages}` (languages in the query's order; `[]` when none); `close(conn)` in every path; return `{:ok, %{runs: runs, total: total}}` or the open error.

2. Create `test/gamio/store/sqlite/reader_test.exs` (`use ExUnit.Case`, no async), with the helpers of step 8 to seed two runs (two `write_run` calls) and a `rows/3` helper. Tests:
   - `"list_runs returns runs newest first with languages and total"` — seeds with languages `elixir` (run 1) and `elixir` (run 2, same fixture); assert `total == 2`, first run id is the second written, `languages == ["elixir"]`, and each map has the keys `"id"`, `"root"`, `"git_sha"`, `"started_at"`, `"finished_at"`, `"languages"`.
   - `"list_runs applies the limit"` — with 2 runs and `limit: 1`, `total == 2` and `length(runs) == 1`.
   - `"list_runs errors when the file does not exist"` — S1 message with the path.
   - `"list_runs errors on a foreign file that is not a Gamio store"` — create a db with `CREATE TABLE other (x)`, then `list_runs` → S2 message.
   - `"list_runs errors on a newer schema version"` — a seeded store with `UPDATE meta SET value = '2' WHERE key = 'schema_version'` → S3 message.
   - `"list_runs returns an empty list for an empty store"` — `File.touch!/1` an empty file → `{:ok, %{runs: [], total: 0}}`.

**Red check:** run `mix test test/gamio/store/sqlite/reader_test.exs` before the module — it fails with `module Gamio.Store.SQLite.Reader is not loaded`.
**Validate:** `mix test test/gamio/store/sqlite/reader_test.exs`
**Expect:** exit 0, `6 tests, 0 failures`.
**If it fails:** check the `IN (...)` placeholders are built with `Enum.map_join(ids, ", ", fn _ -> "?" end)` and bound with the ids in the same order.

### Step 10 — Git: behaviour and adapter

**Covers:** AC9, AC14 (the git half)
**Files:**
- create `lib/gamio/ports/git.ex`
- create `lib/gamio/git/cli.ex`
- create `test/gamio/git/cli_test.exs`

**Do:**
1. Create `lib/gamio/ports/git.ex` with the module `Gamio.Git`, `@moduledoc` "The behaviour for reading a repository's state with git; implemented by `Gamio.Git.CLI`." and:

```elixir
@callback ensure_clean(String.t()) :: {:ok, String.t()} | {:error, String.t()}
@callback head(String.t()) :: {:ok, String.t()} | {:error, String.t()}
```

   `ensure_clean/1` returns the HEAD sha on success and the full sentences G1–G5 on failure; `head/1` returns the sha or the short reasons `"git is not installed"`, `"the directory does not exist"`, `"is not a git repository"`, `"has no commit yet"` and G6.
2. Create `lib/gamio/git/cli.ex` with the module `Gamio.Git.CLI`, `@moduledoc` "Runs the `git` program: argument lists, explicit working directory, captured output, 10-second timeout." `@behaviour Gamio.Git`, and:

```elixir
@timeout 10

@impl true
@spec ensure_clean(String.t()) :: {:ok, String.t()} | {:error, String.t()}
def ensure_clean(root)

@impl true
@spec head(String.t()) :: {:ok, String.t()} | {:error, String.t()}
def head(root)
```

   Behavior:
   - Both start with: `System.find_executable("git")` is `nil` → `ensure_clean` returns `{:error, G1}`, `head` returns `{:error, "git is not installed"}`. `File.dir?(root)` is false → `ensure_clean` returns `{:error, G2}`, `head` returns `{:error, "the directory does not exist"}`.
   - `run(args, root)`: `task = Task.async(fn -> System.cmd("git", args, cd: root, stderr_to_stdout: true) end)`; `case Task.yield(task, @timeout * 1000) || Task.shutdown(task, :brutal_kill) do {:ok, {output, status}} -> {:ok, {output, status}}; nil -> {:error, {:timeout, @timeout}} end`.
   - `ensure_clean/1`: `run(["rev-parse", "--is-inside-work-tree"], root)` must return `{"true\n", 0}` → else `{:error, G3}`; `run(["rev-parse", "--verify", "HEAD"], root)` → `{sha, 0}` → trim it, else `{:error, G4}`; `run(["status", "--porcelain"], root)` → `{"", 0}` → `{:ok, trimmed_sha}`; a non-empty output → split into lines with `String.split(output, "\n", trim: true)`, take the path of each line with `String.slice(line, 3..-1//1)`, `Enum.sort/1`, and build G5 with the first 10 paths joined by `", "` and `" (and N more)"` appended when more than 10. A `{:error, {:timeout, 10}}` anywhere → `{:error, G6}`.
   - `head/1`: `run(["rev-parse", "--is-inside-work-tree"], root)` must be `{"true\n", 0}` → else `{:error, "is not a git repository"}`; `run(["rev-parse", "--verify", "HEAD"], root)` → `{sha, 0}` → `{:ok, trim(sha)}`, else `{:error, "has no commit yet"}`; timeout → `{:error, G6}`.
3. Create `test/gamio/git/cli_test.exs` (`use ExUnit.Case`, no async), `alias Gamio.Git.CLI`, each test creating its repo with `Gamio.Test.Sandbox` and cleaning up with `on_exit`:
   - `"ensure_clean/1 accepts a clean repository and returns the sha"` — `dir = Gamio.Test.Sandbox.git_repo()`; `{expected, 0} = System.cmd("git", ["rev-parse", "HEAD"], cd: dir)`; `assert CLI.ensure_clean(dir) == {:ok, String.trim(expected)}`.
   - `"ensure_clean/1 reports a dirty tree naming the changed paths"` — `dir = Gamio.Test.Sandbox.git_repo()`; `File.mkdir_p!(Path.join(dir, "lib"))`; `File.write!(Path.join(dir, "lib/a.ex"), "x")`; `File.write!(Path.join(dir, "lib/b.ex"), "x")`; `assert CLI.ensure_clean(dir) == {:error, "The root #{dir} has uncommitted changes: lib/a.ex, lib/b.ex."}`.
   - `"ensure_clean/1 reports a directory that is not a git repository"` — a plain `Gamio.Test.Sandbox.tmp_dir()` → `{:error, "The root #{dir} is not a git repository."}`.
   - `"ensure_clean/1 reports a repository with no commit yet"` — `Gamio.Test.Sandbox.git_repo_without_commit()` → `{:error, "The root #{dir} has no commit yet."}`.
   - `"ensure_clean/1 reports a directory that does not exist"` — a path that does not exist → `{:error, "The root #{path} does not exist."}`.
   - `"head/1 returns the commit hash of a repository"` — `{:ok, sha}` matching `git rev-parse HEAD`.
   - `"head/1 reports the same reasons as ensure_clean/1"` — the not-a-repo and no-commit cases return `"is not a git repository"` and `"has no commit yet"`.

**Red check:** run `mix test test/gamio/git/cli_test.exs` before the modules — it fails with `module Gamio.Git.CLI is not loaded`.
**Validate:** `mix test test/gamio/git/cli_test.exs`
**Expect:** exit 0, `7 tests, 0 failures`.
**If it fails:** `git status --porcelain` output is `XY path` — the path starts at index 3; check the `String.slice/2` range and that the untracked files are created before the call.

### Step 11 — Language detection

**Covers:** AC6, AC7 (the detection half)
**Files:**
- create `lib/gamio/extract.ex`
- create `test/gamio/extract_test.exs`

**Do:**
1. Create `lib/gamio/extract.ex` with the module `Gamio.Extract`, `@moduledoc` "Detects a project's languages from marker files and resolves their extractor executables." and:

```elixir
@spec detect(String.t(), String.t() | nil) :: {:ok, [String.t()]} | {:error, String.t()}
def detect(root, language)

@spec executable(String.t()) :: {:ok, String.t()} | {:error, String.t()}
def executable(language)
```

   Behavior:
   - `detect(root, nil)`: check `mix.exs` (→ `"elixir"`) then `go.mod` (→ `"go"`) in `Path.join(root, file)` with `File.exists?/1`, keeping that order; no marker → `{:error, X1}`; else `{:ok, languages}`.
   - `detect(_root, language)`: when `Regex.match?(~r/^[a-z][a-z0-9_-]*$/, language)` → `{:ok, [language]}`, else `{:error, X5}`.
   - `executable(language)`: `name = "gamio-extract-" <> language`; `System.find_executable(name)` → `{:ok, path}` or `{:error, X2}`.
2. Create `test/gamio/extract_test.exs` (`use ExUnit.Case`, no async — it changes `PATH`), `alias Gamio.Extract`:
   - `"detect/2 finds languages from marker files in order"` — a `Gamio.Test.Sandbox.tmp_dir()` with both `mix.exs` and `go.mod` → `{:ok, ["elixir", "go"]}`; with only `go.mod` → `{:ok, ["go"]}`; with neither → `{:error, "No supported language found in #{dir}: looked for mix.exs (elixir) and go.mod (go)."}`.
   - `"detect/2 honors --language and rejects a bad id"` — `detect(dir, "go")` → `{:ok, ["go"]}` (markers irrelevant); `detect(dir, "Go!")` → `{:error, ~s(Option --language needs a lower-case language id, got "Go!".)}`.
   - `"executable/1 returns the path or an error naming the executable"` — with a hermetic `PATH` (save the old one, set `System.put_env("PATH", Gamio.Test.Sandbox.path_with_git())`, restore in `on_exit`): `executable("go")` → `{:error, "No extractor for go: gamio-extract-go was not found on PATH."}`; then create a `bin` dir with `Gamio.Test.Sandbox.write_executable(bin, "gamio-extract-go", "#!/bin/sh\nexit 0\n")`, set `PATH` to `bin <> ":" <> Gamio.Test.Sandbox.path_with_git()`, and `executable("go")` → `{:ok, path}` ending in `gamio-extract-go`.

**Red check:** run `mix test test/gamio/extract_test.exs` before the module — it fails with `module Gamio.Extract is not loaded`.
**Validate:** `mix test test/gamio/extract_test.exs`
**Expect:** exit 0, `3 tests, 0 failures`.
**If it fails:** PATH changes leak across tests — restore the saved PATH in `on_exit` and keep this file non-async.

### Step 12 — The extractor runner

**Covers:** AC8, AC9 (the runner half)
**Files:**
- create `lib/gamio/extract/runner.ex`
- create `test/gamio/extract/runner_test.exs`

**Do:**
1. Create `lib/gamio/extract/runner.ex` with the module `Gamio.Extract.Runner`, `@moduledoc` "Runs extractor executables with an argument list, a working directory, a timeout and captured output, writing their facts files into a temporary directory." and:

```elixir
@timeout 600

@spec start([{String.t(), String.t()}], String.t(), keyword()) ::
        {:ok, %{paths: %{String.t() => String.t()}, dir: String.t()}} | {:error, String.t()}
def start(executables, root, opts \\ [])

@spec cleanup(String.t()) :: :ok
def cleanup(dir)
```

   Behavior:
   - `start(executables, root, opts)`: `timeout = Keyword.get(opts, :timeout, @timeout)` (seconds); `dir = Keyword.get(opts, :dir) || Path.join(System.tmp_dir!(), "gamio-#{System.unique_integer([:positive, :monotonic])}")`; `File.mkdir_p!(dir)`; for each `{language, exe}` in order, `out = Path.join(dir, language <> ".jsonl")` and `run_one(language, exe, root, out, timeout)`; on the first `{:error, message}` → `File.rm_rf!(dir)` and return `{:error, message}`; when all succeed → `{:ok, %{paths: paths, dir: dir}}` with one `language => out` entry per language.
   - `run_one(language, exe, root, out, timeout)`: `task = Task.async(fn -> System.cmd(exe, ["--root", root, "--out", out], cd: root, stderr_to_stdout: true) end)`; `case Task.yield(task, timeout * 1000) || Task.shutdown(task, :brutal_kill)` — `{:ok, {_output, 0}}` → `:ok`; `{:ok, {output, status}}` → `{:error, X3}` with `OUTPUT` = `output |> String.trim_trailing() |> then(&String.slice(&1, 0, 2000))` plus `" ... (truncated)"` when the trimmed length exceeds 2000; `nil` → `{:error, X4}`.
   - `cleanup(dir)`: `File.rm_rf(dir)` and return `:ok`.
2. Create `test/gamio/extract/runner_test.exs` (`use ExUnit.Case`, no async), `alias Gamio.Extract.Runner`:
   - `"start/2 runs every extractor and returns the facts file paths"` — `root = Gamio.Test.Sandbox.git_repo()`; `bin = Gamio.Test.Sandbox.tmp_dir()`; `fixture = Gamio.Test.Sandbox.fixture("valid_v1.jsonl")`; `body = "#!/bin/sh\ncat #{fixture} > \"$4\"\nexit 0\n"`; `go_exe = Gamio.Test.Sandbox.write_executable(bin, "gamio-extract-go", body)`; `elixir_exe = Gamio.Test.Sandbox.write_executable(bin, "gamio-extract-elixir", body)`; `out_dir = Gamio.Test.Sandbox.tmp_dir()`; `{:ok, %{paths: paths, dir: dir}} = Runner.start([{"go", go_exe}, {"elixir", elixir_exe}], root, dir: out_dir)`; `assert dir == out_dir`; `assert String.starts_with?(File.read!(paths["go"]), ~s({"record":"header"))`; same for `paths["elixir"]`; clean up with `on_exit`.
   - `"start/2 fails with the captured output when an extractor exits non-zero and removes the directory"` — `root = Gamio.Test.Sandbox.git_repo()`; `bin = Gamio.Test.Sandbox.tmp_dir()`; `exe = Gamio.Test.Sandbox.write_executable(bin, "gamio-extract-go", "#!/bin/sh\necho boom: no such tool >&2\nexit 3\n")`; `out_dir = Gamio.Test.Sandbox.tmp_dir()`; `assert Runner.start([{"go", exe}], root, dir: out_dir) == {:error, "The extractor for \"go\" (#{exe}) exited with status 3: boom: no such tool"}`; `refute File.dir?(out_dir)`.
   - `"start/2 times out after the given timeout"` — `root = Gamio.Test.Sandbox.git_repo()`; `exe = Gamio.Test.Sandbox.write_executable(Gamio.Test.Sandbox.tmp_dir(), "gamio-extract-go", "#!/bin/sh\nsleep 5\nexit 0\n")`; `assert Runner.start([{"go", exe}], root, timeout: 1, dir: Gamio.Test.Sandbox.tmp_dir()) == {:error, "The extractor for \"go\" (#{exe}) timed out after 1 seconds."}`.
   - `"cleanup/1 removes the temporary directory"` — `dir = Gamio.Test.Sandbox.tmp_dir()`; `File.write!(Path.join(dir, "x.jsonl"), "x")`; `Runner.cleanup(dir)`; `refute File.dir?(dir)`.

**Red check:** run `mix test test/gamio/extract/runner_test.exs` before the module — it fails with `module Gamio.Extract.Runner is not loaded`.
**Validate:** `mix test test/gamio/extract/runner_test.exs`
**Expect:** exit 0, `4 tests, 0 failures`.
**If it fails:** confirm the scripts are executable (`write_executable`) and that `$4` is the `--out` argument (`--root`, root, `--out`, out).

### Step 13 — Command option validation

**Covers:** setup
**Files:**
- create `lib/gamio/commands/options.ex`
- create `test/gamio/commands/options_test.exs`

**Do:**
1. Create `lib/gamio/commands/options.ex` with the module `Gamio.Commands.Options`, `@moduledoc` "Validates a command's parsed options; keys are strings, `cwd` is always allowed." and:

```elixir
@spec validate(map(), String.t(), [String.t()]) :: {:ok, map()} | {:error, String.t()}
def validate(opts, command, allowed)
```

   Behavior: `case Enum.sort(Map.keys(opts) -- ["cwd" | allowed])` — `[]` → `{:ok, opts}`; `[name | _]` → `{:error, O1}`.
2. Create `test/gamio/commands/options_test.exs` (`use ExUnit.Case, async: true`), `alias Gamio.Commands.Options`:
   - `"validate/3 accepts known options with cwd"` — `Options.validate(%{"cwd" => "/x", "db" => "/x.db"}, "runs", ["limit", "db"])` → `{:ok, %{"cwd" => "/x", "db" => "/x.db"}}`.
   - `"validate/3 rejects an unknown option naming it and the command"` — `Options.validate(%{"cwd" => "/x", "verbose" => "1"}, "runs", ["limit", "db"])` → `{:error, ~s(Unknown option --verbose for command "runs".)}`.

**Red check:** run `mix test test/gamio/commands/options_test.exs` before the module — it fails with `module Gamio.Commands.Options is not loaded`.
**Validate:** `mix test test/gamio/commands/options_test.exs`
**Expect:** exit 0, `2 tests, 0 failures`.
**If it fails:** check the subtraction order: unknown keys are everything except `cwd` and the allowed list.

### Step 14 — CLI argument parsing and the success document

**Covers:** setup
**Files:**
- edit `lib/gamio/interface/cli.ex` — add `parse/2` and `encode/2`, keep behavior for unknown commands
- edit `test/gamio/interface/cli_test.exs` — add parsing and encoding tests

**Do:**
1. In `Gamio.Interface.CLI`, keep `split/1` unchanged. Change `run/1` to:

```elixir
def run(argv) do
  {command, rest} = split(argv)

  case parse(command, rest) do
    {:error, message} ->
      {Jason.encode!(%{"ok" => false, "error" => message}), 1}

    {:ok, args, opts} ->
      opts = Map.put(opts, "cwd", File.cwd!())

      case API.run(command, args, opts) do
        {:ok, %{data: data, warnings: warnings}} ->
          {encode(data, warnings), 0}

        {:error, message} ->
          {Jason.encode!(%{"ok" => false, "error" => message}), 1}
      end
  end
end
```

   Add these public functions (with `@doc` and `@spec`):

```elixir
@spec parse(String.t() | nil, [String.t()]) ::
        {:ok, [String.t()], map()} | {:error, String.t()}
def parse(command, rest)

@spec encode(term(), [String.t()]) :: String.t()
def encode(data, warnings)
```

   `parse/2` behavior:
   - `command` is `nil` → `{:ok, [], %{}}`.
   - Walk `rest` with an accumulator `{args, opts}`:
     - an element starting with `"--"` and containing `"="`: split at the first `=` (`String.split(element, "=", parts: 2)`); `name` is the part after `"--"`; when it does not match `~r/^[a-z][a-z0-9-]*$/` → `{:error, O7 with ELEMENT = the element}`; else `opts` gains `name => value`.
     - an element starting with `"--"` without `"="`: `name` is the element minus `"--"`; when it does not match the regex → `{:error, O7}`; when it is the last element → `{:error, O2}`; else the next element is the value and `opts` gains `name => value`.
     - an element starting with `"-"` (single dash) → `{:error, O6 with ELEMENT = the element}`.
     - any other element → appended to `args`.
   - After the walk, when `Map.has_key?(opts, "cwd")` → `{:error, O5}`; else `{:ok, args, opts}`.
   - A repeated option keeps the last value (`Map.put/3`).
   `encode/2` behavior: `map = %{"ok" => true, "data" => data}`; when `warnings != []`, `Map.put(map, "warnings", warnings)`; `Jason.encode!(map)`.
2. Add to `test/gamio/interface/cli_test.exs` (same module, keep the existing tests):
   - `"parse/2 splits flags, positional args and = values"` — `CLI.parse("ingest", ["--db", "/x.db", "facts.jsonl", "--root=/r"])` → `{:ok, ["facts.jsonl"], %{"db" => "/x.db", "root" => "/r"}}`; and `CLI.parse(nil, ["--verbose"])` → `{:ok, [], %{}}`.
   - `"parse/2 errors on a flag without a value"` — `CLI.parse("runs", ["--limit"])` → `{:error, "Option --limit needs a value."}`.
   - `"parse/2 rejects the reserved --cwd"` — `CLI.parse("runs", ["--cwd", "/x"])` → `{:error, "Unknown option --cwd."}`.
   - `"parse/2 errors on a single-dash option"` — `CLI.parse("runs", ["-x"])` → `{:error, "Unsupported option -x; use --name value."}`.
   - `"parse/2 takes the last value of a repeated option"` — `CLI.parse("runs", ["--limit", "1", "--limit=2"])` → `{:ok, [], %{"limit" => "2"}}`.
   - `"encode/2 prints the ok map with warnings and status 0"` — `json = CLI.encode(%{"runs" => []}, [])`; `Jason.decode!(json) == %{"ok" => true, "data" => %{"runs" => []}}`; and `Jason.decode!(CLI.encode(%{"runs" => []}, ["w"])) == %{"ok" => true, "data" => %{"runs" => []}, "warnings" => ["w"]}`.

**Red check:** run `mix test test/gamio/interface/cli_test.exs` after writing the tests and before the code — the new tests fail with `function Gamio.Interface.CLI.parse/2 is undefined`.
**Validate:** `mix test test/gamio/interface/cli_test.exs`
**Expect:** exit 0, `10 tests, 0 failures` (4 existing plus 6 new).
**If it fails:** the existing tests must still pass untouched — `run/1` keeps the error branch identical for unknown commands and no command.

### Step 15 — The `runs` command, API dispatch and the ok branch

**Covers:** AC13, AC14, AC15, AC16
**Files:**
- create `lib/gamio/commands/runs.ex`
- edit `lib/gamio/api.ex` — dispatch `"runs"` and the working-directory check
- edit `test/gamio/api_test.exs` — unknown command becomes `__no_such_command__`; add dispatch tests
- edit `test/gamio/interface/cli_test.exs` — unknown command becomes `__no_such_command__`
- edit `test/golden/cli_unknown_command.json` — the same change
- create `test/gamio/commands/runs_test.exs`

**Do:**
1. Create `lib/gamio/commands/runs.ex` with the module `Gamio.Commands.Runs`, `@moduledoc` "The `runs` command: lists runs newest first with their staleness against the current HEAD of each recorded root." and:

```elixir
@spec run([String.t()], map(), keyword()) :: {:ok, map()} | {:error, String.t()}
def run(args, opts, adapters)
```

   Behavior:
   - `with {:ok, opts} <- Gamio.Commands.Options.validate(opts, "runs", ["limit", "db"])`, then `args == []` else `{:error, O3a}` with `COMMAND = "runs"`; then `limit` from `opts["limit"]`: absent → 20, `{n, ""} = Integer.parse(value)` with `n > 0` → `n`, anything else → `{:error, O4}`.
   - `cwd = opts["cwd"]`; `db_path = Map.get(opts, "db") || Path.join(cwd, ".gamio/facts.db")`; `ctx = Gamio.Context.new(db_path, adapters[:store], adapters[:git])`.
   - `{:ok, %{runs: runs, total: total}} <- adapters[:store].list_runs(ctx, limit)`.
   - Staleness: take the distinct roots in the order they first appear in `runs`; for each root call `adapters[:git].head(root)` once and keep `{root, {:ok, sha} | {:error, reason}}`. Then map each run to `%{"id" => id, "started_at" => started_at, "finished_at" => finished_at, "root" => root, "git_sha" => git_sha, "languages" => languages, "stale" => stale}` where `stale` is `nil` when that root's HEAD errored, `false` when the head equals the run's sha, `true` otherwise.
   - `warnings` = one W3 per errored root, in root order, with `REASON` the short reason.
   - Return `{:ok, %{data: %{"runs" => mapped, "total" => total}, warnings: warnings}}`.
2. In `lib/gamio/api.ex`: add `@adapters [store: Gamio.Store.SQLite, git: Gamio.Git.CLI]`; replace the fallback `run(command, _args, _opts)` clause with the two clauses below (the guarded clause first):

```elixir
def run(command, args, opts) when command in ["runs"] do
  case Map.fetch(opts, "cwd") do
    {:ok, cwd} when is_binary(cwd) -> Gamio.Commands.Runs.run(args, opts, @adapters)
    _ -> {:error, "The working directory is missing from the options."}
  end
end

def run(command, _args, _opts), do: {:error, "Unknown command: #{inspect(command)}."}
```

   Keep the `run(nil, _args, _opts)` clause. Update the `@spec` to `@spec run(String.t() | nil, [String.t()], map()) :: {:ok, map()} | {:error, String.t()}` and update the `@moduledoc` to say `runs` is registered and the others land with their own features.
3. Update the tests and the golden file:
   - In `test/gamio/api_test.exs`: the unregistered-command test now uses `"__no_such_command__"` and expects `~s(Unknown command: "__no_such_command__".)`; the no-command test stays. Add `"run/3 requires the working directory"` — `API.run("runs", [], %{}) == {:error, "The working directory is missing from the options."}`.
   - In `test/gamio/interface/cli_test.exs`: replace `"collect"` with `"__no_such_command__"` in the two tests that use it (the direct assertion and the golden comparison).
   - In `test/golden/cli_unknown_command.json`: the `error` value becomes `"Unknown command: \"__no_such_command__\"."`.
4. Create `test/gamio/commands/runs_test.exs` (`use ExUnit.Case`, no async), with helpers: `parsed_file/0` as in step 8; `seed(db_path, root, git_sha, started \\ "2026-12-11T10:00:00Z", finished \\ "2026-12-11T10:00:01Z")` = `Gamio.Store.SQLite.Writer.write_run(db_path, %{root: root, git_sha: git_sha, started_at: started, finished_at: finished}, [parsed_file()])`; `call(db, cwd)` = `Gamio.API.run("runs", [], %{"cwd" => cwd, "db" => db})`. Tests:
   - `"lists runs newest first with id, times, root, git sha, languages and stale"` — `root = Gamio.Test.Sandbox.git_repo()`; `db = Path.join(Gamio.Test.Sandbox.tmp_dir(), "facts.db")`; `{:ok, sha} = Gamio.Git.CLI.head(root)`; seed twice with `git_sha: sha`; `{:ok, %{data: data, warnings: []}} = call(db, root)`; `data["total"] == 2`; `data["runs"]` has two entries, the first with `"id" => 2`, `"stale" => false`, `"languages" => ["elixir"]`, `"root" => root`, `"git_sha" => sha`, and the keys `"started_at"` and `"finished_at"`.
   - `"applies the limit and reports the total"` — seed twice; `Gamio.API.run("runs", [], %{"cwd" => root, "db" => db, "limit" => "1"})` → `total == 2`, one run.
   - `"marks a run stale after a new commit"` — seed once; `Gamio.Test.Sandbox.commit(root)`; `call` → `"stale" => true`.
   - `"sets stale to null and warns when the root cannot be read"` — seed once; `File.rm_rf!(root)`; `{:ok, %{data: data, warnings: warnings}} = call(db, Gamio.Test.Sandbox.tmp_dir())`; the run's `"stale"` is `nil`; `warnings == ["could not read HEAD in #{root}: the directory does not exist."]`.
   - `"errors when there is no store naming the path"` — `call(Path.join(tmp, "none.db"), tmp)` → `{:error, "No store at " <> path <> ". Run gamio collect first."}` (assert equality with the full path).
   - `"errors when the file is not a Gamio store"` — create a db with `CREATE TABLE other (x)` via `Exqlite.Sqlite3` in the test, then `call` → `{:error, "The file at " <> path <> " is not a Gamio store."}`.
   - `"lists no runs for an empty store"` — `File.touch!(db)`; `{:ok, %{data: %{"runs" => [], "total" => 0}, warnings: []}} = call(db, tmp)`.
   - `"errors on an unknown option"` — `Gamio.API.run("runs", [], %{"cwd" => tmp, "verbose" => "1"})` → `{:error, ~s(Unknown option --verbose for command "runs".)}`.

**Red check:** run `mix test test/gamio/commands/runs_test.exs` after writing the tests and before the modules — the tests fail (the `runs` command is not registered yet).
**Validate:** `mix test test/gamio/commands/runs_test.exs test/gamio/api_test.exs test/gamio/interface/cli_test.exs`
**Expect:** exit 0, `8 tests, 0 failures` in the runs file and all updated tests pass (3 in api_test, 10 in cli_test).
**If it fails:** check the golden file and both test files were updated together — `"collect"` must no longer appear as the unknown command anywhere.

### Step 16 — The `ingest` command

**Covers:** AC1, AC2, AC3, AC4, AC5, AC9, AC10, AC12, AC17
**Files:**
- create `lib/gamio/commands/ingest.ex`
- edit `lib/gamio/api.ex` — add the `"ingest"` clause
- create `test/gamio/commands/ingest_test.exs`

**Do:**
1. Create `lib/gamio/commands/ingest.ex` with the module `Gamio.Commands.Ingest`, `@moduledoc` "The `ingest` command: validates a facts file against a clean repository and stores it as a new run." and:

```elixir
@spec run([String.t()], map(), keyword()) :: {:ok, map()} | {:error, String.t()}
def run(args, opts, adapters)
```

   Behavior, in order:
   - `with {:ok, opts} <- Gamio.Commands.Options.validate(opts, "ingest", ["root", "db"])`; exactly one argument — `[file]` matches, anything else → `{:error, O3b}`.
   - `cwd = opts["cwd"]`; `path = Path.expand(file, cwd)`; `{:ok, lines} <- Gamio.Facts.Reader.read(path)`; `{:ok, parsed} <- Gamio.Facts.parse(lines)`.
   - Failed phases: `failed = Enum.filter(parsed.phases, &(&1.status == "failed"))`; when non-empty → `{:error, P1}` with `PHASES` joining `"phase \"#{p.name}\" failed"` or, when the message is not `nil`, `"phase \"#{p.name}\" failed: #{p.message}"` with `"; "` in file order.
   - `root = Path.expand(Map.get(opts, "root", parsed.header.root), cwd)`; `{:ok, sha} <- adapters[:git].ensure_clean(root)`.
   - `db_path = Map.get(opts, "db") || Path.join(cwd, ".gamio/facts.db")`; `ctx = Gamio.Context.new(db_path, adapters[:store], adapters[:git])`.
   - `attrs = %{root: root, git_sha: sha, started_at: now(), finished_at: now()}` where `now/0` is a private helper returning `DateTime.utc_now() |> DateTime.to_iso8601()`; `{:ok, %{run_id: run_id}} <- adapters[:store].write_run(ctx, attrs, [parsed])`.
   - Return `{:ok, %{data: summary(run_id, root, sha, [parsed]), warnings: parsed.warnings}}` where `summary/4` builds `%{"run_id" => run_id, "root" => root, "git_sha" => sha, "sources" => [source(parsed)], "counts" => parsed.counts}` and `source/1` builds `%{"language" => f.header.language, "extractor" => f.header.extractor, "extractor_version" => f.header.extractor_version, "toolchain" => f.header.toolchain, "counts" => f.counts, "phases" => Enum.map(f.phases, &%{"name" => &1.name, "status" => &1.status, "message" => &1.message, "counts" => &1.counts})}`.
2. In `lib/gamio/api.ex`: add this clause directly above the `run(command, _args, _opts)` fallback (the guarded `"runs"` clause stays untouched):

```elixir
def run("ingest", args, opts) do
  case Map.fetch(opts, "cwd") do
    {:ok, cwd} when is_binary(cwd) -> Gamio.Commands.Ingest.run(args, opts, @adapters)
    _ -> {:error, "The working directory is missing from the options."}
  end
end
```
3. Create `test/gamio/commands/ingest_test.exs` (`use ExUnit.Case`, no async), with helpers: `call(fixture_name, cwd, extra_opts \\ %{})` = `Gamio.API.run("ingest", [Gamio.Test.Sandbox.fixture(fixture_name)], Map.merge(%{"cwd" => cwd, "root" => root}, extra_opts))` where `root` comes from the test's setup (a clean `Gamio.Test.Sandbox.git_repo()`); `rows/3` as in step 8. Tests:
   - `"ingest stores every record type and reports the run id and counts"` (AC1) — `call("valid_v1.jsonl", cwd)`; `{:ok, %{data: data, warnings: []}}` with `data["run_id"] == 1`, `data["counts"] == %{"phase" => 2, "edge_kind" => 2, "group" => 1, "group_edge" => 1, "unit" => 2, "symbol" => 3, "edge" => 2, "unresolved" => 1}`, `data["root"] == root`, `data["git_sha"]` non-empty; and the store at `<cwd>/.gamio/facts.db` holds the row counts of step 8's first writer test.
   - `"ingesting twice leaves run 1 unchanged"` (AC2) — two calls; assert `rows("SELECT COUNT(*) FROM runs", []) == [[2]]` and that the per-table rows of run 1 (all queries add `WHERE run_id = 1` where the table has a `run_id` column) equal those of run 2 table by table (compare the row sets, ignoring the runs table's own timestamps).
   - `"rejects an unknown schema_version naming the version and leaves the store unchanged"` (AC3) — `call("unknown_version.jsonl", cwd)` → `{:error, ~s(facts file line 1: unknown schema_version 2; this Gamio reads schema_version 1.)}` and `rows("SELECT COUNT(*) FROM runs", []) == [[0]]`.
   - `"rejects a missing required field naming the line"` (AC3) — `call("missing_field.jsonl", cwd)` → `{:error, ~s(facts file line 2: record "unit" is missing the required field "kind".)}`.
   - `"rejects a reference to an undefined unit naming the line"` (AC3) — `call("dangling_reference.jsonl", cwd)` → `{:error, ~s(facts file line 2: symbol.unit refers to unit "Missing.Module" that the file does not define.)}`.
   - `"a phase reported failed rejects the whole file"` (AC4) — `call("failed_phase.jsonl", cwd)` → `{:error, ~s(Cannot ingest the facts file: phase "beam" failed: compiled files are missing)}` and no run stored.
   - `"a skipped phase is stored with ok: true"` (AC4) — `call("valid_v1.jsonl", cwd)`; the data's only source has `"phases"` including `%{"name" => "beam", "status" => "skipped", "message" => "no compiled files", "counts" => %{}}`.
   - `"unknown record types and fields are stored with warnings"` (AC5) — `call("unknown_record_and_field.jsonl", cwd)` → `{:ok, %{data: data, warnings: [~s(ignored 1 record(s) of unknown type "coverage".), ~s(ignored unknown field "unit.arity_hint" (1 records).)]}}` and `data["counts"]["unit"] == 1`.
   - `"refuses a root with uncommitted changes"` (AC9) — write an untracked file into `root`; `call("valid_v1.jsonl", cwd)` → `{:error, "The root #{root} has uncommitted changes: ..."}` (assert `=~ "has uncommitted changes"`).
   - `"refuses a root that is not a git repository"` (AC9) — `root` replaced by a plain tmp dir (pass `%{"root" => plain}`) → `{:error, "The root #{plain} is not a git repository."}`.
   - `"refuses a repository with no commit yet"` (AC9) — `root` replaced by `Gamio.Test.Sandbox.git_repo_without_commit()` → `{:error, "The root #{root} has no commit yet."}`.
   - `"writes the store to the current directory by default and to --db when given"` (AC12) — first call without `db`: the store exists at `<cwd>/.gamio/facts.db`; a second call (new cwd, new root) with `%{"db" => other}` writes at `other` and not at the second cwd.
   - `"creates .gamio/.gitignore and keeps git status clean"` (AC10) — `cwd = root` (ingest into the repo itself); after the call, `File.read!(Path.join(root, ".gamio/.gitignore")) == "*\n"` and `System.cmd("git", ["status", "--porcelain"], cd: root)` returns `{"", 0}`.
   - `"errors on a missing facts file"` — `{:error, message} = Gamio.API.run("ingest", [Path.join(cwd, "nope.jsonl")], %{"cwd" => cwd, "root" => root})`; `assert message =~ ": no such file or directory."`.
   - `"errors on an unknown option"` — `%{"cwd" => cwd, "root" => root, "nope" => "1"}` → `{:error, ~s(Unknown option --nope for command "ingest".)}`.
   - `"takes the header.root as the recorded root and --root overrides it"` — `Gamio.API.run("ingest", [Gamio.Test.Sandbox.fixture("valid_v1.jsonl")], %{"cwd" => cwd})` → `{:error, "The root /tmp/gamio-fixture-root does not exist."}` (the fixture's root, which does not exist on this machine); `call("valid_v1.jsonl", cwd)` → the stored run's root is the override (query `SELECT root FROM runs` returns `[["<root>"]]`).

**Red check:** run `mix test test/gamio/commands/ingest_test.exs` after writing the tests and before the modules — the tests fail (the `ingest` command is not registered yet).
**Validate:** `mix test test/gamio/commands/ingest_test.exs`
**Expect:** exit 0, `16 tests, 0 failures`.
**If it fails:** most failures are message mismatches — the catalog strings are exact; also confirm the git check happens after parsing (a bad file wins over a bad root).

### Step 17 — The `collect` command

**Covers:** AC4, AC6, AC7, AC8, AC9, AC10, AC12
**Files:**
- create `lib/gamio/commands/collect.ex`
- edit `lib/gamio/api.ex` — add the `"collect"` clause
- create `test/gamio/commands/collect_test.exs`

**Do:**
1. Create `lib/gamio/commands/collect.ex` with the module `Gamio.Commands.Collect`, `@moduledoc` "The `collect` command: checks a clean repository, runs one extractor per language and stores one run of all the facts files." and:

```elixir
@spec run([String.t()], map(), keyword()) :: {:ok, map()} | {:error, String.t()}
def run(args, opts, adapters)
```

   Behavior, in order:
   - `with {:ok, opts} <- Gamio.Commands.Options.validate(opts, "collect", ["root", "language", "db"])`; `args == []` else `{:error, O3a}` with `COMMAND = "collect"`.
   - `cwd = opts["cwd"]`; `root = Path.expand(Map.get(opts, "root", cwd), cwd)`; `{:ok, sha} <- adapters[:git].ensure_clean(root)`.
   - `{:ok, languages} <- Gamio.Extract.detect(root, opts["language"])`; resolve executables — for each language in order, `{:ok, exe} = Gamio.Extract.executable(language)`, any error returned as-is.
   - `{:ok, %{paths: paths, dir: dir}} <- Gamio.Extract.Runner.start(executables, root)` where `executables` is the `{language, exe}` list in the same order.
   - From here the remaining work happens in a private `continue/…` so that `Gamio.Extract.Runner.cleanup(dir)` runs on every path: read each `{language, path}` with `Gamio.Facts.Reader.read/1` then `Gamio.Facts.parse/1`, keeping file order; parse errors are returned as-is. Then the failed-phase check with `P2` (same joining rule as ingest). Then `db_path = Map.get(opts, "db") || Path.join(root, ".gamio/facts.db")`; `ctx = Gamio.Context.new(db_path, adapters[:store], adapters[:git])`; `attrs` as in ingest; `adapters[:store].write_run(ctx, attrs, files)`.
   - `summary/4` and `source/1` are the same shape as ingest, extended so the top-level `"counts"` sums every file's `counts` per record type (all eight keys present) and `"sources"` lists one entry per file.
   - The final result is `{:ok, %{data: summary(run_id, root, sha, files), warnings: Enum.flat_map(files, & &1.warnings)}}`.
2. In `lib/gamio/api.ex`: add this clause directly above the `run(command, _args, _opts)` fallback (the `"ingest"` and guarded `"runs"` clauses stay untouched), and update the `@moduledoc` to say all three commands are registered:

```elixir
def run("collect", args, opts) do
  case Map.fetch(opts, "cwd") do
    {:ok, cwd} when is_binary(cwd) -> Gamio.Commands.Collect.run(args, opts, @adapters)
    _ -> {:error, "The working directory is missing from the options."}
  end
end
```
3. Create `test/gamio/commands/collect_test.exs` (`use ExUnit.Case`, no async — it changes `PATH`), with helpers: `with_path(bin_dir, fun)` that saves `PATH`, sets it to `bin_dir <> ":" <> Gamio.Test.Sandbox.path_with_git()` (or just `Gamio.Test.Sandbox.path_with_git()` when `bin_dir` is `nil`), calls `fun`, and restores `PATH` in `on_exit`; `call(root, opts \\ %{})` = `Gamio.API.run("collect", [], Map.merge(%{"cwd" => root, "root" => root}, opts))`; marker files are created with `File.write!(Path.join(root, "mix.exs"), "defmodule Sample do end\n")` and `File.write!(Path.join(root, "go.mod"), "module sample\n")`. Tests:
   - `"fails naming the executable when go.mod has no extractor"` (AC6) — a clean repo with `File.write!(Path.join(root, "go.mod"), "module x\n")`, hermetic PATH without extractors → `{:error, "No extractor for go: gamio-extract-go was not found on PATH."}`.
   - `"names the markers when the directory has none"` (AC6) — a clean repo with no markers → `{:error, "No supported language found in #{root}: looked for mix.exs (elixir) and go.mod (go)."}`.
   - `"fails whole when one language has no extractor"` (AC6) — a repo with `mix.exs` and `go.mod`, and a fake `gamio-extract-elixir` on the hermetic PATH (`body = "#!/bin/sh\nexit 0\n"`) but no `gamio-extract-go` → `with_path(bin, fn -> {:error, message} = call(root); assert message == "No extractor for go: gamio-extract-go was not found on PATH." end)`.
   - `"looks for gamio-extract-elixir for a mix.exs and stores the run when it exits 0"` (AC7) — a repo with `mix.exs`; `fixture = Gamio.Test.Sandbox.fixture("valid_v1.jsonl")`; `body = "#!/bin/sh\ncat #{fixture} > \"$4\"\nexit 0\n"`; `exe = Gamio.Test.Sandbox.write_executable(bin, "gamio-extract-elixir", body)`; `with_path(bin, fn -> {:ok, %{data: data}} = call(root); assert data["run_id"] == 1; assert data["counts"]["unit"] == 2; assert File.exists?(Path.join(root, ".gamio/facts.db")) end)`.
   - `"fails with the captured output when the extractor exits non-zero and stores nothing"` (AC8) — `exe = Gamio.Test.Sandbox.write_executable(bin, "gamio-extract-elixir", "#!/bin/sh\necho boom: no such tool >&2\nexit 3\n")`; `with_path(bin, fn -> {:error, message} = call(root); assert message == "The extractor for \"elixir\" (#{exe}) exited with status 3: boom: no such tool"; refute File.exists?(Path.join(root, ".gamio/facts.db")) end)`.
   - `"refuses a dirty tree and runs no extractor"` (AC9) — a repo with `mix.exs` and an untracked `scratch.ex`, plus the fake extractor on PATH; `call(root)` → `{:error, "The root #{root} has uncommitted changes: scratch.ex."}` (the git error, not the extractor message).
   - `"refuses a directory that is not a repository"` (AC9) — `call(plain_tmp_dir)` → `{:error, "The root #{dir} is not a git repository."}`.
   - `"refuses a repository with no commit"` (AC9) — `call(Gamio.Test.Sandbox.git_repo_without_commit())` → `{:error, "The root #{dir} has no commit yet."}`.
   - `"writes the store under the root by default and honors --db"` (AC12) — with the fake extractor: default → `<root>/.gamio/facts.db` exists; a second run with `%{"db" => other}` → `other` exists and the default path of the second root does not.
   - `"creates .gamio/.gitignore and keeps git status clean"` (AC10) — after the successful run, `File.read!(Path.join(root, ".gamio/.gitignore")) == "*\n"` and `git status --porcelain` in `root` prints nothing.
   - `"a phase reported failed rejects the collect"` (AC4) — `fixture = Gamio.Test.Sandbox.fixture("failed_phase.jsonl")`; `body = "#!/bin/sh\ncat #{fixture} > \"$4\"\nexit 0\n"`; `exe = Gamio.Test.Sandbox.write_executable(bin, "gamio-extract-elixir", body)`; `with_path(bin, fn -> {:error, message} = call(root); assert message == ~s(Cannot collect: phase "beam" failed: compiled files are missing); refute File.exists?(Path.join(root, ".gamio/facts.db")) end)`.
   - `"errors on an unknown option"` — `call(root, %{"nope" => "1"})` → `{:error, ~s(Unknown option --nope for command "collect".)}`.
   - `"errors on an invalid --language"` — `call(root, %{"language" => "Go!"})` → `{:error, ~s(Option --language needs a lower-case language id, got "Go!".)}`.

**Red check:** run `mix test test/gamio/commands/collect_test.exs` after writing the tests and before the modules — the tests fail (the `collect` command is not registered yet).
**Validate:** `mix test test/gamio/commands/collect_test.exs`
**Expect:** exit 0, `13 tests, 0 failures`.
**If it fails:** confirm the git check runs before detection and before any extractor — a dirty-tree error must win over a missing-extractor error.

### Step 18 — Native library loading and the escript

**Covers:** AC11
**Files:**
- edit `mix.exs` — add `include_priv_for: [:exqlite]` to the escript options
- create `lib/gamio/interface/native_libs.ex`
- edit `lib/gamio/interface/cli.ex` — `main/1` calls the loader first
- create `test/gamio/interface/native_libs_test.exs`

**Do:**
1. In `mix.exs`, change `escript: [main_module: Gamio.Interface.CLI],` to `escript: [main_module: Gamio.Interface.CLI, include_priv_for: [:exqlite]],`.
2. Create `lib/gamio/interface/native_libs.ex` with the module `Gamio.Interface.NativeLibs`, `@moduledoc` "Extracts exqlite from the escript to a versioned directory under the user cache and points the code path at it, before the store is first opened (decision D-12). A no-op when exqlite is already on disk." and:

```elixir
@version Mix.Project.config()[:version]

@spec ensure() :: :ok | {:error, String.t()}
def ensure

@spec target_dir() :: String.t()
def target_dir

@spec archive_section([{term(), binary()}]) :: {:ok, binary()} | {:error, String.t()}
def archive_section(sections)

@spec extract(binary(), String.t()) :: :ok | {:error, String.t()}
def extract(archive, target)
```

   Behavior:
   - `ensure/0`: when `exqlite_on_disk?/0` (below) → `:ok`; otherwise `with {:ok, script} <- script_path(), {:ok, archive} <- read_archive(script), :ok <- extract(archive, target_dir()), :ok <- replace_code_path(target_dir())`.
   - `exqlite_on_disk?/0` (private): `case :code.which(Exqlite.Sqlite3) do path when is_list(path) -> File.exists?(path); _ -> false end` — this checks the code path without loading the module, so under `mix test` (exqlite on disk) it is `true` and under the escript (the beam inside the archive) it is `false`.
   - `script_path/0` (private): `case :escript.script_name() do path when is_binary(path) or is_list(path) -> {:ok, to_string(path)}; _ -> {:error, N1} end`.
   - `read_archive/1` (private): `{:ok, sections} = :escript.extract(String.to_charlist(script), [])` → `archive_section(sections)`; an escript error → `{:error, N2}`.
   - `archive_section/1`: the first `{_name, bin}` whose `bin` starts with `<<0x50, 0x4B, 0x03, 0x04>>` → `{:ok, bin}`; none → `{:error, N2}`.
   - `target_dir/0`: `Path.join(to_string(:filename.basedir(:user_cache, "gamio")), "exqlite-" <> to_string(@version))`.
   - `extract(archive, target)`: when `File.dir?(Path.join(target, "exqlite/priv"))` → `:ok`. Otherwise: `{:ok, entries} = :zip.list_dir(archive)`; `names = for {name, _info} <- entries, List.starts_with?(name, ~c"exqlite/"), do: name`; `names == []` → `{:error, N3}`; `parent = Path.dirname(target)`; `File.mkdir_p!(parent)`; `tmp = target <> ".tmp-" <> Integer.to_string(System.unique_integer([:positive, :monotonic]))`; `File.mkdir_p!(tmp)`; `:zip.extract(archive, [{:file_list, names}, {:cwd, String.to_charlist(tmp)}])` — on `{:ok, _}`, set every entry of `File.ls!(Path.join(tmp, "exqlite/priv"))` to mode `0o755` with `File.chmod/2` (ignore results), then `File.rename(tmp, target)` → `:ok` → `:ok`; `{:error, :eexist}` → `File.rm_rf!(tmp)` then `:ok` (another process won); any other `{:error, reason}` → `File.rm_rf!(tmp)` then `{:error, N4}` with `REASON = inspect(reason)`.
   - `replace_code_path/1` (private): `ebin = Path.join(target, "exqlite/ebin")`; `case :code.replace_path(:exqlite, String.to_charlist(ebin)) do true -> if File.dir?(Path.join(target, "exqlite/priv")), do: :ok, else: {:error, N6 with PRIV = Path.join(target, "exqlite/priv")}; _ -> {:error, N5 with EBIN = ebin} end`.
3. In `Gamio.Interface.CLI`, change `main/1` to:

```elixir
def main(argv) do
  {json, status} =
    case Gamio.Interface.NativeLibs.ensure() do
      :ok -> run(argv)
      {:error, message} -> {Jason.encode!(%{"ok" => false, "error" => message}), 1}
    end

  IO.puts(json)
  System.halt(status)
end
```

4. Create `test/gamio/interface/native_libs_test.exs` (`use ExUnit.Case, async: true`), `alias Gamio.Interface.NativeLibs`:
   - `"ensure/0 is a no-op when exqlite is on disk"` — `assert NativeLibs.ensure() == :ok`.
   - `"target_dir/0 points under the user cache for this Gamio version"` — `assert NativeLibs.target_dir() == Path.join(to_string(:filename.basedir(:user_cache, "gamio")), "exqlite-" <> to_string(Mix.Project.config()[:version]))`.
   - `"archive_section/1 picks the zip section"` — build `{:ok, {_, bin}} = :zip.create(~c"mem.zip", [{~c"a.ex", "x"}], [:memory])`; `NativeLibs.archive_section([{~c"other", "not a zip"}, {~c"archive", bin}])` → `{:ok, bin2}` where `bin2 == bin`; and `NativeLibs.archive_section([{~c"other", "not a zip"}])` → `{:error, "Cannot load exqlite: the escript has no archive section."}`.
   - `"extract/2 writes the exqlite tree with executable priv files and ignores other entries"` — build `{:ok, {_, bin}} = :zip.create(~c"mem.zip", [{~c"exqlite/ebin/exqlite.app", ~c"app"}, {~c"exqlite/priv/sqlite3_nif.so", "nif"}, {~c"other.ex", "y"}], [:memory])`; `target = Path.join(Sandbox.tmp_dir(), "out")`; `:ok = NativeLibs.extract(bin, target)`; assert `File.read!(Path.join(target, "exqlite/ebin/exqlite.app")) == "app"`, `File.read!(Path.join(target, "exqlite/priv/sqlite3_nif.so")) == "nif"`, `refute File.exists?(Path.join(target, "other.ex"))`, and the stat mode of the nif file has the owner-execute bit (`0o100` banded with `File.stat!/2`'s mode is non-zero); then `:ok = NativeLibs.extract(bin, target)` (already extracted).

**Red check:** run `mix test test/gamio/interface/native_libs_test.exs` after writing the tests and before the module — it fails with `module Gamio.Interface.NativeLibs is not loaded`.
**Validate:** `mix test test/gamio/interface/native_libs_test.exs && mix escript.build && DB="$(mktemp -d)/empty.db" && : > "$DB" && ./gamio runs --db "$DB"`
**Expect:** exit 0 with `4 tests, 0 failures`, then the escript prints one JSON document with `"ok":true` and `"runs":[]`.
**If it fails:** the unit tests fail on zip option or mode details — check `:zip.create/3` with `[:memory]` and the `0o100` mode assertion; the escript fails on extraction — confirm `include_priv_for` is set, then re-read the spike notes in the product doc and report.

### Step 19 — CI installs git and proves the store opens

**Covers:** AC11 (CI)
**Files:**
- edit `.github/workflows/ci.yml`
- edit `.gitignore`

**Do:**
1. In `.github/workflows/ci.yml`, after the `Install Hex and Rebar` step, add:

```yaml
      - name: Install git
        run: |
          command -v git >/dev/null || (apt-get update -y && apt-get install -y --no-install-recommends git)
          git --version | head -n 1
```

   And after the `The escript answers with one JSON document` step, add:

```yaml
      - name: The escript opens the store with exqlite
        run: |
          DB="$(mktemp -d)/empty.db"
          : > "$DB"
          ./gamio runs --db "$DB" > gamio-store.json
          grep -q '"ok":true' gamio-store.json
          grep -q '"runs":\[\]' gamio-store.json
```

2. In `.gitignore`, add the line `/.gamio/` after the `/gamio` entry.

**Validate:** `grep -n "Install git" .github/workflows/ci.yml && grep -n "The escript opens the store with exqlite" .github/workflows/ci.yml && grep -n "/.gamio/" .gitignore`
**Expect:** three lines print.
**If it fails:** check the YAML indentation (six spaces for step names, ten for `run:` body lines) and that the new `.gitignore` line is exactly `/.gamio/`.

### Step 20 — Update architecture.md

**Covers:** docs
**Files:**
- edit `.opencode/docs/architecture.md`
- edit `.opencode/docs/features/README.md`

**Do:** make exactly these edits.
1. §1 status table: replace the row `| Facts file reader, facts store and runs (\`ingest\`, \`collect\`, \`runs\`) | not started |` with `| Facts file reader, facts store and runs (\`ingest\`, \`collect\`, \`runs\`) | built |`.
2. §1, the "Last reconciled" line: replace `- Last reconciled: 2026-12-10, at commit \`6a46905\` plus the escript, Mix task and language-neutral changes of that day (decisions D-10 to D-14).` with `- Last reconciled: 2026-12-11, at commit \`940351e\` plus feature 001 (the facts reader, the store and the \`ingest\`, \`collect\` and \`runs\` commands).`
3. §2, the note after the command list: replace `CI also runs the built escript once to prove it prints one JSON document and exits with status 1 on an unknown command.` with `CI also runs the built escript to prove it prints one JSON document and exits with status 1 on an unknown command, and that it opens the store through the extracted exqlite library.`
4. §3 "Target domain": after the `Gamio.Context` bullet, add `- \`Gamio.Commands.Collect\`, \`Gamio.Commands.Ingest\`, \`Gamio.Commands.Runs\` — one module per command, under \`lib/gamio/commands/\`; \`Gamio.Commands.Options\` validates their options.` Replace the `Gamio.Context` bullet's last sentence `File: \`lib/gamio/context.ex\` (feature 001).` with `File: \`lib/gamio/context.ex\`. It also carries the port implementations (\`store\`, \`git\`) wired by \`Gamio.API\`.`
5. §3 "Facts file": replace the bullet's last sentence `File: \`lib/gamio/facts.ex\`.` with `File: \`lib/gamio/facts.ex\`; \`Gamio.Facts.Reader\` (\`lib/gamio/facts/reader.ex\`) reads the file from disk.`
6. §3 "Facts store": replace `which holds the migrations, the batch writer and the read-only reader.` with `which holds \`Gamio.Store.SQLite\` (the adapter), \`Schema\` (the migrations), \`Writer\` (the batch writer) and \`Reader\` (the read-only reader).` And in the tables sentence, after \`phase_results\`, add \`phase_counts\`, \`source_toolchains\`, and after \`units\`, add \`unit_attributes\`,.
7. §3 "Ports": add a bullet after the \`Gamio.FactStore\` bullet: `- \`Gamio.Git\` — implemented by \`Gamio.Git.CLI\`, which runs the \`git\` program with argument lists, an explicit working directory and a 10-second timeout (feature 001 reads HEAD and checks cleanliness; feature 006 reads history).`
8. §4 table: after the "Output contract and API" row, add `| Command use cases | \`lib/gamio/commands/\` | One module per command: owns its options, store-path rule and orchestration; depends on behaviours, never on concrete adapters; builds \`Gamio.Context\` |`. Replace the "Facts file reader" row's location and rule cells with `\`lib/gamio/facts.ex\`, \`lib/gamio/facts/reader.ex\`` and `\`Gamio.Facts\` is pure decoding and validation; \`Gamio.Facts.Reader\` is the only reader of facts files on disk`. Replace the "SQLite store" rule cell with `The only place that references \`Exqlite\`. The adapter, the migrations, the batch writer and the read-only reader live here`. After the "Query guard and builder" row, add `| Git | \`lib/gamio/ports/git.ex\` (behaviour), \`lib/gamio/git/cli.ex\` (adapter) | Runs \`git\` with argument lists, an explicit working directory, captured output and a timeout; the only place that runs git |`. Replace the "Test helpers" rule cell `None today; shared helpers go here` with `\`Gamio.Test.Sandbox\` generates temporary directories and git repositories; tests that change \`PATH\` are \`async: false\``.
9. §5 Elixir specifics: replace the sentence `The directories that may reference them are \`lib/gamio/extract/\` (\`File\`, \`System.cmd\`), \`lib/gamio/store/sqlite/\` (\`Exqlite\`, \`File\`) and \`lib/gamio/interface/\`, which builds the context at the edge.` with `The places that may reference them are \`lib/gamio/extract/\` (\`File\`, \`System.cmd\`), \`lib/gamio/store/sqlite/\` (\`Exqlite\`, \`File\`), \`lib/gamio/git/\` (\`System.cmd\`, \`File\`), \`lib/gamio/facts/reader.ex\` (\`File\`) and \`lib/gamio/interface/\`. \`Gamio.API\` resolves the store path and wires the adapters into \`Gamio.Context\`.`
10. §5 Elixir specifics: replace the sentence `JSON is encoded at the interface edge with \`Jason.encode!/1\`; there is no wrapper module (decision D-9), and no other module calls \`Jason\`.` with `Jason is called in exactly three modules: \`Gamio.Facts\` decodes facts-file lines, \`Gamio.Store.SQLite.Writer\` encodes the JSON rows of \`unit_attributes\`, and the interface edge encodes the output document (decision D-9). No other module calls \`Jason\`.`
11. §5 Elixir specifics: replace `Each collection phase is one transaction, and foreign keys are enforced (\`PRAGMA foreign_keys=ON\`) — \`AUDIT.md\` findings F-202 and F-203.` with `Each run is ingested in one transaction, and foreign keys are enforced (\`PRAGMA foreign_keys=ON\`) — \`AUDIT.md\` findings F-202 and F-203. Booleans are stored as 1/0.`
12. §6 command surface: in the `collect` row, replace the key-parameters cell with `\`root\` (default: the current directory), \`language\` (default: detected), \`db\` (default: \`<root>/.gamio/facts.db\`); \`phases\` and \`include_deps\` arrive with feature 002`. In the `ingest` row, replace it with `\`file\`, \`root\` (overrides the file's \`header.root\`), \`db\` (default: \`<cwd>/.gamio/facts.db\`)`. In the `runs` row, replace it with `\`limit\` (default 20), \`db\` (default: \`<cwd>/.gamio/facts.db\`)`.
13. §7: replace `Coverage (the \`Total\` line of \`mix test --cover\`, 78.57% on 2026-12-10: \`main/1\` halts the VM and is covered by CI's escript step instead) does not go down` with `Coverage (the \`Total\` line of \`mix test --cover\`, NN.NN% on 2026-12-11: \`main/1\` halts the VM and is covered by CI's escript step instead) does not go down` where `NN.NN` is the number you read from the \`Total\` line of \`mix test --cover\` after step 19. Replace the final sentence `Today's suite: 6 tests in \`test/gamio/\` — \`api\` and \`interface/cli\` — plus the golden file \`test/golden/cli_unknown_command.json\`, compared after decoding.` with `Today's suite: NNN tests under \`test/gamio/\` and \`test/support/\`, plus the golden file \`test/golden/cli_unknown_command.json\`, compared after decoding; the command, store and git tests build temporary repositories and set a hermetic \`PATH\` when an extractor must be missing.` where `NNN` is the number \`mix test\` reports.
14. §8: in the "Writes outside the store" bullet, replace `only the extracted exqlite library in the user cache directory (decision D-12) and the temporary directory holding the Elixir extractor's sources and the facts file, removed after ingestion.` with `only the extracted exqlite library in the user cache directory (decision D-12), the \`.gamio/\` directory Gamio creates in the analysed project's root (holding the store and a self-ignoring \`.gitignore\`), and the temporary directory holding the facts files, removed after ingestion.`
15. §8: in the "External programs" bullet, replace `the target's \`mix\` (the Elixir extractor, feature 002), external \`gamio-extract-<language>\` programs (decision D-13) and git (feature 006).` with `git (feature 001 reads HEAD and checks cleanliness, feature 006 reads history), the target's \`mix\` (the Elixir extractor, feature 002) and external \`gamio-extract-<language>\` programs (decision D-13).`
16. `.opencode/docs/features/README.md`: in the "Contents" table, in the `001-facts-store-and-runs.md` row, replace the build-doc cell `—` with `\`../builds/001-facts-store-and-runs.md\`` and the status cell `outline` with `draft`.

**Validate:** `grep -n "facts store and runs (\`ingest\`, \`collect\`, \`runs\`) | built" .opencode/docs/architecture.md && grep -n "Command use cases" .opencode/docs/architecture.md && grep -n "Gamio.Git\` — implemented by" .opencode/docs/architecture.md && grep -n "Jason is called in exactly three modules" .opencode/docs/architecture.md && grep -n "Each run is ingested in one transaction" .opencode/docs/architecture.md && grep -n "Install git" .github/workflows/ci.yml && grep -n "001-facts-store-and-runs.md\` | \`../builds/001-facts-store-and-runs.md\`" .opencode/docs/features/README.md`
**Expect:** every line prints.
**If it fails:** the surrounding text changed since planning — report the exact surrounding lines instead of guessing.

## 5. Final validation

Run every check in order after the last step. All must pass. Paste the
summary line of each.

| # | Command | Expect |
| --- | --- | --- |
| 1 | `mix format --check-formatted` | exit 0 |
| 2 | `mix compile --warnings-as-errors` | exit 0 |
| 3 | `mix credo --strict` | exit 0 |
| 4 | `mix test` | exit 0, `0 failures` |
| 5 | `mix test --cover` | the `Total` line is not below 78.57% |
| 6 | `mix escript.build` | exit 0, `./gamio` exists |
| 7 | `DB="$(mktemp -d)/empty.db" && : > "$DB" && ./gamio runs --db "$DB"` | exit 0, one JSON document with `"ok":true` and `"runs":[]` |
| 8 | `./gamio __no_such_command__` | exit 1, one JSON document with `"ok":false` and `"error"` |
| 9 | `mix docs` | exit 0, `doc/index.html` exists |
| 10 | `grep -rn "String.to_atom" lib/` | prints no lines |
| 11 | `grep -rn "try do" lib/gamio/commands lib/gamio/facts.ex lib/gamio/store` | prints no lines |

Acceptance criteria. Each one must be proven by a check that passed. Same
mapping as the product doc §3, with the exact commands.

| AC | Proven by | Command | Expect |
| --- | --- | --- | --- |
| AC1 | ingest test | `mix test test/gamio/commands/ingest_test.exs` | exit 0, `16 tests, 0 failures` |
| AC2 | writer + ingest tests | `mix test test/gamio/store/sqlite/writer_test.exs test/gamio/commands/ingest_test.exs` | exit 0 |
| AC3 | ingest tests | `mix test test/gamio/commands/ingest_test.exs` | exit 0 |
| AC4 | ingest + collect tests | `mix test test/gamio/commands/ingest_test.exs test/gamio/commands/collect_test.exs` | exit 0 |
| AC5 | ingest test | `mix test test/gamio/commands/ingest_test.exs` | exit 0 |
| AC6 | collect tests | `mix test test/gamio/commands/collect_test.exs` | exit 0 |
| AC7 | collect test | `mix test test/gamio/commands/collect_test.exs` | exit 0 |
| AC8 | collect + runner tests | `mix test test/gamio/commands/collect_test.exs test/gamio/extract/runner_test.exs` | exit 0 |
| AC9 | collect + ingest + git tests | `mix test test/gamio/commands/collect_test.exs test/gamio/commands/ingest_test.exs test/gamio/git/cli_test.exs` | exit 0 |
| AC10 | collect + ingest tests | `mix test test/gamio/commands/collect_test.exs test/gamio/commands/ingest_test.exs` | exit 0 |
| AC11 | loader tests, escript smoke, CI file | `mix test test/gamio/interface/native_libs_test.exs && mix escript.build && DB="$(mktemp -d)/empty.db" && : > "$DB" && ./gamio runs --db "$DB"` and `grep -n "The escript opens the store with exqlite" .github/workflows/ci.yml` | tests exit 0, smoke prints `"ok":true` with `"runs":[]`, grep prints; human check: CI green after the pull request opens |
| AC12 | collect + ingest tests | `mix test test/gamio/commands/collect_test.exs test/gamio/commands/ingest_test.exs` | exit 0 |
| AC13 | runs test | `mix test test/gamio/commands/runs_test.exs` | exit 0 |
| AC14 | runs test | `mix test test/gamio/commands/runs_test.exs` | exit 0 |
| AC15 | runs test | `mix test test/gamio/commands/runs_test.exs` | exit 0 |
| AC16 | runs test | `mix test test/gamio/commands/runs_test.exs` | exit 0 |
| AC17 | ingest test | `mix test test/gamio/commands/ingest_test.exs` | exit 0 |
