# Feature: 006 — Git history

<!--
File name: .opencode/docs/features/006-git-history.md (NNN allocated by
init-context when it drafted the feature).
Expanded in place by plan-feature from the init-context outline: the outline's
intent, roles, stories and candidate criteria became §1, corrected where the
interviews of 2026-12-21 corrected them. This file is never renumbered and
never deleted.
-->

**Status:** done
**Author:** plan agent, approved by Luis Ezcurdia
**Date:** 2026-12-22
**Architecture version:** commit bf08945 of `.opencode/docs/architecture.md`
**Build doc:** `.opencode/docs/builds/006-git-history.md`

---

## 1. Product requirements

### 1.1 Problem

Architecture erosion also shows in a project's history: files that change
constantly and keep being fixed, knowledge concentrated in one or two people,
bursts of emergency fixes and stretches of stalled activity. The owner and
the AI coding agent cannot see those signals in one command today, so they
cannot relate history to the complexity and cycles they already collect.
This feature collects git history into the same snapshot as the code facts
and offers the five history analyses of the `git-autopsy` skill — churn
hotspots, bus factor, bug clusters, momentum and firefighting — so an agent
can read the risk in the project's history next to its code. The maintainer
added this feature to v0.1 on 2026-12-09 (decision D-3).

### 1.2 Users and roles

- Owner (the developer or architect) — may run `collect` (which now always
  includes the history phase) and the five history analyses, and reads their
  findings as risk to the project.
- Ordinary member (the AI coding agent) — the same, on the owner's behalf;
  the main reader of findings and their evidence.
- Outsider — nothing: there are no accounts and no network access.
- Unauthenticated visitor — nothing: Gamio is a local command and opens no
  network port.
- Every person named in the repository's history is affected but is not a
  user: author names are collected because bus factor needs them, and every
  finding and report describes them as concentration risk to the project,
  never as blame or as a ranking of a person.

### 1.3 User stories

- As an agent, I want git history collected into the same snapshot, so that I
  can relate churn and bug-fix clusters to complexity and cycles.
- As an architect, I want bus factor, momentum and firefighting reported as
  risk to the project, so that I can see where knowledge is concentrated
  without anyone being blamed.

### 1.4 Acceptance criteria

1. Given a git repository, when `gamio collect` runs with the history phase,
   then the run holds, for each commit, its hash, author name, date and
   subject, and the files the commit touched.
2. Given a directory that is not a git repository, when `gamio collect` runs
   with the history phase, then that phase reports its status in the result
   and the other phases are unaffected.
3. Given a shallow clone, when the history phase runs, then the result warns
   that the history is incomplete.
4. Given a run with history and a time window, when the churn hotspots
   analysis runs, then it returns files ordered by how many commits touched
   them in the window, counting only files that still exist and leaving out
   lockfiles, vendored files and generated files.
5. Given a run with history, when the bus factor analysis runs, then it
   returns the number of commits and the share of each author for the window,
   for the whole history and for the last six months, and its findings
   describe the risk to the project without ranking any person.
6. Given a run with history, when the bug clusters analysis runs, then it
   returns the files with the most commits whose message contains fix, bug,
   broken, hotfix or regression (ignoring case), and the files that are on
   both that list and the churn list, ordered by churn multiplied by bug-fix
   commits.
7. Given a run with history, when the momentum analysis runs, then it returns
   the number of commits per month and the dates of the first and the last
   commit.
8. Given a run with history, when the firefighting analysis runs, then it
   returns the number of commits whose subject contains revert, hotfix,
   emergency or rollback, with up to 15 examples. When that number is zero or
   very small, the finding says the signal is unreliable instead of claiming
   that the project is stable.
9. Given any history analysis, when it runs, then its first finding is a
   list of three to five files to read first, each with the signals that
   named it (first, so that the `limit` of `analyze` never cuts it).
10. Given a repository whose recent commit subjects end with a pull-request
    number, when a history analysis reports authors, then the finding says
    that authorship may reflect whoever merged the pull request.
11. Given the same repository state and the same window, when a history
    analysis runs twice, then it returns the same findings in the same order.
12. Given a run with history and with modules, when an agent queries by file
    path, then the history facts and the module facts of one file can be
    joined, because both record the path relative to the project root.

### 1.5 Out of scope

- Ranking or blaming individuals, in any output.
- An HTML report, or any report other than Markdown and Mermaid.
- Changing the repository in any way: Gamio reads history and never commits,
  stages or resets anything.
- Collecting history from anything but a local git repository.
- History analyses beyond the five listed.
- A history section in `report` and history comparison in `diff`; both stay
  as feature 005 left them.
- Adding a new command-line flag to turn the history phase on or off, or
  extending `--phases` with history; the phase always runs on `collect`.
- Collecting history during `ingest`; an ingested run has no history facts.

### 1.6 Open questions resolved

The outline's intent, roles, stories, twelve candidate acceptance criteria
and out-of-scope list were confirmed unchanged at Gate 1; the outline's
planning notes and open questions were resolved in the product and
engineering interviews recorded below.

| # | Question | Answer |
| --- | --- | --- |
| Q0 | Confirm expanding outline 006 in place into its product doc and build doc, both marked draft, with no application code? | Confirm and start. |
| Q1 | Should the time window and path filter be chosen when collecting or when analysing? | Choose at analysis time (Recommended) — store all available history once; `analyze` takes an optional window (default last year) and path filter. |
| Q2 | Should `report` gain a history section and should `diff` compare history between two runs? | Neither (Recommended) — feature 006 adds history collection and the five `analyze` analyses only. |
| Q3 | Which noise exclusions should apply to Elixir projects beyond `mix.lock`? | Elixir build artifacts (Recommended) — exclude files under `_build/`, `deps/`, `cover/` and `doc/`, plus `*.beam` files and `erl_crash.dump`. |
| Q4 | Do the outline's twelve candidate acceptance criteria, two stories, four roles and out-of-scope list stand unchanged? | Keep all 12 (Recommended). |
| G1 | Corrections to the Gate 1 product summary? | Product summary is correct. |
| E1 | Feature 001 AC9 refuses `collect` on a non-git or no-commit directory, but AC2 asks the history phase to report its status with other phases unaffected. How is the conflict resolved? | Allow collect, skip history (Recommended) — dirty git repositories stay refused; non-git, no-commit and git-missing roots run the extractors and store a run with empty `git_sha` and history `skipped`. |
| E2 | How is history read: git CLI or `.git` files directly? | Git CLI adapter (Recommended) — extend `Gamio.Ports.Git` and `Gamio.Git.CLI` with `history/1` using `git log`, `git ls-files` and `rev-parse` with argument lists and the existing 10-second timeout. |
| E3 | How are author identities counted and automated commits treated? | Mailmap, count all authors (Recommended) — resolve names through git's mailmap and count every non-merge commit including automated authors; no bot-name heuristic, with a caveat in the finding. |
| E4 | What data shape stores history? | Three normalized tables (Recommended) — `history_runs`, `history_commits` and `history_commit_files`, plus `history_files` for the tracked files at collect needed by the still-exists rule; schema version moves to 3 with a migration. |
| E5 | What dates does the default window cover and what format do parameters take? | Anchor at newest commit (Recommended) — optional inclusive `YYYY-MM-DD` `since` and `until`; default window is 365 days ending at the newest stored commit date (or at `until` when given), so the same run is deterministic. |
| E6 | How does momentum apply the window? | Monthly in window, dates all-time (Recommended) — monthly counts use the selected window; first and last commit dates use the whole stored history. |
| E7 | How do the five analyses shape findings? | Ranked files plus aggregate findings (Recommended) — churn returns one finding per ranked file; bug clusters, bus factor, momentum and firefighting return one aggregate finding each; every analysis appends a shared `read_first` finding. |
| E8 | How is the history phase enabled and integrated into `collect`? | Always on, non-fatal (Recommended) — every `collect` runs one core history phase for any language; non-git/no-commit records `skipped`, a git read error records `failed`, and neither fails the collect or changes extractor sources. |
| E9 | Which text do bug clusters and firefighting match? | Subject only (Recommended) — store the commit subject as AC1 names and match both word sets against it. |
| R1 | Plan review of 2026-12-22: what changes after the audit? | Elixir 1.18 is the minimum; the history read uses `--relative -- .` so a subdirectory root keeps only its subtree with root-relative paths; git output is read without stderr and with `-c log.showSignature=false --no-color`; the history read has its own 120-second timeout; authors, subjects and paths pass `String.replace_invalid/1`; a failed history phase adds a top-level warning with its whole message; analyses explain a skipped or failed history with its stored message; bus-factor severity uses the window only and each slice adds `authors_for_50pct` and lists at most 20 authors with `authors_total`; momentum lists every month of the window, empty months included; analyses return every finding and `analyze` applies `limit` (feature 004), so the read-first finding comes first and bug clusters drops `limit` and caps its two lists at 20 with totals; the build is split into four pull requests. This supersedes the parts of E2, E7 and G2 it names. |
| R2 | Does `collect` look at the `.gamio` directory? | No. The `.gamio` directory (the store) is always ignored: `ensure_clean/1` and every history read pass the pathspec `-- . ":(exclude).gamio"`, so changes under `.gamio/` never make the root dirty and no `.gamio` path is counted. The `collect` help summary says so. |
| G2 | Confirm the Gate 2 engineering design summary (four history tables and schema v3 migration, always-on non-fatal collect phase, five `history.*` analyses with shared read-first finding, mailmap authors, window anchored at newest commit, describe/query updates, all verification by tests)? | Design summary is correct. |

---

## 2. Design decisions

Plain language. Name modules and directories, not every file. The exact
paths, signatures, columns and messages are in the build doc.

### 2.1 Design considered

**Reading history.** Option A: extend the git port and its CLI adapter to
run `git log`, `git ls-files` and `rev-parse --is-shallow-repository` with
argument lists, an explicit working directory, captured stdout (stderr is
never parsed) and a 120-second timeout of their own. Option B: parse `.git` objects and packfiles
directly in Elixir. Chosen: A, because git already handles packed objects,
mailmap, merge parents, paths and shallow clones, and design rule 8 keeps
Gamio outside the target except for reading it through a port.

**History storage.** Option A: normalized `history_runs`,
`history_commits`, `history_commit_files` and `history_files` tables, with
schema version 3 and a migration from earlier versions. Option B: store the
touched file list as JSON in a commit column, or one wide commit-file table.
Chosen: A, because design rule 3 asks for natural keys and append-only rows,
AC12 needs a path join to units, and AC4's "still exists" rule needs the
tracked files snapshot; a JSON column would hide the path key.

**History phase in `collect`.** Option A: every `collect` runs one
language-neutral core history phase after the extractors, records its own
status and never fails the collect; a non-git, no-commit or git-missing root
runs the extractors and stores an empty `git_sha`, while a dirty git
repository is still refused before anything runs. Option B: make history an
opt-in flag or add it to `--phases`, which is an Elixir-only extractor
option. Chosen: A, because git history is language-neutral (decision D-13),
AC2 requires the other phases to be unaffected, and design rule 15 forbids
putting a language-neutral phase behind the Elixir phase list. This
supersedes feature 001's refusal for the non-git and no-commit cases only.

**Window and path filter.** Option A: store all available history once and
choose the time window and path filter at analysis time; the default window
is 365 days ending at the newest stored commit date, not at today's clock.
Option B: filter while collecting, or anchor "last year" at wall-clock
today. Chosen: A, because one snapshot answers different questions later,
and anchoring at the newest commit keeps design rule 9's determinism true
across days.

**Author identity.** Option A: resolve names through git's mailmap and count
every non-merge commit, including automated authors, with a caveat in the
finding. Option B: keep raw recorded names, or exclude a fixed bot-name
list. Chosen: A, because mailmap is git's own alias rule, and a hard-coded
bot list would be brittle and hidden; the finding states the bot and
squash-merge caveats instead of ranking anyone.

**Analysis shape.** Option A: churn hotspots returns one finding per ranked
file; bug clusters, bus factor, momentum and firefighting each return one
aggregate finding; every history analysis starts with one shared
`read_first` finding with 3–5 files and the signals that named them. Option B: every
analysis returns only aggregate findings, or every file-based analysis
returns per-file findings. Chosen: A, because ranked churn follows the
existing catalog's one-finding-per-item shape, the aggregate signals read
naturally as one finding, and the shared read-first list matches the
`git-autopsy` interpretation notes. The read-first finding comes first
because `analyze` keeps the first `limit` findings (feature 004), and an
analysis returns all its findings without cutting them.

**Noise and live files.** Option A: store every observed file path as fact
and apply the noise rule and the tracked-file snapshot as pure analysis
filtering. Option B: drop noise paths during collection. Chosen: A, because
design rule 2 keeps observations in the store and derived judgement in
analyses, and the same run can be re-analysed with different windows or
paths.

**Where the history facts live in the store.** Option A: extend the run
attributes with an optional history map so the writer stores the run and
its history in one transaction, keeping the existing `write_run` signature
and leaving `ingest` runs without a history row. Option B: a second write
call after the run commits. Chosen: A, because a failed history write must
roll back the whole run (design rule 3) and existing callers stay valid.

### 2.2 What changes

- **Data:** The store schema moves to version 3 with four new tables:
  `history_runs` (one row per collected run with status, message, shallow
  flag, commit count and file count), `history_commits` (run, full hash,
  mailmap author name, `YYYY-MM-DD` date, subject and merge flag),
  `history_commit_files` (run, commit hash and path) and `history_files`
  (run and each path tracked at collection, used by the still-exists rule).
  History rows are append-only and keyed naturally; `ingest` creates no
  history row. A version 1 or 2 store is upgraded to version 3 only by
  `collect`'s write transaction, and read-only commands reject older stores
  with an upgrade message naming the stored version, version 3 and
  `gamio collect`. The analysis snapshot gains a history value carrying the
  history status, shallow flag, commits with their files and the tracked
  file list; run-scoped query views include the four history tables.
- **Behavior and rules:** The git port gains a history read implemented by
  the CLI adapter; it returns commits with hash, mailmap author name, date,
  subject, merge flag and touched files (merge commits carry no file rows),
  plus the shallow flag and tracked files. Paths are relative to the
  collected root, and a root below the repository's top keeps only the
  commits and files of its subtree. Invalid UTF-8 bytes in authors, subjects
  and paths become U+FFFD. `collect` always runs the history phase: a clean
  git repository records `ok` (with the shallow message and a top-level
  warning on a shallow clone), non-git/no-commit/git-missing roots record
  `skipped` with a short message and store an empty `git_sha` while the
  extractors still run, and a git read failure records `failed` with its
  whole message and adds a top-level warning that carries it, without
  failing the collect; dirty git repositories stay refused. The analysis
  catalog gains five universal analyses (`history.churn_hotspots`,
  `history.bus_factor`, `history.bug_clusters`, `history.momentum`,
  `history.firefighting`), each accepting optional `since`/`until` dates and
  an optional relative `path` prefix; churn hotspots also accepts `limit`,
  which `analyze` applies. A shared pure history module owns window
  resolution, path matching, the noise rule (the outline list plus
  `_build/`, `deps/`, `cover/`, `doc/`, `*.beam`, `erl_crash.dump`), the
  still-exists rule, author slices, the month list, squash-merge detection
  and the shared read-first list. Bug-fix and firefighting words match
  commit subjects ignoring case; bug clusters lists at most 20 bug-fix files
  and 20 overlap files, each list with its total; bus factor uses mailmap
  names, excludes merge commits, and reports window, all-time and
  last-six-months slices, each with the commit count, `authors_total`,
  `authors_for_50pct` (how many authors make at least half of the commits)
  and at most 20 authors listed by name, never ranked; its severity comes
  from the window slice only, and it adds the short-window, bot/mass-commit
  and PR-suffix caveats; momentum lists every month of the window with its
  commit count, empty months included, while first and last commit dates
  span the whole stored history; firefighting shows up to 15 examples and
  calls the signal unreliable at two or fewer matching commits. Every
  history analysis returns all its findings and starts with the shared
  read-first finding with 3–5 files (all available when fewer) and their
  sorted signal names. A run without history makes each history analysis
  fail with a plain message naming the analysis and telling the user to
  collect in a git repository; a run whose history phase was skipped or
  failed also names that status and its stored message.
- **Screens and routes:** `collect` keeps its options and answer shape but
  adds a `history` object with status, message and commit/file counts, plus
  the shallow warning in the existing top-level warnings list; `analyze`
  runs the five new ids through the existing contract and formats; `runs`
  keeps its shape and treats an empty run SHA as unreadable HEAD (stale
  null with warning) because it already uses the same git adapter. `describe`
  documents 20 tables and lists 16 analyses for an Elixir run; query schema
  metadata and run-scoped views cover the history tables so `query` can join
  `history_commit_files.path` to `units.file`. Empty results, missing
  history and invalid parameters each have explicit plain-message states.
  `report` and `diff` do not change.
- **Access:** Unchanged. The owner and the ordinary member may run every
  command; an outsider and an unauthenticated visitor get nothing because
  there are no accounts and no network access. Only `collect` writes, and it
  is the only command that upgrades an older store. Every read command opens
  the store read-only and leaves the database file unchanged.
- **Background work:** None. Each command is one synchronous call; no
  process, timer, schedule, retry or cache is added. Re-running `collect`
  stores a new run with its own history snapshot and never changes earlier
  runs.
- **Configuration:** None. No environment variable and no project
  configuration file is read. The history phase has no option. Per-call
  analysis parameters are the only knobs: `since` and `until` are optional
  inclusive `YYYY-MM-DD` dates (default window 365 days ending at the newest
  commit, or at `until` when given), `path` is an optional relative prefix,
  and `limit` (1 to 1000, default 10) applies to churn hotspots; `analyze`
  validates and applies it and reports `total` and `truncated`. Missing settings fall back to these defaults and never break a
  run.

### 2.3 External dependencies

- **git (the program), through `Gamio.Git.CLI` behind the `Gamio.Ports.Git`
  behaviour.** Relied on to read commit metadata and touched files with
  `git -c log.showSignature=false log --no-color --use-mailmap --no-renames --full-history --relative --date=short --name-only -z -- . ":(exclude).gamio"`,
  the tracked file list with `git ls-files -z -- . ":(exclude).gamio"`, and
  the shallow flag with `git rev-parse --is-shallow-repository`. The
  `.gamio` directory holds the store and is always ignored (user decision,
  2026-12-22): no `.gamio` path is ever counted, and the clean check runs
  `git status --porcelain --untracked-files=all -- . ":(exclude).gamio"`, so
  changes under `.gamio/` alone never make the root dirty. Every call passes arguments as a
  list, sets the working directory explicitly, captures stdout only (git's
  stderr goes to Gamio's stderr, never to stdout) and uses a 120-second
  timeout; the state checks before them keep the existing 10-second
  timeout. When git is missing, the root is not a
  repository or there is no commit, the history phase records `skipped`
  with a short message and the collect still succeeds; when a git call
  fails or times out, the history phase records `failed` with the message
  and the collect still succeeds, so analyses on that run report missing
  history. The owning module is `Gamio.Git.CLI`; no analysis or domain
  module runs git.
- **SQLite through the existing store adapter.** Relied on for schema
  version 3, the migration from versions 1 and 2 on write, read-only
  rejection of older stores, the history rows and the run-scoped views.
  Any open, migration or query error returns the existing plain store
  message and closes the connection on every path. The owning modules are
  `Gamio.Store.SQLite`, its `Schema`, `Writer` and `Reader`.
- **No network, no new external program and no new dependency.** Analyses
  read only the run snapshot; no analysis reads a file or runs a program.

### 2.4 Assumptions and risks

- Features 002, 003, 004 and 005 are finished (`Status: done`) and the tree
  is clean before this build starts; this plan extends their extractor,
  store, command, analysis and describe shapes as drafted.
- The format of `git log --name-only -z` with control-character record and
  field separators is stable on the supported git versions; the adapter
  tests generate real repositories, commits, a merge, a subdirectory root
  and a shallow clone, a pure parser test covers invalid UTF-8, and a
  parsing mismatch stops the adapter step instead of guessing.
- Features 003 and 004 are built as their revised build docs say:
  `Finding.new/7` caps evidence at 20 and adds `metrics.evidence_total`,
  `analyze` applies `limit` and reports `total` and `truncated`, and
  `Gamio.API.commands/0` with `test/golden/help.json` lists the commands.
  This feature adds no command and no option; only the `collect` summary
  in the help list changes, because collect no longer needs a git
  repository.
- Mailmap resolution through `git log --use-mailmap` with `%aN` merges
  aliases as expected; the adapter test commits a `.mailmap` file and fails
  at that step if the resolved name differs.
- Feature 006 changes feature 001's behavior for `collect` on non-git and
  no-commit roots: they now store a run with empty `git_sha` and skipped
  history instead of refusing. Dirty git repositories and missing
  directories still fail with the existing messages; the collect tests that
  asserted the old refusal are replaced by the new skipped-history tests.
- The tracked file list is a snapshot taken at collection time: a file that
  existed at collect and is deleted later still counts as existing for that
  run. That is the snapshot semantics of design rule 3; the analyses never
  read the working tree.
- The 120-second history timeout may still be exceeded on very large
  repositories; the history phase then records `failed`, `collect` adds a
  warning with the whole message, and the rest of the collect still
  succeeds.
- Existing tests that assert 11 analyses, 16 tables, schema version 2 or
  the old version upgrade messages are updated in this build; the build doc
  names every affected assertion so no check is weakened.

---

## 3. How we verify

Every criterion is proven by an ExUnit test or a deterministic command; the
project has a runner and every result is observable by command, so there
are no human rows.

| AC | What proves it | Kind |
| --- | --- | --- |
| AC1 | `Gamio.Git.CLITest` "history/1 reads commits, mailmap authors, merge flags, files and shallow state"; `Gamio.Store.SQLite.WriterTest` "write_run stores history rows in the same transaction"; `Gamio.Commands.CollectTest` "collect stores history commits and touched files" | test |
| AC2 | `Gamio.Commands.CollectTest` "collect in a non-git directory skips history and still stores the run" | test |
| AC3 | `Gamio.Commands.CollectTest` "collect in a shallow clone warns that history is incomplete" and "collect records a failed history phase and warns with its whole message"; `Gamio.Git.CLITest` "history/1 reports a shallow clone" | test |
| AC4 | `Gamio.Analysis.HistoryChurnHotspotsTest` "starts with read-first, then ranks every live file in the window" and "path and window parameters narrow the ranking"; `Gamio.Commands.AnalyzeTest` "analyze runs a history analysis on a stored history run" | test |
| AC5 | `Gamio.Analysis.HistoryBusFactorTest` "reports window, all-time and recent six-month shares without ranking people" and "adds the short-window caveat and handles a single-author window" | test |
| AC6 | `Gamio.Analysis.HistoryBugClustersTest` "lists bug-fix files and risk overlap ordered by churn times bug-fix commits" and "each list holds at most 20 files and carries its total" | test |
| AC7 | `Gamio.Analysis.HistoryMomentumTest` "counts monthly commits in the window, empty months included, and all-time first and last dates" | test |
| AC8 | `Gamio.Analysis.HistoryFirefightingTest` "counts subject matches, caps examples at 15 and calls small counts unreliable" | test |
| AC9 | `Gamio.Analysis.HistoryTest` "counts, firefighting, read_first, shares and squash hint follow the fixture"; the first-finding (`read_first`) assertion in each of the five history analysis test files | test |
| AC10 | `Gamio.Analysis.HistoryBusFactorTest` "adds the pull-request caveat only when recent subjects end with a PR number" | test |
| AC11 | `Gamio.Analysis.CatalogTest` "each analysis returns identical findings when run twice on the sample" covering the five history analyses, plus the determinism test in `Gamio.Analysis.HistoryTest` | test |
| AC12 | `Gamio.Store.SQLite.ReaderTest` "query joins history commit files to unit file paths in the same run"; `Gamio.Git.CLITest` "history/1 run in a subdirectory keeps only that subtree, relative to it" | test |

---

## 4. Deviations

| # | Build step | Plan said | Built instead |
| --- | --- | --- | --- |
| D1 | 6 | Replacement `collect.ex` is `continue/6`/`store/5` with `started_at: now()` and `finished_at: now()` at store time | Retained the pre-extractor `started_at` capture (passed through `continue/7`/`store/6` at `lib/gamio/commands/collect.ex:183-191`), because an existing test requires the run span to cover extractor time |
| D2 | 7, 8, 9 | Unknown-parameter tests expect `Unknown parameter "nope" for analysis "ID".` with no suffix | Expectations carry the `Valid parameters: …` suffix that `Gamio.Analysis.Params.validate_keys/3` produces (`lib/gamio/analysis/params.ex:273-275`), as every earlier analysis test expects |
| D3 | 6 | Collect history tests collect "Go fixtures only" and see no coverage warning; `warnings` is `[]` or only the history warning | The tests expect the coverage warning (W1) first and the history warning last, because `valid_v1.jsonl` is an Elixir facts file; this is feature 005's specified warning order |
| D4 | 6 | "collect stores history commits" expects 2 commits from `Sandbox.git_repo()` plus one tracked commit | Expects 1 commit: the sandbox's initial commit is empty and `git log` with the `-- .` pathspec omits commits that touch no listed path (the same behavior the Step 1 `.gamio` test relies on) |
| D5 | 3 | In the version 1 upgrade collect test, change only the expected `schema_version` to `"3"` and add a `history_runs` assertion | Also added `DROP TABLE` statements for the four history tables to the simulated version 1 store, without which the 1→3 migration fails with `table history_runs already exists` |
| D6 | 3 | Amend `upgrade_or_check/3` in `Gamio.Store.SQLite` to run `migration_statements(version)` | Threaded the version through the existing `upgrade_or_check_version/2` → `migrate_store/3` → `run_migration/2` privates (`lib/gamio/store/sqlite.ex:198-233`) and extracted the planned `s7/2` message helper; behavior and messages are as planned |
| D7 | 5 | Add the history tables to the run-scoped temp-view list in `query/6`; red check fails on missing views | The list is the `@scoped_tables` attribute (`lib/gamio/store/sqlite/reader.ex:521`, applied by `scope_views/2` inside `query/6`), so the four names were appended there; the join test as written already passed pre-change (one run: an unscoped name resolves to the main table), and the views were still added exactly as planned |
| D8 | 13 | Replace the valid list in `"an unknown analysis id…"`; give `analyze_test.exs` one alias line per module | Also updated the identical expectation in `"analyze md and table keep errors JSON"`, and added `HistoryData` to the file's existing grouped `alias Gamio.Test.{…}` line |
| D9 | 13, 14 | No doc-count changes named | Updated the catalog moduledoc from eleven to sixteen analyses (`lib/gamio/analysis/catalog.ex:5`) and `table_names/0` from sixteen to twenty tables (`lib/gamio/query/schema.ex:301`) |

---

## 5. Drifts

```
D1
  Cause: stale-context
  Evidence: lib/gamio/commands/collect.ex:183-191 keeps the started_at threaded from collect/4; test/gamio/commands/collect_test.exs:122 requires a run span of at least the extractor's 1-second sleep, which started_at: now() at store time cannot satisfy
  Why the plan missed it: The build doc's store/5 snippet was written against the pre-feature-005 collect shape, before started_at was threaded through continue/7 and store/6 (the same drift feature 005 recorded as its D5)
  Fix applied: Kept started_at as a parameter of continue/7 and store/6 and used it in the run attributes; git_state/2, history_result/3 and summary/5 are exactly as planned
  Follow-up: none
```

```
D2
  Cause: convention-conflict
  Evidence: lib/gamio/analysis/params.ex:273-275 always appends "Valid parameters: …"; every pre-existing analysis test (for example size_largest_modules_test.exs) expects that suffix
  Why the plan missed it: The new tests were written with a shortened message that validate_keys/3 never returns, contradicting the build doc's own message catalog ("Existing Gamio.Analysis.Params messages stay unchanged")
  Fix applied: Updated the four new expectations (Steps 7, 8 and 9) to the suffixed messages with each analysis's valid parameter list; no production message changed
  Follow-up: none
```

```
D3
  Cause: stale-context
  Evidence: test/fixtures/facts/valid_v1.jsonl declares language elixir, so coverage_warning/2 fires on the Go-named fixture executable; the full-suite run showed warnings == [W1, history warning] where the plan expected only the history warning
  Why the plan missed it: The plan assumed fixture_body("valid_v1.jsonl") was a Go fixture; it is the shared Elixir facts fixture reused under the gamio-extract-go name
  Fix applied: Expectations list W1 first and the history warning last, matching the order the plan itself specifies for store/5 (facts warnings, then coverage warning, then history warnings)
  Follow-up: none
```

```
D4
  Cause: infeasible
  Evidence: Sandbox.git_repo/0 makes its first commit with --allow-empty and no files (test/support/sandbox.ex:18-24); git log --relative -- . omits that commit, so the collect counted 1 commit where the plan expected 2
  Why the plan missed it: The plan counted the sandbox's empty initial commit as a history commit, although its own Step 1 .gamio test already relies on pathspec-filtered commits being omitted
  Fix applied: The test expects commit count 1 and one snapshot commit (the "second" commit with both files); production history reading is unchanged
  Follow-up: none
```

```
D5
  Cause: stale-context
  Evidence: The collect upgrade test downgrades a current-schema store by dropping only coverage, issues and the dependency column; after Step 3 the same store also holds the history tables, and the run failed with "table history_runs already exists" during the 1→3 migration
  Why the plan missed it: The plan's Do.6 was written by feature-005-era context, before the test's simulated version 1 store also had to lose the new history tables (the schema_test version 1 case in the same step does drop them)
  Fix applied: Added the four DROP TABLE statements for the history tables to that one test; the planned meta "3" and history_runs assertions are as written
  Follow-up: none
```

```
D6
  Cause: stale-context
  Evidence: lib/gamio/store/sqlite.ex splits the upgrade across upgrade_or_check_version/2 (line 198), migrate_store/2 (line 209, run_migration/1 hard-coding version 1) and an inline rollback message, so no single upgrade_or_check/3 body matches the plan's description
  Why the plan missed it: The plan described feature 005's upgrade path at the level of its entry function, not the three privates it actually flows through
  Fix applied: Threaded the stored version into migrate_store/3 and run_migration/2 and replaced the inline rollback text with the planned s7/2 helper; classification, transactions and messages are exactly as planned
  Follow-up: none
```

```
D7
  Cause: stale-context
  Evidence: lib/gamio/store/sqlite/reader.ex:521 defines @scoped_tables, consumed by scope_views/2 (line 558) rather than a literal list inside query/6; pre-change, the single-run join test passed because an unscoped table name resolves to the main table with the same rows
  Why the plan missed it: The plan named the query/6 call site instead of the attribute that holds the list, and assumed the join query would fail without temp views in a one-run store (the same red-check subtlety feature 005 recorded as its D4)
  Fix applied: Appended the four history tables to @scoped_tables and added the history snapshot read (read_history/2, line 443) inside read_analysis_data/2 using the existing read_rows/3 helper; all planned assertions and behavior are unchanged
  Follow-up: none
```

```
D8
  Cause: plan-gap
  Evidence: test/gamio/commands/analyze_test.exs contains the valid-analyses list twice (the unknown-id test and the md/table error test); updating only the named one left the second failing against the 16-analysis catalog
  Why the plan missed it: The plan enumerated one occurrence of a string the file repeats, and prescribed separate alias lines where the file groups its test aliases on one line
  Fix applied: Updated both occurrences to the 16 sorted ids and extended the grouped alias with HistoryData; no assertion was weakened
  Follow-up: none
```

```
D9
  Cause: plan-gap
  Evidence: lib/gamio/analysis/catalog.ex:5 still said "eleven analyses of features 004 and 005" and lib/gamio/query/schema.ex:301 still said "all sixteen store tables" after Steps 13 and 14 changed those counts
  Why the plan missed it: The plan updated every test-side count but named no doc-side count in the two files it already edits
  Fix applied: Updated both doc strings to sixteen analyses and twenty tables in the same steps that changed the counts
  Follow-up: none
```
