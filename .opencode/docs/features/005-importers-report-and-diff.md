# Feature: 005 — Importers, report and diff

<!--
File name: .opencode/docs/features/005-importers-report-and-diff.md (NNN allocated by
init-context when it drafted the feature).
Expanded in place by plan-feature from the init-context outline: the outline's
intent, roles, stories and candidate criteria became §1, corrected where the
interviews of 2026-12-21 corrected them. This file is never renumbered and
never deleted.
-->

**Status:** done
**Author:** plan agent, approved by Luis Ezcurdia
**Date:** 2026-12-21
**Architecture version:** commit e31b4c6 of `.opencode/docs/architecture.md`,
revised 2026-12-22 with the shared decisions S1–S13 (Elixir 1.18 minimum,
JSON by default, bounded output, `gamio help`, non-dependency edge kinds)
**Build doc:** `.opencode/docs/builds/005-importers-report-and-diff.md`

---

## 1. Product requirements

### 1.1 Problem

Complexity is a risk only when the code is also poorly covered, and a list of
findings is useless when an architect has to write queries to read it. The
owner and the AI coding agent have no way to attach exported coverage, Credo
issues or Ecto associations to a run, no ranked view of complex uncovered
functions, no picture of how schemas relate, no Markdown document that pulls
analyses together, and no command that tells what changed between two runs.
Gamio's own layering rules are also not enforced by its tooling: the domain
layer could quietly take a dependency on Mix, Exqlite or File, and analysis
or renderer code could call a shell or evaluate a template. This feature adds
the three optional Elixir importers, the two analyses that consume imported
data, `report` with Markdown and Mermaid, `diff` between two runs, the
`analyze` text formats promised by feature 004, the extension of `module` and
`describe` to the new tables, and a custom Credo check that enforces the
project's purity rules locally and in CI.

### 1.2 Users and roles

- Owner (the developer or architect) — may run `collect` with the importer
  options and phases, `analyze`, `report`, `diff`, `module` and `describe`,
  and is the main reader of reports and comparisons.
- Ordinary member (the AI coding agent) — the same, on the owner's behalf;
  reads reports, diffs and findings without writing queries.
- Outsider — nothing: there are no accounts and no network access.
- Unauthenticated visitor — nothing: Gamio is a local command and opens no
  network port.

### 1.3 User stories

- As an architect, I want a Markdown report with Mermaid diagrams and a
  comparison of two snapshots, so that I can read the findings and what
  changed without querying anything.
- As the Gamio maintainer, I want the project's purity and layering rules
  checked by the project's own lint gate locally and in CI, so that the
  domain layer stays free of Mix, Exqlite and File and analysis paths never
  run code or shell commands.
- As an agent, I want to attach exported coverage, Credo JSON and Ecto
  associations to a run without Gamio running the target's tests or Credo,
  so that the facts come from artifacts the owner already produced.
- As an architect, I want complex, poorly covered functions ranked by risk
  and the Ecto association graph returned as data, so that I know where risk
  concentrates and how schemas relate.
- As an agent, I want `module` to include a module's coverage and issues and
  `describe` to document the new tables, so that one answer tells everything
  known about a module.

### 1.4 Acceptance criteria

1. Given an exported Erlang cover data file passed with `--coverage PATH`,
   when the coverage phase runs during `collect`, then one coverage record is
   stored for each measured module and one for each function whose line span
   contains executable lines, each with its covered and relevant line counts.
2. Given no coverage data, when an Elixir `collect` finishes successfully,
   then the coverage phase is recorded as skipped, no coverage is stored or
   invented as 100%, and the answer carries the warning that coverage is
   absent in the existing top-level `warnings` key.
3. Given a JSON file written by `mix credo --format json` passed with
   `--credo-json PATH`, when the Credo phase runs, then every issue is stored
   with its check, severity (Credo category), module (Credo scope reduced to
   the module part, or null), file, line and message.
4. Given an Elixir project with Ecto schema modules, when the Ecto phase runs,
   then each association is stored as an edge of its own kind `ecto_assoc`,
   separate from cross-references between modules, with aliases and
   `through:` chains resolved, and an unresolvable association is recorded as
   an unresolved reference instead of being dropped. The `ecto_assoc` kind
   declares `dependency: false`, so coupling analyses, report dependency
   graphs and diff edge counts ignore it unless a caller names it in
   `edge_kinds`. A module counts as a schema when it uses `Ecto.Schema` or
   holds a `schema`/`embedded_schema` block (wrapper macros included).
5. Given a run with coverage data, when `risk.untested_complexity` runs, then
   it returns functions with cyclomatic complexity of at least 5 and less
   than 80% line coverage, ordered by `complexity × uncovered lines` first,
   then complexity, unit, name, arity and kind, with the coverage, complexity,
   uncovered lines and score in each finding and the function's file and line
   as evidence. Like every analysis since feature 004, it returns all its
   findings; `analyze` and `report` apply the default limit (10).
6. Given a run with Ecto data and at least one association in scope, when
   `data.ecto_graph` runs, then it returns one finding carrying the graph as
   data: sorted node names and the sorted `ecto_assoc` edges with their file
   and line; with Ecto data but no matching edges it returns no findings.
7. Given two runs, when `gamio diff --from A --to B` runs, then the answer
   lists the units added and removed, the dependency cycles that appeared and
   disappeared, and `{from, to, delta}` for units, symbols, edges, unresolved
   references, total lines of code and total complexity (edges count only
   dependency kinds), plus covered and
   relevant line deltas when both runs hold coverage and total and
   by-severity issue deltas when both runs hold issues.
8. Given a run and a profile (`overview`, `boundaries` or `risk`), when
   `gamio report --profile NAME` runs, then stdout is the standard JSON
   document `{"ok":true,"data":{"run_id":N,"profile":NAME,"markdown":...}}`
   holding the whole Markdown document (never cut); with `--format md`
   stdout is that raw Markdown. The document has a Mermaid dependency graph
   of the scoped units with one arrow per `{from, to, kind}` (dependency
   kinds only) and at most 100 nodes, followed by `Graph truncated: showing
   N of M units.` when cut; an association diagram in `overview` when Ecto
   data exists; and the profile's analyses in fixed order, each cut to its
   default limit with `Showing N of M findings.` when cut, without color or
   images.
9. Given Gamio's source tree, when the custom Credo check (kept in
   `credo/checks/`, outside `lib/`, so a `prod` build never needs Credo) runs through
   `mix credo --strict` locally or in CI's existing Lint step, then any
   reference to `Mix`, `Exqlite` or `File` in `lib/gamio/domain/` is reported
   as an issue and fails the check.
10. Given the source tree, when the custom Credo check runs through
    `mix credo --strict`, then any call to `Code.eval_string`, `System.cmd` or
    `Mix.Shell.cmd` in `lib/gamio/domain/`, `lib/gamio/query/`,
    `lib/gamio/analysis/` or `lib/gamio/render/` is reported as an issue and
    fails the check.
11. Given any report or rendered analysis, when it is produced, then no
    template is evaluated as code and no shell command runs; the renderers
    and report builder are pure text composition over data and fall under
    the custom Credo check.
12. Given a target project, when `collect` imports coverage or Credo data,
    then Gamio runs neither the target's test suite nor Credo; it reads only
    the exported files the owner passed and fails that phase with a plain
    message when a file is missing or invalid, storing nothing.
13. Given a run holding coverage and Credo issues, when `gamio module NAME`
    runs, then the dossier gains the module's coverage totals with per-symbol
    coverage and the issues matching the unit's module or file; with no
    coverage the coverage value is null; given any run, `gamio describe`
    documents the `coverage` and `issues` tables and lists the two new
    analyses for an Elixir run.
14. Given a run without the imported data an analysis requires, when
    `analyze` runs that analysis, then the answer is `ok: false` with a
    message naming the missing data and the collect option to use; when
    `report` includes that analysis, the report still succeeds and renders a
    not-collected note in place of that section's findings.
15. Given invalid input to `report` (missing or unknown profile, unknown
    format, extra arguments, unknown option, bad scope, unknown run, missing
    store), then
    the answer is the standard JSON error document and exit status 1.
16. Given an analysis and a run, when `analyze ID --format md` or
    `--format table` runs, then stdout is the rendered Markdown findings
    document or plain-text findings table respectively and exit status is 0;
    JSON remains the default, unknown formats fail naming the valid formats,
    and errors stay the standard JSON error document.
17. Given `collect` phase and path options, then `--coverage PATH` activates
    the coverage phase and implies source and groups, `--credo-json PATH`
    activates the Credo phase, `ecto` runs only when named in `--phases`
    (implying source and groups), naming `coverage` or `credo` in `--phases`
    without its path fails before any extractor runs, paths on a non-Elixir
    language set fail the mixed-language rule, and the default phases stay
    source, beam, groups and xref.
18. Given an existing version 1 store, when `collect` writes to it, then the
    store is upgraded to schema version 2 in one transaction creating the new
    tables and setting the version while keeping earlier runs; read-only
    commands on a version 1 store answer `ok: false` with a message naming
    the store path, version 1 and version 2 and saying to run `gamio collect`
    to upgrade. The upgrade also adds the edge-kind `dependency` column
    (default 1).
19. Given `gamio help`, then the command list includes `diff` and `report`
    with their options, `analyze`'s `--format json|md|table`, and
    `collect`'s `--coverage` and `--credo-json` options.

### 1.5 Out of scope

- Running the target's test suite or Credo to obtain coverage or issues.
- LCOV or any coverage format other than Erlang `.coverdata`.
- HTML and Livebook reports, treemaps, PNG and SVG images, and the Graphviz
  program.
- History in reports and in `diff`; feature 006 decides whether a profile or
  a comparison includes history.
- New extractors for languages other than Elixir; the Ecto, coverage and
  Credo phases are part of the built-in Elixir extractor.
- Changing the facts file schema version (it stays 1; new record types are
  additive), adding dependencies, or writing report files to disk.
- `--format` values for commands other than `analyze` and `graph`'s existing
  Mermaid output; `report` takes only `json` (default) and `md`.
- Blaming or ranking people; there is no people data in this feature.

### 1.6 Open questions resolved

The outline's intent, roles and out-of-scope list were confirmed at Gate 1
with the corrections recorded below. The outline's candidate criteria 1–12
became AC1–AC12 with corrections, and AC13–AC18 were added by the
interviews. The outline's open questions about coverage formats, report
profiles, analyze formats, the Credo/rules enforcement and the self-audit
mechanism are all resolved below.

| # | Question | Answer |
| --- | --- | --- |
| Q0 | Confirm expanding outline 005 as restated: optional Elixir importers, two analyses, `report`, `diff` and self-audit against features 002–004 as drafted? | Confirmed; proceed to the interview. |
| Q1 | Which analyses belong in each of the three `report` profiles? | Curated sets: `overview` = `size.largest_modules`, `complexity.hotspots`, `coupling.hubs`, `coupling.cycles`, `coupling.compile_time_chains`, `data.ecto_graph`; `boundaries` = `boundaries.cross_app`, `boundaries.namespace_leaks`, `coupling.cycles`; `risk` = `risk.untested_complexity`, `complexity.hotspots`, `coupling.hubs`, `hygiene.undocumented_public`, `hygiene.dead_candidates`. Fixed order per profile. |
| Q2 | Which exported coverage formats should the coverage importer read? | `.coverdata` only, read with OTP's `:cover` module. LCOV is out of scope. |
| Q3 | How should AC-5 (no `Code.eval_string`, `System.cmd` or `Mix.Shell.cmd` in the four pure directories) be enforced? | One custom Credo check configured in `.credo.exs`; `mix credo --strict` fails on any match. |
| Q4 | How should Gamio audit itself (domain modules reference no `Mix`, `Exqlite` or `File`) and run in CI? | Initially: CI escript step plus the same local commands on a clean worktree. Superseded by E8 after the feasibility check: the store run cannot observe external references, so one extended custom Credo check enforces it locally and in CI's existing Lint step. |
| Q5 | What should `gamio diff --from A --to B` compare for "the change in each metric"? | Always six run totals: units, symbols, edges, unresolved references, total lines of code and total complexity. When both runs hold coverage, also covered/relevant lines; when both hold issues, total and by-severity issue counts. Each is `{from, to, delta}`; modules added/removed by name and language; cycles from `coupling.cycles` compared as member sets with layering. |
| Q6 | What does `gamio report --scope X` mean? | A namespace scope passed as `scope` to every profile analysis that accepts it, using feature 004's dot-boundary rule; default is the whole project. |
| Q7 | What should `report` do when a profile includes an analysis whose imported data the run lacks? | The report succeeds; analyses whose input exists run and render, and the section with missing data renders a not-collected note instead of findings; no coverage is invented. |
| Q8 | Should 005 extend `module` with issues and coverage and keep `describe`'s schema complete for the new tables? | Yes: `module` gains issues and coverage, `describe` lists the `coverage` and `issues` tables and the new `ecto_assoc` edge kind; added as AC13. |
| Q9 | How should the owner supply coverage and Credo data to `collect`? | Paths to exported files: `--coverage PATH` for Erlang cover data and `--credo-json PATH` for `mix credo --format json` output; each path activates its phase. Gamio runs neither the target's tests nor Credo. |
| G1 | Product summary corrections before engineering questions? | None — confirmed as summarised. |
| E1 | How should Credo JSON's missing `severity` and `module` be mapped? | `severity` is the JSON `category` string; `module` is Credo's `scope` reduced to its module part by Credo's own rule, or null when `scope` is null. |
| E2 | What happens to an existing version 1 store when schema version 2 adds `coverage` and `issues`? | Migrate on write inside one transaction, keeping earlier runs; read-only commands reject version 1 with a message naming the path, both versions and telling the user to run `gamio collect` to upgrade. |
| E3 | How do `--phases`, `--coverage` and `--credo-json` decide which importer phases run? | Phases are opt-in (`coverage`, `credo`, `ecto` added to valid `--phases`, default unchanged `source,beam,groups,xref`); `--coverage PATH` implies coverage plus source and groups; `--credo-json PATH` implies credo; `ecto` is listed in `--phases` and implies source and groups. Naming coverage or credo in `--phases` without its path fails before anything runs. Missing coverage still records the phase skipped and adds one warning that coverage is absent. |
| E4 | What shape does `data.ecto_graph` return? | One finding (`id` `data.ecto_graph`, severity `low`, title `Ecto association graph`, subject `Ecto schema graph`) whose metrics hold sorted `nodes` and `edges` for `ecto_assoc` edges whose endpoints are in scope; `[]` when Ecto data exists but no association matches; error when the run has no Ecto data. |
| E5 | Should 005 add the Markdown and table formats that feature 004 deferred for `analyze`? | Yes: `analyze --format json|md|table`, where `md` and `table` print the rendered document on stdout and errors remain JSON; `report` stays Markdown-only. Revised 2026-12-22 (S6, S7): JSON is always the default; `report --format json|md` answers JSON with `data.markdown` unless `md` is asked for. |
| E6 | What Mermaid content should each report profile include? | Every report begins with a scoped dependency graph Mermaid block; `overview` adds an Ecto association graph block when Ecto data exists. Sections follow in fixed analysis order with not-collected notes or `No findings.`. |
| E7 | What makes a function both complex and poorly covered for `risk.untested_complexity`, and how is it ranked? | Complexity ≥ 5 and coverage ratio < 0.8 with relevant lines > 0; risk score `complexity × (relevant_lines − covered_lines)`; order score descending, complexity descending, unit, name, arity, kind; limit default 10 (1..1000); scope filters the unit name. |
| E8 | Feasibility correction to Q4: feature 004's xref phase drops references to external modules, so no store run can show `File`, `Mix` or `Exqlite` references. How should AC9 be enforced? | Extend the same custom Credo check to flag references to `Mix`, `Exqlite` or `File` in `lib/gamio/domain/`; it runs under `mix credo --strict` locally and in CI's existing Lint step; AC9 is reworded to this source-tree check. |
| E9 | Outline note: how is Gamio's own facts database kept out of git before self-audit? | Already resolved by feature 001: the writer creates `.gamio/.gitignore` containing `*` when it creates the store directory (AC10 of feature 001), so the default store never dirties the tree. |
| G2 | Engineering design summary corrections before writing both docs? | None — confirmed as summarised. |
| R1 | Plan review of 2026-12-22: what changes? | Approved by the owner: Elixir 1.18 minimum; JSON default for `report` (`data.markdown`) and text only on request; collapsed, capped report graphs; `gamio help` entries; `ecto_assoc` is a non-dependency edge kind (`dependency: false`), so coupling analyses, report graphs and diff edge counts skip it by default; schema detection also accepts `schema`/`embedded_schema` blocks; the Credo check moves to `credo/checks/` (Credo is dev/test only); coverage export in tests runs in a separate OS process; the coverage importer loads `:tools` and catches `:cover`'s exit on invalid files; `Gamio.Report` composes data only and the `report` command runs the analyses; the build is split into 7 pull requests. |

---

## 2. Design decisions

Plain language. Exact paths, signatures, columns and messages are in the build
doc.

### 2.1 Design considered

**Importer phases.** Option A: coverage, Credo and Ecto are three new Elixir
extractor phases; paths to exported files activate coverage and Credo while
Ecto is opted in through `--phases`, and each phase reports its own status,
counts and failures. Option B: the importers run inside `collect` in Gamio's
own process, or run every time by default, or execute Credo inside the
target. Chosen: A, because facts enter the store only through the facts file
(design rule 15, decision D-13), Gamio never runs the target's tests or
Credo (AC12), and opt-in phases keep default collection unchanged (rule 14).

**Coverage and issue facts.** Option A: one `coverage` record per unit and per
symbol with covered and relevant line counts, plus one `issue` record per
Credo issue; the store keeps two new tables and bumps the store schema to
version 2, migrating a version 1 store on write while rejecting it on reads.
Option B: store raw per-line coverage or put coverage in unit attributes, and
reject version 1 stores outright. Chosen: A, because counts are the facts the
risk analysis needs, language-specific details stay data (rule 15), and
migrating on write keeps earlier runs intact (rule 3).

**Credo input.** Option A: read a JSON file the owner exported with
`mix credo --format json`, decoded with Elixir's built-in `JSON` module
inside the extractor so the target needs no dependency, mapping `category` to severity
and Credo's `scope` to module. Option B: run `mix credo --format json` inside
the target and parse its output, which requires Credo in the target and
executes its checks during collect. Chosen: A, because it keeps Gamio outside
the target's tooling and makes the file format the contract (decisions D-14,
rule 8).

**Ecto associations.** Option A: parse the project's source AST for modules
using `Ecto.Schema` and association macros, resolve aliases and `through:`
chains against recorded schemas, declare the `ecto_assoc` edge kind and write
ordinary edges; unresolved targets become unresolved records. Option B:
introspect `__schema__/1` on compiled modules, which loads project code and
needs Ecto compiled and started. Chosen: A, because extraction must not load
or execute target modules (rule 8), and the facts format already has edges
and unresolved records for references (rule 3).

**Analysis data boundary.** Option A: extend the existing read-only run
snapshot with phases, coverage, issues and unresolved rows, and keep the two
new analyses as pure functions over the snapshot, with `data.ecto_graph`
returning one graph finding. Option B: let the analyses query the store
directly or return a bespoke non-finding graph shape. Chosen: A, because
analyses never touch a database or file (section 4), every analysis keeps the
seven-field finding contract (rule 10), and missing data is distinguishable
from empty data through phase availability.

**Report and diff composition.** Option A: the `report` command runs the
fixed profile analyses (cut to each one's default limit) and a pure report
builder composes those sections, the scoped and collapsed dependency graph
(at most 100 nodes) and the optional Ecto graph into a document, rendered by a Markdown text renderer behind the
`Gamio.Renderer` behaviour; a pure diff comparator compares snapshots plus the
cycle groups `coupling.cycles` computes, and `analyze --format md|table` uses
the same text renderer layer. Option B: write per-command Markdown string
concatenation inside each command, or evaluate a template. Chosen: A,
because text renderers live under `lib/gamio/render/` and stay free of shell
and code evaluation (rules 1, 6 and 10), and `--format` then works for the
analysis command feature 004 promised.

**Purity enforcement.** Option A: one custom Credo check, kept in
`credo/checks/` outside `lib/` because Credo is a dev/test dependency, checks the four
pure directories for `Code.eval_string`, `System.cmd` and `Mix.Shell.cmd`,
and `lib/gamio/domain/` for `Mix`, `Exqlite` and `File`; it is wired into
`.credo.exs` so `mix credo --strict` runs it locally and in CI's existing
Lint step. Option B: a `mix xref`-based test or a CI grep. Chosen: A,
because feature 004's xref drops external module references so a store run
cannot observe `File`, `Mix` or `Exqlite` (E8), Credo inspects the AST and
runs in the existing quality gate, and architecture §2 allows this custom
check for feature 005.

### 2.2 What changes

- **Data:** The store schema moves to version 2 with two new tables:
  `coverage` (per unit and per symbol covered and relevant line counts) and
  `issues` (Credo issues with check, severity, module, file, line and
  message). A version 1 store is upgraded on the next write and rejected by
  read-only commands until then. The facts file keeps schema version 1 and
  gains two additive record types, `coverage` and `issue`; the Elixir
  extractor also declares the `ecto_assoc` edge kind with the optional
  `dependency: false` field, stored in a new `edge_kinds.dependency` column
  (default 1). `describe` documents 16 tables and 11 Elixir analyses; the run snapshot carries phases,
  coverage, issues and unresolved rows.
- **Behavior and rules:** The built-in Elixir extractor gains `coverage`
  (OTP `:cover` over `.coverdata`), `credo` (exported JSON with a
  Elixir's built-in `JSON.decode/1`) and `ecto` (source-AST associations) phases and
  always records seven phase results (phase counts list only non-zero
  numbers). `coverage` and `ecto` also run the source phase, which their
  importers read; the groups phase always runs. Each importer replaces
  one stub function of the entry script `extractor.exs` and joins the
  `@files` list of `Gamio.Extract.BuiltinElixir`. `collect` accepts `--coverage`,
  `--credo-json` and the three new phase names, applies the opt-in
  activation rules, and warns when Elixir coverage is absent.
  `risk.untested_complexity` and `data.ecto_graph` join the catalog with
  explicit missing-data errors. `module` includes coverage and issues.
  `report` composes curated profiles, Mermaid graphs and not-collected
  notes; `diff` compares units, cycles and metrics; `analyze` accepts `md`
  and `table` formats. The custom Credo check enforces the purity rules.
- **Screens and routes:** `collect` gains `--coverage PATH`,
  `--credo-json PATH` and phase values `coverage`, `credo`, `ecto`;
  `report --profile overview|boundaries|risk [--scope NAME] [--format
  json|md] [--run ID] [--db PATH]` prints the JSON document with the whole
  Markdown in `data.markdown`, or the raw Markdown with `--format md`
  (errors are JSON, exit 1); `diff --from ID
  --to ID [--db PATH]` prints the standard JSON document; `analyze --format`
  accepts `json` (default), `md` and `table`; `module` adds `issues` and
  `coverage`; `describe` lists the new tables and analyses; `gamio help`
  lists `report`, `diff` and the new options. Empty results,
  missing data and invalid input all have explicit plain-message states.
- **Access:** Unchanged. The owner and the ordinary member may run every
  command; an outsider and an unauthenticated visitor get nothing, because
  there are no accounts and no network access. Only `collect` writes, and it
  is the only command that upgrades a version 1 store. Every read command
  opens the store read-only and leaves the database file unchanged.
- **Background work:** None. No process, schedule, retry or cache is added;
  each command is one synchronous call and running it again produces the
  same result.
- **Configuration:** No environment variable and no project configuration
  file. Per-call options are the only knobs: coverage and Credo file paths,
  phase selection (default `source,beam,groups,xref`), report profile
  (required), optional namespace scope, coverage and Credo formats are fixed
  (`.coverdata` and Credo JSON), risk limit defaults to 10 (1..1000,
  applied by `analyze` and `report`), and `analyze` and `report` formats
  default to `json`.

### 2.3 External dependencies

- **OTP `:cover` (Erlang standard library, inside the Elixir extractor).**
  Relied on to start a local cover server, import a `.coverdata` file,
  list its imported modules and analyse per-module line call counts
  (`{{Module, Line}, Calls}`), then stop the server. Mix prunes the code
  path, so the importer first calls `Mix.ensure_application!(:tools)`.
  `:cover.import/1` exits (it does not return an error) on a file that is
  not cover data; the importer catches that exit. When the file is missing,
  unreadable or not valid cover data, the coverage phase records `failed` with a plain message naming the
  file, `collect` answers `ok: false` and stores nothing. The owning module
  is the extractor's coverage importer under `priv/extractors/elixir/`.
- **Credo JSON files (exported by `mix credo --format json`).** Relied on as
  a file contract: an object with an `issues` array whose entries carry
  check, category, filename, line_no, message and scope. Gamio never runs
  Credo or loads it in the target; when the file is missing, is not JSON, or
  lacks a required field, the Credo phase records `failed` with a message
  naming the file or the issue index and field, `collect` answers `ok: false`
  and stores nothing. The owning module is the extractor's Credo importer.
- **Elixir source conventions for Ecto (`use Ecto.Schema` or a
  `schema`/`embedded_schema` block, association macros and `alias`).** Read as source text only; Ecto is not a dependency
  of Gamio or the extractor. Unresolved or non-schema association targets
  become unresolved records and never fail the phase. The owning module is
  the extractor's Ecto importer.
- **SQLite through the existing store adapter.** Relied on for the new
  tables, the version 1 to 2 migration on write, and read-only queries for
  the snapshot, dossier and run-scoped query views. No new external program,
  no network call and no new dependency.

### 2.4 Assumptions and risks

- Features 002, 003 and 004 are finished (`Status: done`) and the tree is
  clean before this build starts; this plan extends their extractor, store,
  command and analysis shapes as drafted.
- OTP `:cover.import/1`, `:cover.imported_modules/0` and
  `:cover.analyse/3` behave as probed on 2026-12-22 (OTP 29): analyse
  returns `{{Module, Line}, Calls}`, and import exits on invalid data. The
  coverage test exports a real `.coverdata` file from the compiled fixture
  in a separate `mix run` process, so it never touches the `:cover` server
  that `mix test --cover` uses in Gamio's own VM.
- Credo's `line_no` is assumed to be an integer on every issue; an issue
  with a null `line_no` fails the Credo phase with a message naming its
  index (unverified for every Credo check).
- Credo 1.7's JSON formatter emits `check`, `category`, `filename`,
  `line_no`, `message` and `scope` as the importer expects; the build uses a
  hand-written fixture copied from that contract, and a real-golden mismatch
  stops the importer step instead of guessing fields.
- Elixir's parser yields the association and alias node shapes the Ecto
  importer walks on every supported Elixir version; the generated Ecto
  fixture exercises aliases and a `through:` chain, and any shape mismatch
  stops that step with the observed AST.
- The existing test suite's goldens and counts that assume 4 phases, 14
  tables, 92 schema columns, a 9-analysis catalog or all-kinds edge
  defaults are updated in this build's steps; the build
  doc lists every affected assertion so no check is weakened.
- Version 1 stores keep earlier runs through the write migration; a read-only
  command refuses until then. The migration adds the new tables and the
  `edge_kinds.dependency` column (default 1); it never rewrites fact rows.
- The custom Credo check is the one custom check architecture §2 allows. It
  lives in `credo/checks/` and is loaded by `.credo.exs`, never compiled
  into the package (a `prod` build has no Credo); it
  inspects ASTs rather than text, so comments and strings do not trigger
  false issues, and it does not replace or relax any default Credo check.
- `:cover` may print analysis notices to the captured extractor output; that
  output stays captured by the launcher and never reaches Gamio's stdout.

---

## 3. How we verify

Every criterion is proven by an ExUnit test or a deterministic command; the
project has a runner and every result is observable by command, so there are
no human rows.

| AC | What proves it | Kind |
| --- | --- | --- |
| AC1 | `Gamio.Extract.BuiltinElixirTest` "coverage phase records module and symbol coverage from a cover data file" | test |
| AC2 | `Gamio.Commands.CollectTest` "collect without --coverage warns and records the coverage phase skipped" and `Gamio.Store.SQLite.ReaderTest` "analysis_data reports coverage absent without rows" | test |
| AC3 | `Gamio.Extract.BuiltinElixirTest` "credo phase stores issues with check, severity, module, file, line and message" | test |
| AC4 | `Gamio.Extract.BuiltinElixirTest` "ecto phase records associations as ecto_assoc edges and resolves through chains", "an unresolvable association is an unresolved reference" and "a module with a schema block but a wrapper use is a schema"; `Gamio.Analysis.CouplingCyclesTest` "non-dependency edge kinds form no cycle unless named" | test |
| AC5 | `Gamio.Analysis.RiskUntestedComplexityTest` ranking, threshold, scope and missing-coverage tests plus `Gamio.Commands.AnalyzeTest` "risk.untested_complexity runs on the imports fixture" | test |
| AC6 | `Gamio.Analysis.DataEctoGraphTest` graph shape, scope, empty and missing-data tests plus `Gamio.Commands.AnalyzeTest` "data.ecto_graph returns the association graph" | test |
| AC7 | `Gamio.DiffTest` metrics, added/removed units and cycle comparison plus `Gamio.Commands.DiffTest` "diff compares two runs and leaves the store unchanged" | test |
| AC8 | `Gamio.Commands.ReportTest` JSON default and hand-written `--format md` golden (boundaries), exact risk and overview sections, `sections/3` order; `Gamio.ReportTest` collapse, 100-node cap and Ecto graph; `Gamio.Render.MarkdownTest` report formatting and truncation lines | test |
| AC9 | `Gamio.Credo.LayerRulesTest` (`test/credo/layer_rules_test.exs`) "reports Mix, Exqlite and File references in lib/gamio/domain", `mix credo --strict`, `MIX_ENV=prod mix compile --warnings-as-errors`, and `grep -n "mix credo --strict" .github/workflows/ci.yml` | test + command |
| AC10 | `Gamio.Credo.LayerRulesTest` "reports Code.eval_string, System.cmd and Mix.Shell.cmd in the four pure directories" and `mix credo --strict` | test + command |
| AC11 | `Gamio.Credo.LayerRulesTest` purity cases covering `lib/gamio/domain/` (which holds `Gamio.Report` and `Gamio.Diff`) and `lib/gamio/render/`, plus `Gamio.Commands.ReportTest` "report is deterministic and writes nothing" | test |
| AC12 | `Gamio.Extract.BuiltinElixirTest` coverage and Credo importer tests running on a fixture with no test directory and no Credo dependency, plus `grep -n "mix test\\|Mix.Task" priv/extractors/elixir/coverage.ex priv/extractors/elixir/credo.ex` printing nothing (004's `xref.ex` calls `Mix.Task.run("compile", ...)` on purpose) | test + command |
| AC13 | `Gamio.Store.SQLite.ReaderTest` `module_info` coverage/issues tests, `Gamio.Commands.ModuleTest` updated goldens, `Gamio.Commands.DescribeTest` and `test/golden/describe.json` | test |
| AC14 | `Gamio.Analysis.RiskUntestedComplexityTest` and `Gamio.Analysis.DataEctoGraphTest` missing-data errors plus `Gamio.Commands.ReportTest` "missing imported data renders a not-collected note" | test |
| AC15 | `Gamio.Commands.ReportTest` invalid profile, format, scope, argument, run and store tests and `Gamio.Interface.CLITest` "report errors stay JSON with status 1" | test |
| AC16 | `Gamio.Commands.AnalyzeTest` md/table format tests, `Gamio.Render.MarkdownTest` findings tests and `Gamio.Render.TableTest` | test |
| AC17 | `Gamio.Commands.CollectTest` coverage, credo-json, ecto phase, missing-path, mixed-language and default-phase tests | test |
| AC18 | `Gamio.Store.SQLite.SchemaTest` and `Gamio.Store.SQLite.ReaderTest` version 1 migration and rejection tests plus `Gamio.Commands.CollectTest` "collect upgrades a version 1 store keeping its runs" | test |
| AC19 | `test/golden/help.json` compared by feature 003's help test, run in build Step 25 | test |

---

## 4. Deviations
Filled by the builder.

| # | Build step | Plan said | Built instead |
| --- | --- | --- | --- |
| D1 | 1 | Update only the exact `counts` maps in facts/ingest/exploration/collect tests | Also changed the unknown-type example record in `unknown_record_and_field.jsonl` from `coverage` to `mystery` and updated the two warning expectations, because `coverage` became a known, validated record type |
| D2 | 1 | Duplicate-coverage test: header line 1 plus two identical coverage rows gives the duplicate error on line 3 | Built the duplicate case with group and unit definition lines, expecting line 5 (first on line 4), because reference checks run before duplicate checks, so a header-only file cannot reach the duplicate error |
| D3 | 3 | Writer reads `file.coverage`/`file.issues`; no mention of the hand-built file map in the rollback test | Added `coverage: []` and `issues: []` to that map in `writer_test.exs` |
| D4 | 4 | Red check: scoped coverage/issues queries fail before the change with `no such table` | The tests as written pass before the change (one seeded run: an unscoped name resolves to the main table with the same count); the scoped-table change was still made exactly as planned |
| D5 | 12 | Replacement `collect.ex` sets both run timestamps at store time | Retained the pre-extractor `started_at` capture (passed through `continue/7`/`store/6`), because an existing test requires the run span to cover extractor time |
| D6 | 12 | Upgrade test: "make a database with the current schema", then downgrade it to version 1 | Test creates `.gamio/` and the schema with `SQLite.open_write/1` before executing the downgrade statements |
| D7 | 16 | No moduledoc change in the catalog step | Updated the catalog moduledoc from nine to eleven analyses |
| D8 | 17 | Do.1 grep for the old edge-kinds description must list only files in the step | The grep substring also matches `coupling_compile_time_chains.ex` (explicitly unchanged), `api.ex` and `help.json` (the `graph` option); those were left unchanged. Also removed the now-unused `declared_names/1` helpers from the four switched analyses |
| D9 | 22 | Add a `report` clause to `Gamio.API` with the same cwd check as the other commands | Added a `"report"` entry to the existing `@commands` map (the generic dispatch performs the cwd check); the moduledoc command sentence was rewrapped to one line so Step 25's replacement text matches |

---

## 5. Drifts

```
D1
  Cause: plan-gap
  Evidence: test/fixtures/facts/unknown_record_and_field.jsonl used a coverage record as its unknown-type example; after Step 1 that record fails validation (missing unit), breaking the warning tests in facts_test.exs and ingest_test.exs
  Why the plan missed it: the plan inventoried counts-map assertions but not the fixture that used coverage as the unknown type
  Fix applied: record type changed to mystery in the fixture; both expected warnings updated to match
  Follow-up: none
```

```
D2
  Cause: infeasible
  Evidence: Gamio.Facts.parse/1 runs check_references/1 before check_duplicates/1 (lib/gamio/facts.ex), so header plus coverage rows alone yields the dangling-unit error, never the duplicate error
  Why the plan missed it: the stated line numbers were derived without the group/unit lines the reference check requires
  Fix applied: duplicate case built with group and unit lines (coverage on lines 4-5); bad-symbol and dangling cases keep the planned line 2 messages
  Follow-up: none
```

```
D3
  Cause: plan-gap
  Evidence: the hand-built file map in writer_test.exs ("write_run rolls back on a constraint failure") predates the coverage/issues keys the writer now reads
  Why the plan missed it: the plan listed parsed-file flows only
  Fix applied: added coverage: [] and issues: [] to that map
  Follow-up: none
```

```
D4
  Cause: plan-gap
  Evidence: Reader.query/6 temp views shadow main tables; without the view and with a single seeded run, unqualified coverage resolves to main.coverage with the same count, so the new tests passed before Do.1
  Why the plan missed it: the red check assumed a missing view means a missing table
  Fix applied: none to the code (implemented as planned); recorded here so a future two-run assertion can strengthen the test
  Follow-up: none
```

```
D5
  Cause: stale-context
  Evidence: test "records the start before the extractor runs and the finish after it" (collect_test.exs) requires started_at to precede extraction; the plan's collect block set both timestamps after extraction
  Why the plan missed it: the replacement file was written against a version without the started_at plumbing other steps of feature 002 had added
  Fix applied: restored started_at capture at the start of collect/4 and threaded it to store/6; finished_at still taken at store time
  Follow-up: none
```

```
D6
  Cause: unclear-instruction
  Evidence: "make a database with the current schema" does not name the call that creates it; a bare Exqlite open creates an empty file with no tables
  Why the plan missed it: the schema-creation call (SQLite.open_write/1) was left implicit
  Fix applied: test creates the parent directory and opens the store with SQLite.open_write/1 (aliased for Credo), then runs the downgrade statements on that connection
  Follow-up: none
```

```
D7
  Cause: plan-gap
  Evidence: lib/gamio/analysis/catalog.ex moduledoc said "nine analyses"
  Why the plan missed it: the step listed code and test edits but not the moduledoc count
  Fix applied: moduledoc now reads eleven analyses (features 004 and 005)
  Follow-up: none
```

```
D8
  Cause: plan-gap
  Evidence: grep -rln "default: every kind the run declares." lib test printed coupling_compile_time_chains.ex, api.ex and help.json in addition to the step's files; the four switched analyses also each held a declared_names/1 helper used only by the replaced call
  Why the plan missed it: the grep pattern is a substring of the compile-time-chains description and of the graph help text, and the helper removal was not listed
  Fix applied: left the three extra files unchanged per Do.3's intent; removed the four unused helpers (compiler warnings-as-errors requires it)
  Follow-up: none
```

```
D9
  Cause: stale-context
  Evidence: lib/gamio/api.ex dispatches through the @commands map in a generic run/3 with require_cwd/1; there are no per-command clauses to extend
  Why the plan missed it: the step was written against a clause-per-command dispatch shape
  Fix applied: added "report" => Report to @commands (cwd check unchanged, in the generic clause) and rewrapped the moduledoc registered-commands sentence to the single-line form Step 25 replaces
  Follow-up: none
```
