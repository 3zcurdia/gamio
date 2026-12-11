# Feature: 001 — Facts store and runs

<!--
File name: .opencode/docs/features/001-facts-store-and-runs.md (NNN allocated by
init-context when it drafted the feature).
Drafted by init-context from the product interview. Expanded in place by
plan-feature, which replaces every line below with the full feature-template
sections. This file is never renumbered and never deleted.
-->

**Status:** outline
**Drafted by:** init-context, 2026-12-09; refreshed 2026-12-10 for decisions D-8 to D-14
**Architecture version:** commit 35e8aa5 of `.opencode/docs/architecture.md`

---

## Intent
Agents need the facts they collect to stay trustworthy over time, and the tool
that came before destroyed them on every new collection (`AUDIT.md` finding
F-201). This feature gives Gamio a SQLite store with a versioned,
language-neutral schema in which every collection is a new run that never
changes an earlier one. Facts enter it only through a facts file
(`../facts-format.md`, decision D-13), so this feature builds the reader of
that file, the `ingest` command that stores one, the `collect` command that
finds and runs the extractors for a project's languages, and the `runs`
command. It also makes the escript able to open SQLite (decision D-12).
Feature 002 delivers the first extractor (Elixir); features 003 to 006 read
the store.

## Roles touched
- Owner (the developer or architect) — may run `collect` and `ingest`, the
  only commands that write, and `runs`.
- Ordinary member (the AI coding agent) — the same, on the owner's behalf. The
  maintainer confirmed on 2026-12-09 that the agent may run `collect`.
- Outsider — nothing: there are no accounts and no network access.
- Unauthenticated visitor — nothing: Gamio is a local command.

## Candidate user stories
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
- As an agent, I want a clear error when there is no store or no run yet, so
  that I know to run `collect` first.

## Candidate acceptance criteria
1. Given a valid facts file under `test/fixtures/facts/`, when
   `gamio ingest FILE` runs, then it exits with status 0, the store holds a
   new run with every group, unit, symbol, edge, edge kind, phase and
   unresolved record of the file, and `data` reports the run id and the
   counts.
2. Given a store holding run 1, when another file is ingested or `collect`
   runs again, then the store holds run 2 and every answer for run 1 is
   unchanged (AC-2).
3. Given a facts file whose `schema_version` is unknown, or with a record
   that misses a required field, when `gamio ingest` runs, then the answer is
   `ok: false` with a message naming the version or the line number, and the
   store is unchanged.
4. Given a facts file with a record type or a field the reader does not know,
   when it is ingested, then the run is stored and the answer warns about
   what was ignored.
5. Given a directory with a `go.mod` and no `gamio-extract-go` on `PATH`,
   when `gamio collect --root DIR` runs, then the answer is `ok: false` with
   a message naming the executable it looked for. Given a directory with no
   known marker file, the message names the markers it looked for.
6. Given an external extractor (a test script named `gamio-extract-<x>`) that
   exits with a status other than 0, when `collect` runs it, then the answer
   is `ok: false` with the extractor's captured output in the message, and
   no run is stored.
7. Given the escript built with `mix escript.build`, when a command opens the
   store, then exqlite's native library loads from the user cache directory
   (decision D-12), on every CI row.
8. Given a store with runs, when `gamio runs` runs, then each run shows its
   id, when it was collected, its languages, its git SHA and whether it is
   stale against the project's current `HEAD`.
9. Given no store at the chosen path, when a command other than `collect` or
   `ingest` runs, then the answer is `ok: false` with a message that names
   the path and says to run `gamio collect` first.
10. Given a store with no run, when a read command runs, then the answer is
    `ok: false` with a message saying the store holds no run yet.
11. Given a phase that the facts file reports as failed, when `collect` or
    `ingest` finishes, then the phase's status and message are part of the
    result, and the exit status reflects the worst phase.
12. Given the same facts file ingested twice, when the two runs are compared,
    then they hold identical facts.

## Out of scope
- Any extractor. The Elixir extractor is feature 002; its cross-reference
  phase is feature 004 and its importers feature 005. Git history is feature
  006.
- Every read command except `runs`. `describe`, `query`, `find`, `module` and
  `graph` are feature 003; `analyze` is feature 004.
- Changing, replacing or deleting an existing run, from any command.
- Running the target project's test suite.
- Shipping an extractor for any language other than Elixir.

## Depends on
- `../facts-format.md`: schema version 1, the reading rules (section 3) and
  the extractor protocol (section 4). This feature makes that document's
  "draft" status final for version 1, or changes it in the same change.
- Decisions D-8 and D-9 in `../architecture.md`: a failure is
  `{:error, message}` from `Gamio.API.run/3` and `{"ok": false, "error":
  message}` on stdout; success is `{"ok": true, "data": ...}`. There are no
  error codes and no envelope module: where this outline names a failure, the
  plan writes the exact message and its test.
- `Gamio.API.run/3` and the escript entry `Gamio.Interface.CLI` (decision
  D-12). A run id in the answer is a key this feature adds to the map (D-9).
- `000-project-setup.md` section 2.11: the `exqlite` dependency.

## Notes for the planner
- Position in the release order: the first feature after the scaffold. It is
  testable without any extractor: hand-written facts files drive the reader
  and the store (architecture section 7).
- Findings F-201 to F-204 state the rules this feature must satisfy: runs
  are append-only, each phase writes in one transaction, foreign keys are
  enforced (`PRAGMA foreign_keys=ON`), and every run records when and where
  it was taken.
- The tables are listed in architecture section 3 ("Facts store"). Every row
  carries `run_id` and `language`; one run may hold facts files of several
  languages (`run_sources`).
- Native library (decision D-12): add `include_priv_for: [:exqlite]` to the
  `escript:` options and build `Gamio.Interface.NativeLibs`. The spike of
  2026-12-10 read the escript with `:escript.extract/2`, unzipped the
  `exqlite/` entries with `:zip.extract/2` and called
  `:code.replace_path(:exqlite, <dir>/exqlite/ebin)` before the first
  `Exqlite` call. The plan decides the versioned cache path, how two
  concurrent runs avoid a half-written directory (write to a temporary
  directory, then rename), and how the loader stays a no-op under `mix test`,
  where exqlite is already on disk.
- External extractors run through `Gamio.Extract.Runner` with
  `System.cmd/3`, an argument list, `cd: root` and a timeout; their output is
  captured and never printed to Gamio's stdout.
- Open question: what `collect` does on an Elixir project before feature 002
  delivers the Elixir extractor — for example answer that the extractor is
  not built yet.
- Open question: the default path of the facts database. It is outside the
  target project or inside it: `<root>/.gamio/facts.db` keeps it with the
  project but needs a `.gitignore` line; a path under
  `:filename.basedir(:user_data, "gamio")` keyed by the project's absolute
  path leaves the project untouched. `AUDIT.md` finding F-207 asks for an
  explicit `--db PATH` in any case.
- Open question: how the `runs` command learns the project's current `HEAD`
  in order to mark a run stale. This needs git, and the choice should match
  the one feature 006 makes for reading history.
- Open question: how commands register with `Gamio.API.run/3` (see section
  2.1 of `000-project-setup.md`).
