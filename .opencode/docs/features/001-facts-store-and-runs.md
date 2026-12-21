# Feature: 001 — Facts store and runs

<!--
File name: .opencode/docs/features/001-facts-store-and-runs.md (NNN allocated by
init-context when it drafted the feature).
Expanded in place by plan-feature from the init-context outline: the outline's
intent, roles, stories and candidate criteria became §1, corrected where the
interviews of 2026-12-11 corrected them. This file is never renumbered and
never deleted.
-->

**Status:** done
**Author:** plan agent, approved by Luis Ezcurdia
**Date:** 2026-12-11
**Architecture version:** commit 940351e of `.opencode/docs/architecture.md`
**Build doc:** `.opencode/docs/builds/001-facts-store-and-runs.md`

---

## 1. Product requirements

### 1.1 Problem

Agents need the facts they collect to stay trustworthy over time, and the tool
that came before destroyed them on every new collection. Because of that, an
agent cannot compare a project before and after a change, cannot tell whether
its facts still describe the repository, and falls back to re-reading source.
Feature 001 gives Gamio a SQLite store with a versioned, language-neutral
schema in which every collection is a new run that never changes an earlier
one. Facts enter it only through a facts file (`../facts-format.md`), so this
feature builds the reader of that file, the `ingest` command that stores one,
the `collect` command that finds and runs the extractors for a project's
languages, and the `runs` command. It also makes the escript able to open
SQLite. Feature 002 delivers the first extractor (Elixir); features 003 to 006
read the store.

### 1.2 Users and roles

- Owner (the developer or architect) — may run `collect` and `ingest`, the only
  commands that write, and `runs`.
- Ordinary member (the AI coding agent) — the same, on the owner's behalf.
- Outsider — nothing: there are no accounts and no network access.
- Unauthenticated visitor — nothing: Gamio is a local command.

### 1.3 User stories

- As an agent, I want each collection saved as a new snapshot that leaves
  earlier snapshots untouched, so that I can compare the project before and
  after a change.
- As an agent, I want `collect` to report the status of every phase of every
  extractor, so that I can tell whether the facts are complete instead of
  assuming they are.
- As an extractor author, I want to hand Gamio a facts file with `ingest`, so
  that I can support a new language without changing Gamio.
- As an agent, I want a list of past runs with the commit each was taken at,
  so that I can tell whether my facts are stale.
- As an agent, I want a clear error when there is no store, so that I know to
  run `collect` first.
- As an agent, I want `collect` to name the extractor it could not run, so
  that I know exactly what to install.

### 1.4 Acceptance criteria

1. Given a valid facts file and a clean repository, when `gamio ingest FILE`
   runs, then it exits 0, `data` reports the new run id and the counts per
   record type, and the store holds every group, group edge, unit, symbol,
   edge, edge kind, phase and unresolved record of the file.
2. Given a store holding run 1, when a second file is ingested or `collect`
   runs again, then the store holds run 2 and every row of run 1 is unchanged.
3. Given a facts file whose `schema_version` is unknown, a record that misses
   a required field, or a record that references a unit or group the file does
   not define, when `gamio ingest` runs, then the answer is `ok: false` naming
   the version or the line number, nothing from that file is stored, and the
   store is unchanged.
4. Given a facts file with a phase whose status is `failed`, when `collect` or
   `ingest` runs, then the answer is `ok: false` with exit status 1, the
   message names every failed phase and its message, and nothing is stored.
   Given a phase whose status is `skipped`, then the run is stored, the answer
   is `ok: true`, and the phase's status and message are part of the result.
5. Given a facts file with a record type or a field the reader does not know,
   when it is ingested, then the run is stored, the answer is `ok: true`, and
   the answer warns about what was ignored.
6. Given a directory with a `go.mod` and no `gamio-extract-go` on `PATH`, when
   `gamio collect --root DIR` runs, then the answer is `ok: false` naming the
   executable it looked for. Given a directory with no known marker file, the
   message names the markers it looked for. Given a directory with several
   languages of which one has no runnable extractor, the whole `collect`
   fails and nothing is stored.
7. Given a directory with a `mix.exs` before feature 002, when
   `gamio collect --root DIR` runs, then it looks for `gamio-extract-elixir`
   on `PATH`; when that is absent the answer is `ok: false` naming it, and
   when it is present and exits 0 the run is stored.
8. Given an extractor that exits with a status other than 0, when `collect`
   runs it, then the answer is `ok: false` with the extractor's captured
   output in the message, and no run is stored.
9. Given a root that has uncommitted changes, is not a git repository, or is a
   repository with no commit yet, when `collect` or `ingest` runs on it, then
   the answer is `ok: false` with a message naming the root and the cause,
   nothing is stored, and no extractor is run.
10. Given a `collect` or `ingest` that created the store directory, then
    `.gamio/.gitignore` exists containing `*`, and `git status --porcelain` in
    the project root prints nothing: the database never dirties the tree and
    cannot be committed.
11. Given the escript built with `mix escript.build`, when a command opens the
    store, then exqlite's native library loads from the user cache directory,
    on every CI row.
12. Given no `--db`, when `collect` runs, then the store is written at
    `<root>/.gamio/facts.db`; when `ingest` or `runs` runs, then it is read or
    written at `<cwd>/.gamio/facts.db`. Given `--db PATH`, then `PATH` is used
    instead.
13. Given a store with runs, when `gamio runs` runs, then each run shows its
    id, its start and finish times, its root, its git SHA, its languages and
    whether it is stale, newest first, and the answer reports the total number
    of runs.
14. Given a run, when `runs` lists it, then it is stale when its git SHA
    differs from the HEAD of the root the run records; when that HEAD cannot
    be read, `stale` is `null` and the answer carries one warning naming the
    root and the reason; uncommitted changes never affect it.
15. Given no store at the chosen path, when a command other than `collect` or
    `ingest` runs, then the answer is `ok: false` naming the path and saying
    to run `gamio collect` first. Given a file at the path that has tables but
    is not a Gamio store, then the answer is `ok: false` saying it is not a
    Gamio store.
16. Given an empty store, when `gamio runs` runs, then the answer is
    `ok: true` with an empty runs list.
17. Given the same facts file ingested twice, when the two runs are compared,
    then they hold identical facts.

### 1.5 Out of scope

- Any extractor. The Elixir extractor is feature 002; its cross-reference
  phase is feature 004 and its importers feature 005. Git history is feature
  006.
- Every read command except `runs`. `describe`, `query`, `find`, `module` and
  `graph` are feature 003; `analyze` is feature 004.
- Changing, replacing or deleting an existing run, from any command.
- Collecting from a dirty working tree or from a directory that is not a
  repository with at least one commit: the writers refuse.
- Partial runs from a mixed-language project: one missing extractor fails the
  whole `collect`.
- The `phases` and `include_deps` parameters of `collect`, which the version 1
  extractor protocol does not carry; feature 002 adds them with the Elixir
  extractor.
- A `--timeout` flag: the runner's timeouts are fixed (600 seconds for an
  extractor, 10 seconds for git) and a later feature can expose them.
- Any line in the project's own `.gitignore`; Gamio writes only
  `.gamio/.gitignore`, and only when it created that directory itself.
- Running the target project's test suite.
- Shipping an extractor for any language other than Elixir.

### 1.6 Open questions resolved

| # | Question | Answer |
| --- | --- | --- |
| Q1 | Where does the facts database live when `--db` is not given? | Inside the project at `<root>/.gamio/facts.db`; Gamio creates that directory. |
| Q2 | What does `collect` answer when a detected language has no runnable extractor? | The whole `collect` fails with `ok: false` naming the language and the executable, and nothing is stored. For `elixir`, runnable means `gamio-extract-elixir` on `PATH` until feature 002 ships the built-in one. |
| Q3 | What does `runs` answer when the project's current HEAD cannot be read? | `ok: true`; every run's `stale` is `null` and the answer carries one warning naming the root and the reason. |
| Q4 | What do `collect` and `ingest` answer when a facts file reports a phase as `failed`? | Nothing is stored: `ok: false`, exit status 1, the message names every failed phase and its message. A `skipped` phase stores the run with `ok: true`. |
| Q5 | How does `gamio ingest FILE` decide which project root the store belongs to? | The current working directory: `.gamio/facts.db` of the directory the caller stands in, unless `--db` is given. `header.root` does not choose the path. |
| Q6 | Which directory does `runs` read the current HEAD from? | The root the run records (`--root` for `collect`, `header.root` for `ingest`), so a run is always compared against the project it describes. |
| Q7 | Do uncommitted changes affect staleness? | Yes, by design: the writers refuse a dirty tree entirely, and `stale` itself compares SHAs only. |
| Q8 | What does `runs` answer on a store that holds no run? | `ok: true` with an empty list; the "no run yet" error belongs to the commands that need a run, which arrive in feature 003. |
| Q9 | Which commands refuse on a dirty working tree? | Only the writers, `collect` and `ingest`; read commands are unaffected. |
| Q10 | What exactly counts as dirty, and how does the store stay out of the check? | `git status --porcelain` must print nothing, so untracked files count. Gamio writes `.gamio/.gitignore` containing `*` when it creates the store directory, so the database can never dirty the tree; files the project already ignores never count. |
| Q11 | Which directory must be a clean repository when ingesting? | `header.root`, overridable with `--root DIR`; the store still goes to the current directory unless `--db` is given. |
| Q12 | What do the writers do when the root is not a repository, or has no commit? | Refuse, exactly like a dirty tree, with a message naming the root and the cause. |
| E1 | Where do warnings sit in the answer? | Top-level `warnings` key, omitted when the list is empty; `Gamio.API.run/3` keeps `{:ok, value}` and `value` becomes a map with `:data` and `:warnings`. |
| E2 | What does the reader do with a duplicate natural key, or an edge kind no `edge_kind` record declares? | Both reject the whole file with a message naming the line number; both rules are written into `facts-format.md` section 3, which becomes final for version 1. |
| E3 | How does the store keep `unit.attributes`, `phase.counts` and the toolchain? | Hybrid: `phase_counts` and `source_toolchains` are plain child tables with type-checked values; `unit_attributes` holds scalars and lists of scalars as rows and anything else as one JSON text row with recursively sorted keys. The "no other module calls Jason" rule is amended to name the three modules that may call it. |
| E4 | How do commands register with `Gamio.API.run/3`? | One module per command under `lib/gamio/commands/`; the API dispatches and passes the adapters; each command owns its options, its store-path rule and its orchestration. |

---

## 2. Design decisions

Plain language. Exact paths, signatures, columns and messages are in the build
doc.

### 2.1 Design considered

**Command registration.** Option A: one module per command (`Gamio.Commands.*`)
with `Gamio.API.run/3` as the dispatcher and composition root. Option B:
public functions inside `Gamio.API`. Chosen: A, because design rule 10 keeps
the command definition behind `Gamio.API` while the API stays a thin seam, and
each later feature adds one module instead of growing the API.

**Warnings.** Option A: a top-level `warnings` key, omitted when empty, with
the API returning `{:ok, %{data: ..., warnings: [...]}}`. Option B: warnings
inside `data`. Chosen: A, because design rule 4 names warnings as a key a
feature adds to the map, and `data` stays data.

**Strict reading.** Option A: a duplicate natural key or an undeclared edge
kind rejects the whole file. Option B: both become warnings. Chosen: A, because
design rule 3 says facts are never dropped silently, and the store's primary
keys then can never be violated.

**JSON-valued fields.** Option A: JSON text columns. Option B: child tables
only, which leaves nested `attributes` values homeless. Chosen: the hybrid —
`phase_counts` and `source_toolchains` as plain child tables, `unit_attributes`
rows for scalars and lists of scalars, and one JSON text row for anything else,
with recursively sorted keys, so nothing is rejected for its shape and the
tables stay queryable.

**Decided from the code and `architecture.md`:**

- **Store.** One SQLite file, `meta` holds `schema_version` 1; natural-key
  primary keys on every fact table; foreign keys enforced
  (`PRAGMA foreign_keys=ON`); one transaction per run; booleans stored as 1/0
  (exqlite binds `true` as the text `"true"`); timestamps ISO 8601 UTC. The
  reader opens with `mode: :readonly`; a missing file, a file with tables but
  no `meta`, and a `meta` with a newer version each get their own message. The
  writer creates the store directory and, only when it created it and it is
  named `.gamio`, writes `.gamio/.gitignore` containing `*`.
- **Reader split.** `Gamio.Facts.parse/1` is pure; `Gamio.Facts.Reader.read/1`
  does the file input, so the pure module never touches `File`.
- **Git.** `Gamio.Git` is a behaviour in `lib/gamio/ports/`, implemented by
  `Gamio.Git.CLI`, which runs `git rev-parse --is-inside-work-tree`,
  `git rev-parse --verify HEAD` and `git status --porcelain` with argument
  lists, an explicit working directory and a 10-second timeout; the check
  covers the whole repository that contains the root. The adapter returns
  short reasons and the commands compose the sentences.
- **Extractors.** Detection order `mix.exs` then `go.mod`; `--language` must
  match a lower-case id and overrides detection; executables are found with
  `System.find_executable/1` and run by `Gamio.Extract.Runner` with a
  600-second timeout, captured output, and a temporary directory that is
  removed on every path.
- **Native libraries.** `Gamio.Interface.NativeLibs.ensure/0` runs from the
  escript entry only; it extracts `exqlite/` to a versioned directory under
  the user cache (`exqlite-<gamio version>`), writing to a temporary directory
  and renaming so no half-written directory is ever visible, then points the
  code path at the extracted `ebin`; it is a no-op when exqlite is already on
  disk. `mix.exs` gains `include_priv_for: [:exqlite]`.
- **Command line.** Generic `--name value` and `--name=value` parsing with the
  options kept as string keys (no atom from input); `--cwd` is reserved; the
  success branch and exit status 0 land with the first registered command.
- **Limits.** `runs --limit N`, default 20, `total` always reported, newest
  first. `collect` and `ingest` take fixed timeouts, no flag.

### 2.2 What changes

- **Data:** fourteen tables: `meta`, `runs`, `run_sources`, `phase_results`,
  `phase_counts`, `source_toolchains`, `edge_kinds`, `groups`, `group_edges`,
  `units`, `unit_attributes`, `symbols`, `edges`, `unresolved`. Every fact row
  carries `run_id` and `language`; runs are append-only and keyed by natural
  keys. A run records its root, git SHA and start and finish times.
- **Behavior and rules:** the reader validates every field, reference and key
  of a facts file and reports the line number of every rejection; the writer
  ingests one run in one transaction; the writers refuse a root that is dirty,
  is not a repository, or has no commit; `runs` reads HEAD once per distinct
  recorded root and marks staleness by SHA comparison only. Decisions live in
  the command modules (`lib/gamio/commands/`), the pure reader
  (`lib/gamio/facts.ex`) and the store adapter (`lib/gamio/store/sqlite/`),
  per `architecture.md` section 4.
- **Screens and routes:** three commands. `gamio ingest FILE [--root DIR]
  [--db PATH]` stores one facts file as a new run and answers with the run id,
  root, git SHA, per-source summary and counts; `gamio collect [--root DIR]
  [--language NAME] [--db PATH]` detects the languages, runs their extractors,
  and stores one run in the same shape; `gamio runs [--limit N] [--db PATH]`
  lists runs newest first with `total`, each with id, start and finish times,
  root, git SHA, languages and `stale`. Every failure is one JSON document
  with `ok: false` and a plain message; warnings are a top-level key omitted
  when empty.
- **Access:** unchanged. The owner and the ordinary member may run all three
  commands; an outsider and an unauthenticated visitor get nothing, because
  there are no accounts and no network access.
- **Background work:** none. The two timeouts (git, extractors) are per call.
- **Configuration:** none new. No environment variable; the store path comes
  from `--db` or the documented defaults, and the native-library cache path
  from the user cache directory keyed by Gamio's version.

### 2.3 External dependencies

- **git** (the program). Relied on for the current HEAD and the cleanliness of
  the working tree. When git is not installed, the writers answer `ok: false`
  naming that, and `runs` warns instead. Every call passes arguments as a
  list, sets the working directory explicitly, captures the output and times
  out after 10 seconds. The owning module is `Gamio.Git.CLI` behind the
  `Gamio.Git` behaviour; feature 006 reuses it for history.
- **External extractors** `gamio-extract-<language>` on `PATH`, per the
  protocol in `facts-format.md` section 4. A missing executable fails the
  whole `collect` with a message naming it; a non-zero exit fails the whole
  `collect` with the captured output (capped at 2000 characters) and stores
  nothing; a run longer than 600 seconds fails with a timeout message. The
  owning module is `Gamio.Extract.Runner`.
- **exqlite.** Embedded, not external: the dependency ships inside the escript
  and its native library is extracted to the user cache directory before the
  first open (decision D-12). Failure to extract or load is an `ok: false`
  document, never a crash.
- No network calls.

### 2.4 Assumptions and risks

- The `:escript.extract/2` plus `:zip.extract/2` path follows the spike of
  2026-12-10; the build's local escript smoke test proves it on this machine
  before CI runs it.
- The native-library cache is keyed by Gamio's version: rebuilding without a
  version bump while changing exqlite would reuse a stale library. Releases
  bump the version, so this is accepted.
- The `hexpm/elixir` CI images do not ship git, so CI gains a step that
  installs it. If the assumption is wrong the step is still harmless.
- `System.cmd/3` has no timeout, so both runners use `Task.async` and
  `Task.yield`; the build doc writes the exact pattern.
- The store's reader treats a file with no tables at all as an empty store,
  which is how criterion 16 is reachable before any extractor exists.

---

## 3. How we verify

| AC | What proves it | Kind |
| --- | --- | --- |
| AC1 | `Gamio.Commands.IngestTest` "ingest stores every record type and reports the run id and counts" | test |
| AC2 | `Gamio.Store.SQLite.WriterTest` "write_run appends without touching earlier runs" and `Gamio.Commands.IngestTest` "ingesting twice leaves run 1 unchanged" | test |
| AC3 | `Gamio.Commands.IngestTest`: the three fixtures `unknown_version`, `missing_field` and `dangling_reference` each answer the exact message and leave the store unchanged | test |
| AC4 | `Gamio.Commands.IngestTest` "a phase reported failed rejects the whole file" and "a skipped phase is stored with ok: true" | test |
| AC5 | `Gamio.Commands.IngestTest` "unknown record types and fields are stored with warnings" | test |
| AC6 | `Gamio.Commands.CollectTest` "missing extractor fails the whole collect" and "no marker file names the markers" | test |
| AC7 | `Gamio.Commands.CollectTest` "elixir looks for gamio-extract-elixir on PATH" | test |
| AC8 | `Gamio.Commands.CollectTest` "a non-zero extractor exit fails the collect" | test |
| AC9 | `Gamio.Commands.CollectTest` and `Gamio.Commands.IngestTest`: dirty tree, not a repository, no commit — each with its message, nothing stored, no extractor run | test |
| AC10 | `Gamio.Commands.CollectTest` ".gamio/.gitignore keeps the store out of git" | test |
| AC11 | `Gamio.Interface.NativeLibsTest`; the build step's local escript smoke on an empty database; the CI step that runs the escript on every row; CI green after the pull request opens | test + command + human |
| AC12 | `Gamio.Commands.CollectTest` and `Gamio.Commands.IngestTest` store-path tests | test |
| AC13 | `Gamio.Commands.RunsTest` "lists runs newest first with limit and total" | test |
| AC14 | `Gamio.Commands.RunsTest` "marks a run stale" and "warns when HEAD cannot be read" | test |
| AC15 | `Gamio.Commands.RunsTest` "no store names the path" and "a foreign file is not a Gamio store" | test |
| AC16 | `Gamio.Commands.RunsTest` "an empty store lists no runs" | test |
| AC17 | `Gamio.Commands.IngestTest` "the same file ingested twice stores identical facts" | test |

AC11's human row: no local command can observe GitHub Actions' result, so the
maintainer checks the CI run is green after the pull request opens; the local
escript smoke and the CI workflow's presence are verified by command.

---

## 4. Deviations

Filled by the builder.

| # | Build step | Plan said | Built instead |
| --- | --- | --- | --- |
| D1 | Steps 4, 7 and 16 | Assert messages containing parentheses with `~s(...)` literals, written exactly as in the build doc (lines 510, 820 and 1223) | Same asserted strings, byte for byte, with a brace delimiter: `~s{ignored 1 record(s) of unknown type "coverage".}`, `~s{ignored unknown field "unit.arity_hint" (1 records).}` and `~s{The store at PATH uses schema version 2, newer than this Gamio supports (1).}` — a `~s(...)` sigil ends at the first `)` and does not nest, so the literals as written are syntax errors |
| D2 | Step 5 | Test 1 asserts `{:ok, ["a", "b"]}` for content `"a\nb\n"`, while the step's behavior and its "If it fails" note both require `String.split(content, "\n")` with no trimming — which yields `["a", "b", ""]` | Test 1 asserts `{:ok, ["a", "b", ""]}`; the reader is exactly as specified (`String.split(content, "\n")`, blank lines kept) |
| D3 | Step 8 | Test 1 expects `phase_counts 3` and `unit_attributes 3`, while Do.1's rules ("one row per `{record_type, count}` of `Enum.sort(phase.counts)`", "for each `{key, value}` of `Enum.sort(unit.attributes)`") over the step-3 fixture yield 2 and 2, and test 2 requires `MyApp.Repo` (empty `attributes`) to have zero rows | Test 1 expects `phase_counts 2` and `unit_attributes 2`; the fixture, Do.1's rules and test 2 are unchanged — `phase_counts 3` is unreachable because an empty `counts` map yields no `{record_type, count}` pair and the columns are `NOT NULL` |
| D4 | Step 10 | Do.2 runs `git status --porcelain` and test 2 expects the message to name `lib/a.ex, lib/b.ex` for two untracked files under `lib/` | The adapter runs `git status --porcelain --untracked-files=all` (approved by the maintainer after the checkpoint commit `33c13fe`, where the test was first left failing): plain `--porcelain` collapses the untracked directory to `?? lib/`, while the flag lists `lib/a.ex` and `lib/b.ex`, which is what G5's per-path wording and the test require; the test passes unchanged |
| D5 | Step 16 | Test 2 compares "the per-table rows of run 1 ... equal those of run 2" with `WHERE run_id = 1` / `WHERE run_id = 2`, but `run_id` is the first column of every fact table, so the row sets can never be equal | Fact-table rows are compared with the leading `run_id` column dropped, and the `runs` table is compared on `git_sha` — both runs must record the same commit, which the maintainer confirmed as the comparison key |
| D6 | Step 17 | `with_path` sets PATH to `bin_dir <> ":" <> path_with_git()` while the verbatim extractor scripts call `cat`, which on this machine exists only at `/bin/cat` (`path_with_git()` is `/usr/bin`) — the scripts then write an empty facts file and exit 0 | The hermetic PATH also gets `:/bin:/usr/bin` (approved by the maintainer, with the requirement that `cat` resolves on any system: `/bin` is a symlink to `/usr/bin` on the plan's Debian CI images); test setup also tracks the marker files with `git add` + commit, which the build doc's own expectations ("a clean repo with `mix.exs`", a dirty message naming only `scratch.ex`) require |
| D7 | Step 18 | Do.2 builds the file list with `for {name, _info} <- entries, List.starts_with?(name, ~c"exqlite/"), do: name` over `:zip.list_dir/1`, and test 4's fixture creates the zip with charlist content `~c"app"` | The comprehension patterns the record OTP actually returns — `for {:zip_file, name, _info, _extra, _cs, _us} <- entries, ...` — because `:zip.list_dir/1` yields `{:zip_comment, []}` (which matches the doc's 2-tuple pattern and makes `List.starts_with?` raise) and 6-element `{:zip_file, ...}` entries (which never match it); the fixture's zip content becomes the binary `"app"` because `:zip.create` on OTP 29 rejects charlist content with `{:error, :einval}` (byte-identical file, assertion unchanged). Everything else in the step is as written |
| D8 | Step 20 | Do.9's replacement sentence ends "`Gamio.API` resolves the store path and wires the adapters into `Gamio.Context`" | The sentence ends "`Gamio.API` dispatches and passes the port adapters; each command resolves its store path and builds `Gamio.Context`" (approved by the maintainer): `Runs`, `Ingest` and `Collect` compute `db_path`, which matches decision E4 and the built code, and architecture.md's preamble requires the code to win; the Do.13 date `2026-12-11` was kept as the plan writes it, with the read values 87.82% and 104 tests |

---

## 5. Drifts

Filled by the builder.

```
D1
  Cause: infeasible
  Evidence: test/gamio/facts_test.exs:83 — MismatchedDelimiterError; `elixir -e 'IO.inspect(~s(a(b)))'` fails on Elixir 1.20.3, and the same
    literals appear in the build doc at lines 510, 820 and 1223
  Why the plan missed it: the plan treated `~s(...)` as a quoting device without checking that Elixir's `()` sigils terminate at the first
    unescaped `)`, which makes any message that itself contains parentheses unquotable that way
  Fix applied: as the user approved — the delimiter of the three affected literals changed to `~s{...}`; every asserted string is unchanged
  Follow-up: none
```

```
D2
  Cause: infeasible
  Evidence: build doc line 537 asserts `{:ok, ["a", "b"]}` for content `"a\nb\n"`, but line 535 specifies `String.split(content, "\n")`
    and line 543 says the trailing empty line is kept; `elixir -e 'IO.inspect(String.split("a\nb\n", "\n"))'` returns `["a", "b", ""]`
  Why the plan missed it: the plan wrote the reader's contract twice (behavior plus the If-it-fails note) and the test expectation once,
    and never ran the two against each other
  Fix applied: as the user approved — test 1 asserts `{:ok, ["a", "b", ""]}`; the reader is unchanged, exactly as the step specifies
  Follow-up: none
```

```
D3
  Cause: infeasible
  Evidence: build doc line 872 expects `phase_counts 3, unit_attributes 3`, line 873 expects `MyApp.Repo` to have zero attribute rows,
    and lines 377–378/383–384 (the fixture) hold two count entries and two attribute pairs in total
  Why the plan missed it: the expected row counts were derived from the empty collections as if each contributed a row, without checking
    them against Do.1's per-pair iteration rules or against test 2's own expectations
  Fix applied: as the user approved — test 1 expects `phase_counts 2` and `unit_attributes 2`; fixture, Do.1 rules and test 2 unchanged
  Follow-up: none
```

```
D4
  Cause: infeasible
  Evidence: test/gamio/git/cli_test.exs:23 fails with "... has uncommitted changes: lib/."; on git 2.56.1 `git status --porcelain`
    prints `?? lib/` for an untracked directory while `--untracked-files=all` prints `?? lib/a.ex` and `?? lib/b.ex`
  Why the plan missed it: the plan assumed plain `--porcelain` lists every untracked file, but git's default
    `--untracked-files=normal` collapses untracked directories to one line
  Fix applied: as the user approved (second answer, after the checkpoint commit) — `Gamio.Git.CLI.changes/1` runs
    `git status --porcelain --untracked-files=all`; the test passes unchanged
  Follow-up: none
```

```
D5
  Cause: infeasible
  Evidence: test/gamio/commands/ingest_test.exs:79 failed with "table run_sources differs between run 1 and run 2";
    every fact table's first column is `run_id` (schema step 7), so rows selected with `WHERE run_id = 1` and
    `WHERE run_id = 2` differ in their first value by construction
  Why the plan missed it: the plan asked to compare "row sets" across runs without noticing that the run key is part of
    every compared row
  Fix applied: as the user approved — fact tables are compared with the leading `run_id` column dropped, and the `runs`
    table is compared on `git_sha` (both runs must record the same commit, which the test also checks against HEAD)
  Follow-up: none
```

```
D6
  Cause: infeasible
  Evidence: test/gamio/commands/collect_test.exs failed with "facts file line 1: the first record must be a header";
    `ls` shows `/bin/cat` exists and `/usr/bin/cat` does not on this machine, `PATH=/usr/bin command -v cat` finds
    nothing, and the doc's `path_with_git()` is `/usr/bin` — so the verbatim `cat #{fixture} > "$4"` script fails,
    the redirection still creates an empty file, and `exit 0` hides the failure
  Why the plan missed it: the plan assumed a Debian-like filesystem layout (`/usr/bin/cat`, where its CI images run)
    and did not check where `cat` lives on the machine executing the build; the marker files also needed `git add`
    before commit, which the plan's setup note omitted
  Fix applied: as the user approved — the hermetic PATH gains `:/bin:/usr/bin` so `cat` resolves on any system, and
    the test setup tracks marker files with `git add` + commit (required by the doc's own "clean repo" expectations)
  Follow-up: none
```

```
D7
  Cause: infeasible
  Evidence: running the doc's comprehension on OTP 29 raises FunctionClauseError — `:zip.list_dir/1` returns
    `{:zip_comment, []}` (a 2-tuple, so it matches `{name, _info}` and `List.starts_with?(:zip_comment, ...)` has no
    matching clause) alongside 6-element `{:zip_file, name, info, extra, cs, us}` records that never match the pattern;
    and `:zip.create` with charlist content (`~c"app"`) returns `{:error, :einval}` on OTP 29 while binary content
    of the same bytes succeeds
  Why the plan missed it: the plan wrote the comprehension and the fixture against remembered `zip` shapes instead of
    the records OTP actually returns, and did not run them before committing the step
  Fix applied: as the user approved — the generator patterns `{:zip_file, name, _info, _extra, _cs, _us}`, which
    filters `{:zip_comment, []}` out and collects the real file names, and the fixture's zip content becomes the
    binary `"app"` (same bytes, assertion unchanged); the rest of the step is unchanged
  Follow-up: none
```

```
D8
  Cause: stale-context
  Evidence: build doc line 1407 (Do.9) says `Gamio.API` resolves the store path, but `Gamio.Commands.Runs.context/2`,
    `Gamio.Commands.Ingest.write_run/6` and `Gamio.Commands.Collect.store/5` compute `db_path` while `Gamio.API` only
    checks `cwd`, dispatches and passes `@adapters`; the product doc's own decision E4 assigns the store-path rule to
    each command, and architecture.md's preamble says the code wins over the file
  Why the plan missed it: the sentence describes an API-centred wiring that E4 and the built command modules had
    already moved into the commands
  Fix applied: as the user approved — the sentence ends "`Gamio.API` dispatches and passes the port adapters; each
    command resolves its store path and builds `Gamio.Context`"; the Do.13 date stays `2026-12-11` as the plan writes
    it, carrying the values actually read (87.82%, 104 tests)
  Follow-up: none
```
