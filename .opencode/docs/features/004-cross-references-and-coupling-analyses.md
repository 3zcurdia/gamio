# Feature: 004 — Cross-references and coupling analyses

<!--
File name: .opencode/docs/features/004-cross-references-and-coupling-analyses.md (NNN allocated by
init-context when it drafted the feature).
Expanded in place by plan-feature from the init-context outline: the outline's
intent, roles, stories and candidate criteria became §1, corrected where the
interviews of 2026-12-21 corrected them. This file is never renumbered and
never deleted.
-->

**Status:** done
**Author:** plan agent, approved by Luis Ezcurdia
**Date:** 2026-12-21; revised 2026-12-22 after the plan audit
**Architecture version:** commit ed593ce of `.opencode/docs/architecture.md`
**Build doc:** `.opencode/docs/builds/004-cross-references-and-coupling-analyses.md`

---

## 1. Product requirements

### 1.1 Problem

Architecture erosion shows in what depends on what: cycles, overloaded hubs
and calls across boundaries. The owner and the AI coding agent working for
the owner cannot see those shapes in one command today: checking them takes
expensive reading and build runs, so erosion goes unnoticed while the code
drifts away from its intended layering. This feature makes cross-references
and the nine analyses that need only collected source, BEAM and
cross-reference facts available through one read-only command, so the same
collect-then-analyze flow works on a fresh project that does not depend on
Gamio.

### 1.2 Users and roles

- Owner (the developer or architect) — may run `collect` with the
  cross-reference phase and may run `analyze` to read the nine analyses.
- Ordinary member (the AI coding agent) — the same, on the owner's behalf;
  the main reader of findings and their evidence.
- Outsider — nothing: there are no accounts and no network access.
- Unauthenticated visitor — nothing: Gamio is a local command and opens no
  network port.

### 1.3 User stories

- As an agent, I want to run a named analysis such as `coupling.cycles` and
  get findings with file and line evidence, so that I can open the source and
  check each one.
- As an architect, I want to know which modules form dependency cycles and
  which order would remove the cycles, so that I know where to start.
- As an architect, I want the highest-degree hub modules and the modules
  that cause wide compile-time recompilations, so that I can focus
  refactoring where coupling and build cost are concentrated.
- As an owner or agent, I want boundary violations and hygiene gaps —
  cross-application edges, calls into internal namespaces, undocumented
  public functions and public functions with no inbound reference — optionally
  scoped to one namespace, so that I can check one area without reading every
  finding.
- As an agent, I want `describe` to list the nine analyses with the question
  each answers and its parameters, so that I can form a valid `analyze` call
  without reading Gamio's source.

### 1.4 Acceptance criteria

1. Given a generated single-application Mix project standing for a fresh
   Phoenix app and a generated umbrella project, neither listing Gamio in its
   `mix.exs`, when `gamio collect` and then
   `gamio analyze coupling.cycles --format json` run, then both commands
   succeed with exit status 0 and print one JSON document with `ok: true`
   (AC-1 of `AUDIT.md` section 6.6, with generated proxy fixtures as in
   feature 002).
2. Given a run with modules that form a cycle, when `coupling.cycles` runs,
   then each cyclic group is one finding that lists its members, a
   suggested layering (modules the others depend on first) and the
   `break_edges` whose removal breaks the cycle, and whose evidence carries
   the file and line of the edges inside the cycle.
3. Given the fixture umbrella project, when `collect` and then
   `coupling.cycles` run, then the decoded answer matches the golden file
   `test/golden/analyze_coupling_cycles.json` and the command exits 0 (the
   exit check of phase P3 in `AUDIT.md` section 8).
4. Given an analysis id that is not in the catalog, when `gamio analyze`
   runs, then the answer is `ok: false` with a message naming the unknown id
   and the valid ids.
5. Given any of the nine analyses, when it returns findings, then each
   finding has the fields `id`, `severity`, `title`, `subject`, `metrics`,
   `evidence` and `rationale`, its evidence locations are sorted by file
   and line and capped at 20, and `metrics["evidence_total"]` gives the
   count before the cap (`AUDIT.md` section 6.5). The `analyze` answer
   carries `total` (findings before the limit) and `truncated`.
6. Given a run, when each of `size.largest_modules`, `complexity.hotspots`,
   `coupling.hubs`, `coupling.cycles`, `coupling.compile_time_chains`,
   `boundaries.cross_app`, `boundaries.namespace_leaks`,
   `hygiene.undocumented_public` and `hygiene.dead_candidates` runs, then it
   returns its findings in an order that does not change between runs.
7. Given a namespace `Foo`, when an analysis scoped to it runs, then
   `Foo.Bar` is inside the scope and `Food` is not (`AUDIT.md` idea K-11).
8. Given the same graph, when DSM and centrality run on it twice, then they
   return the same result. Both are pure functions, and their examples run
   as doctests that act as golden cases.
9. Given this feature built, when `gamio describe` runs, then the catalog
   lists the nine analyses for an elixir run, the question each answers, its
   parameters and its languages; `gamio help` lists the `analyze` command
   and its options.
10. Given an analysis whose `languages/0` does not include any of the run's
    languages, when `gamio analyze` runs it, then the answer is `ok: false`
    with a message naming the languages it supports.

### 1.5 Out of scope

- `risk.untested_complexity` and `data.ecto_graph`, which need imported data
  (feature 005).
- The five history analyses (feature 006).
- Treemaps, PNG and SVG images, the Graphviz program and HTML output.
- Non-Elixir extractors and their cross-reference phases: the store schema,
  the fact records, the domain functions and the analyses stay
  language-neutral, but only the built-in Elixir extractor records
  cross-references in v0.1.
- `--format` values other than `json` for `analyze`; Markdown and table
  renderers arrive with feature 005.
- Changing the facts-file schema version or adding store tables: the existing
  `edge_kind` and `edge` records and `edges`/`edge_kinds` tables carry this
  feature's data.

### 1.6 Open questions resolved

The outline's problem, roles, stories and out-of-scope list were confirmed
at Gate 1, with three added stories and one added out-of-scope item as
recorded below. The outline's three planning notes became questions E1–E6
below; Gate 1 and Gate 2 had no corrections.

| # | Question | Answer |
| --- | --- | --- |
| Q0 | Confirm expanding outline 004 in place as restated: the Elixir extractor's xref phase, language-neutral edge facts, pure DSM and degree centrality (with doctests), the nine-analysis catalog filled into describe, and the analyze command with findings, evidence, scope and language checks — planned against features 002 and 003 as already drafted? | Proceed as restated. |
| Q1 | Does the problem statement stay as the outline states it? | Keep outline problem: expensive, unnoticed architecture erosion in projects Gamio must not modify. |
| Q2 | Keep the outline's roles unchanged: owner and ordinary member may run collect with the xref phase and analyze; outsider and unauthenticated visitor do nothing? | Keep roles unchanged. |
| Q3 | Add three stories to the outline's two: hubs and compile-time chains; boundary/hygiene findings with namespace scope; the describe catalog? | Keep 2 + add 3: five stories. |
| Q4 | Keep the outline's ten candidate criteria as AC1–AC10, with AC1/AC3 using generated dep-free proxy fixtures for the Phoenix/umbrella projects? | Keep 10 with fixture clarification. |
| Q5 | Keep the outline out-of-scope list and add that non-Elixir extractors and their cross-reference phases are not built? | Keep and add non-Elixir extractors. |
| G1 | Corrections to the Gate 1 product summary? | None — proceed. |
| E1 | Where do cross-references come from on a target that does not depend on Gamio: the compiler tracer, `debug_info` chunks, or `mix xref`? | A — compiler tracer phase: the extractor loads its own tracer and runs the public `--tracer` compile inside the target, recording all seven kinds with file/line; the phase message says the project was recompiled. |
| E2 | How does the xref phase sit in `collect --phases`? | A — default phases include xref; `--phases xref` implies source facts (recorded to support the requested phases); xref compiles before beam. |
| E3 | What format and default do the allowed edges of `boundaries.cross_app` have? | A — `--params` JSON object field `allowed` shaped `{"from_group": ["to_group", ...]}`, default `{}`; edges into external groups are allowed by default; every other unlisted edge is a finding. |
| E4 | Which edge kinds do analyses use by default? | A — every declared edge kind, with optional explicit `edge_kinds` to restrict; `coupling.compile_time_chains` defaults to kinds whose `compile_time` is true and intersects explicit lists with them. |
| E5 | Confirm the `analyze` command contract: JSON object `--params`, json-only `--format`, `{run_id, analysis, findings}`, seven finding fields, exact messages? | Confirm contract. |
| E6 | Confirm the DSM and centrality APIs: string vertices and `{from, to}` edges, deterministic results, doctests? | Confirm both APIs. |
| G2 | Corrections to the Gate 2 engineering design summary? | None — write both docs. |
| R1 | Plan audit of 2026-12-22: what changes? | Approved by the owner: Elixir 1.18 minimum; paths relative to the extractor's working directory; `alias` is not a compile-time kind; compile-time chains follow Mix's compile-connected rule; cycles order members inside the group and list `break_edges`; evidence capped at 20 with `evidence_total`; `analyze` applies the limit and reports `total`/`truncated`; complexity hotspots skip complexity 1; unknown-parameter messages name the valid parameters; `gamio help` lists `analyze`; five pull requests; Credo on every step. |

---

## 2. Design decisions

Plain language. Exact paths, signatures, columns and messages are in the
build doc.

### 2.1 Design considered

**Cross-reference source.** Option A: the extractor's new `xref` phase
registers a compiler tracer and runs the public `--tracer` form of the
target's compile from inside the target, so all seven reference kinds,
their compile-time flags and their file and line are observed as the
compiler sees them; the phase message reports the recompilation. Option B:
read `debug_info` from existing `.beam` chunks without recompiling, which
loses alias, import, require and macro edges after expansion and cannot
give their call-site lines. Option C: run `mix xref graph --label compile`
as an external program, which gives compile-time chains but no file and line
evidence for most kinds. Chosen: A, because requirement 004 needs every
kind with file and line, and `architecture.md` §5 rule 8 and decision D-14
allow the extractor's own recompiling phase as long as its phase record
says so.

**Default phases and xref support.** Option A: `collect` defaults to
source, beam, groups and xref; `--phases xref` requests xref and the
extractor also records source and groups facts with the existing
"recorded to support the requested phases" message; xref compiles before
beam so beam reads the fresh artifacts. Option B: default includes xref,
but an xref-only subset is rejected and beam stays before xref. Chosen: A,
because `--phases xref` alone must still produce a storeable run with units
and edges, and a fresh project gains beam facts from the same compile.

**Analysis input boundary.** Option A: the store gains one read-only
callback returning a run snapshot (languages, units, symbols, edges, edge
kinds, groups and group edges) and the command passes that snapshot to each
pure analysis. Option B: analyses receive the store context and run their
own queries. Chosen: A, because `architecture.md` §4 and §5 rule 2 keep
analyses free of database and file access; the port states the exact data
each analysis needs and tests run over hand-built snapshots.

**DSM and centrality shape.** Option A: both take a list of vertex names
and a list of `{from, to}` edges and return plain maps, with all input
normalised and sorted inside so the result does not depend on input order.
Option B: take an adjacency map of lists. Chosen: A, because edge pairs
match the stored facts' shape directly, the caller does not choose a
traversal order, and the doctests read as graph examples.

**Allowed layering settings.** Option A: `--params` carries an `allowed`
object mapping each source group to allowed target groups, default empty;
edges into external groups are always allowed and every other unlisted
group edge is a finding. Option B: a project-root configuration file. Chosen:
A, because Gamio reads no project configuration (`architecture.md` §2 and
§5 rule 8), parameters are explicit per call, and absent settings still
produce a meaningful check of undeclared cross-application edges.

**Default edge kinds for analyses.** Option A: graph analyses read every
edge kind the run declares, with an optional `edge_kinds` parameter to
restrict them; compile-time chains also reads every included kind, but
only the included kinds whose declared `compile_time` is true start a
recompile chain (revised 2026-12-22, R1: Mix's compile-connected rule).
Option B:
hard-code a call-like subset per analysis. Chosen: A, because
`architecture.md` §5 rule 15 makes kinds data, and an explicit filter keeps
the choice visible in the call and in `describe`.

### 2.2 What changes

- **Data:** No facts-schema version and no store-schema change. The existing
  `edge_kind`, `edge` and `unresolved` facts-file records and the existing
  `edge_kinds`, `edges` and `unresolved` tables start carrying data: the
  Elixir extractor's xref phase declares the seven edge kinds
  (`remote_call`, `import`, `alias`, `require`, `struct`, `macro`,
  `behaviour`) with compile-time flags and meanings (`remote_call` and
  `alias` are not compile-time: an alias alone creates no dependency),
  writes edges between recorded units with file and line relative to the
  extractor's working directory, and records an unresolved reference
  when a referenced project module has no recorded unit. Edges keep the
  facts-file natural key, so repeated references with the same kind,
  endpoints, symbol and file collapse to the smallest line, and all lists stay
  sorted for determinism. Analyses read a run snapshot: languages, units,
  symbols, edges, edge kinds, groups and group edges.
- **Behavior and rules:** The extractor's xref phase runs in the target
  through the public compiler tracer and reports recompilation in its phase
  message; `collect` gains xref in its default phases, accepts it in
  `--phases`, and implies source and groups facts when xref is requested
  without them. Pure `Gamio.DSM` orders a dependency graph and returns its
  cyclic groups, and pure `Gamio.Centrality` computes degree centrality;
  both live under `lib/gamio/domain/`. The analysis catalog under
  `lib/gamio/analysis/` holds the nine analyses implementing
  `Gamio.Analysis`, a shared finding builder and shared parameter validator;
  each analysis is a pure function over the run snapshot and returns
  findings with the seven required fields in a deterministic order; each
  finding keeps at most 20 evidence entries and reports
  `metrics["evidence_total"]`. `analyze`, not the analysis, applies the
  `limit` parameter and reports `total` and `truncated`. Cycle findings
  order members inside the group (in-group out-degree minus in-degree,
  smallest first, then name) and list `break_edges`, the in-group edges
  from an earlier to a later module. Compile-time chains follow Mix's
  compile-connected rule: A recompiles when X changes if A has a
  compile-time reference to a module that reaches X through any
  references. Complexity hotspots skip functions of complexity 1. Every
  analysis accepts an optional namespace `scope`, matched on dot boundaries
  so `Foo` includes `Foo.Bar` and excludes `Food`; graph analyses accept an
  optional `edge_kinds` list; `boundaries.cross_app` accepts `allowed` and
  `boundaries.namespace_leaks` accepts `internal_segment` (default
  `Internal`). An unknown parameter is refused with a message that names
  the valid parameters. `Gamio.Ports.FactStore` gains a run-snapshot read callback
  implemented by the SQLite reader over a read-only connection; the store
  file is never written.
- **Screens and routes:** `collect` gains `xref` among the valid `--phases`
  values (default `source,beam,groups,xref`) and keeps its existing output
  shape with the xref phase record visible. A new `analyze` command takes
  one positional analysis id and options `--params` (JSON object, default
  `{}`), `--format` (`json` only in this feature, default `json`), `--run`
  and `--db`, and answers `{"ok": true, "data": {"run_id": ...,
  "analysis": ..., "findings": [...], "total": ..., "truncated": ...}}`.
  JSON is the only output of `analyze` in this feature. `gamio help`
  (feature 003) gains the `analyze` entry, and its `collect` entry shows
  the new `phases` default. Success states are an empty
  finding list when nothing matched and the deterministic finding list when
  something did. Error states: unknown option, wrong argument count,
  malformed or non-object `--params`, non-json `--format`, unknown
  analysis id, analysis not supporting the run's languages, invalid
  parameter value, unknown parameter, unknown edge kind, unknown allowed
  group, unknown or missing run, missing or unreadable store — each one
  `ok: false` with one plain message naming the offending input and
  writing nothing. `describe` keeps its shape and now fills its `analyses`
  list with the nine entries (id, question, parameters, languages) for an
  elixir run, filtered by the run's languages.
- **Access:** Unchanged. The owner and the ordinary member may run
  `collect` and `analyze`; an outsider and an unauthenticated visitor get
  nothing because there are no accounts and no network access. `analyze`
  opens the store read-only and writes no file. `collect` remains the only
  writer; its xref phase compiles the target with the public tracer, the
  same trust as building the project yourself, may write `_build`, and
  reports the recompilation in its phase message. No analysis reads a file
  or runs a program.
- **Background work:** None. Each command is one synchronous call; no
  process, timer, schedule or retry is added. Re-running `collect` stores a
  new run, as before.
- **Configuration:** None. No environment variable and no project
  configuration file is read. Per-call options and `--params` are the only
  knobs: collect phase default `source,beam,groups,xref`; analyze format
  default `json`; analysis limits default to 10 for ranked top lists and
  100 for listing analyses (maximum 1000 for every limit); cross-app
  `allowed` default `{}` with external targets always allowed; namespace
  `internal_segment` default `Internal`; compile-time chains read every
  declared kind and start chains only at compile-time kinds; evidence per
  finding is capped at 20. Missing settings fall back to
  these defaults and never break a run.

### 2.3 External dependencies

- **The target's Mix compiler (through the built-in Elixir extractor).**
  The xref phase relies on the public compiler tracer option of the
  target's own Mix compile inside the extractor process: the extractor
  provides a tracer module, asks Mix to recompile the target with the
  tracer added, and receives compiler trace events for the seven reference
  kinds. If the compile reports an error or raises, the extractor records
  the xref phase as `failed` with the reason and still writes the facts
  file; `collect` then rejects the run and stores nothing, showing that
  message. The target must have its own `mix` and toolchain, as feature 002
  already requires; when the tracer produces no events for a reference
  kind, that kind simply has no edges. The owning module is
  `FactsExtractor.Xref` and its tracer under `priv/extractors/elixir/`; no
  core module runs the target's compiler.
- **SQLite through the existing store adapter.** Relied on only for
  read-only `SELECT` queries over the existing fact tables in the new
  snapshot callback; any open or query error returns the existing plain
  store message, and the connection is closed on every path. The owning
  module is `Gamio.Store.SQLite.Reader` behind `Gamio.Ports.FactStore`.
- **No network, no git and no new external program.** `analyze` runs no
  subprocess and reads no environment variable; no new dependency is
  added.

### 2.4 Assumptions and risks

- Feature 002 and feature 003 are finished (`Status: done`) and the tree is
  clean before this build starts; the build doc makes that a precondition
  rather than planning against moving code.
- The compiler tracer events and their metadata on Elixir 1.18 through
  1.20 expose the event names and line information the build doc names for
  the seven kinds. The xref test compiles a fixture exercising all seven
  and fails at the step that adds the tracer if any event differs; the
  builder stops and reports the observed event instead of guessing a
  replacement.
- Running the compile task in an umbrella project from the extractor's
  already-loaded Mix project compiles its child apps and delivers their
  tracer events; the generated umbrella test is the proof, and a divergence
  stops the build.
- Recompiling the target with `--tracer` writes only `_build` artifacts
  that the fixture's `.gitignore` already ignores; tracked `mix.exs`,
  sources and `mix.lock` stay unchanged and the existing unchanged-target
  test still proves it.
- Compiling the updated umbrella fixture where one app calls a module in
  the sibling app emits a compiler warning about an undefined sibling
  module but exits 0; the fixture's compile helper accepts exit 0, and the
  golden test proves the resulting two remote-call edges.
- The existing 002 and 003 goldens and tests that assume three default
  phases or an empty analysis catalog will fail until their updates in this
  build; the build doc lists the exact updates so no assertion is weakened.
- Result column order and null ordering in SQLite snapshot queries are
  stable through `ORDER BY` clauses in the reader; the reader test pins the
  decoded order and shape.

---

## 3. How we verify

Every criterion is proven by a test or the suite; the project has a runner
and every result is observable by command, so there are no human rows.

| AC | What proves it | Kind |
| --- | --- | --- |
| AC1 | `Gamio.Commands.AnalyzeTest` "collect then analyze coupling.cycles succeeds on a generated app and an umbrella without Gamio" | test |
| AC2 | `Gamio.Analysis.CouplingCyclesTest` "lists each cyclic group with members, suggested layering, break edges and edge evidence" and `Gamio.Commands.AnalyzeTest` "coupling.cycles returns cycle findings with evidence on the exploration store" | test |
| AC3 | `Gamio.Commands.AnalyzeTest` "umbrella fixture coupling.cycles matches the golden file" comparing decoded output with `test/golden/analyze_coupling_cycles.json` | test |
| AC4 | `Gamio.Commands.AnalyzeTest` "an unknown analysis id names the id and the valid analyses" | test |
| AC5 | `Gamio.Analysis.CatalogTest` "each analysis returns findings with the seven required fields on the sample", `Gamio.Analysis.FindingTest` evidence sorting and cap tests, and `Gamio.Commands.AnalyzeTest` "the limit parameter caps findings and reports total and truncated" | test |
| AC6 | `Gamio.Analysis.CatalogTest` "each analysis returns identical findings when run twice on the sample" and the ordering assertions in each analysis test | test |
| AC7 | `Gamio.Analysis.ParamsTest` "in_scope?/2 matches a namespace and its dotted children only" and the scope tests in each analysis test | test |
| AC8 | `Gamio.DSMTest` and `Gamio.CentralityTest` (each calling `doctest` on its module plus determinism tests) | test |
| AC9 | `Gamio.Commands.DescribeTest` "plain describe lists every table, the run's edge kinds and the analysis catalog", its topic test, the golden `test/golden/describe.json`, `Gamio.Analysis.CatalogTest` list tests, and the help golden `test/golden/help.json` with the `analyze` entry | test |
| AC10 | `Gamio.Commands.AnalyzeTest` "a language-specific analysis fails on a run of another language naming its languages" | test |

---

## 4. Deviations

Filled by the builder.

| # | Build step | Plan said | Built instead |
| --- | --- | --- | --- |
| D1 | 11 | The scope test expects exactly one finding for scope `Shop.Accounts` in `hygiene.undocumented_public` | Two findings (`[_first, _second]`): both `Shop.Accounts.create_user/1` and `Shop.Accounts.validate/1` are public in that unit and lack documentation or a spec, as the step's first test and Do.4 already require |
| D2 | 15 | Add an `"analyze"` dispatch clause to `lib/gamio/api.ex` like the existing `"describe"` clause, placed before it | Registered `Analyze` in the existing `@commands` map and alias list that `Gamio.API` dispatches through; there is no per-command `"describe"` clause in the code as built by feature 003 |
| D3 | 15 | The two collect-based analyze tests create the root with `Sandbox.tmp_dir/0` and then call `ElixirProject.track/1` | Those two tests create the root with `Sandbox.git_repo/0` (a git repository) before `track/1`; the other tests keep `Sandbox.tmp_dir/0` |
| D4 | 15 | The unknown-option assertion expects `Unknown option --bogus for command "analyze".` | The assertion expects the existing `Gamio.Commands.Options` message with its valid-options suffix: `Unknown option --bogus for command "analyze". Valid options: db, format, params, run.` |

---

## 5. Drifts

Filled by the builder.

```
D1
  Cause: infeasible
  Evidence: test/gamio/analysis/hygiene_undocumented_public_test.exs, the scope test failed with two
    findings for scope Shop.Accounts (create_user/1 and validate/1) where the planned assertion
    matched one; the same step's first test expects both findings unscoped, and Do.4 keeps symbols
    whose documented is false or specced is false in the scoped unit
  Why the plan missed it: the planned count assumed one undocumented public symbol in Shop.Accounts,
    but the sample (Step 7) carries two, one missing both documentation and spec and one missing
    only the spec
  Fix applied: the smallest change that makes the step pass — the scoped assertion now matches the
    two findings the spec requires; no production code was changed for this deviation
  Follow-up: none
```

```
D2
  Cause: stale-context
  Evidence: lib/gamio/api.ex dispatches through the @commands map (command_module/1); there is no
    "describe" clause to copy or precede (feature 003 recorded the same drift as its D1)
  Why the plan missed it: the build doc describes a per-command dispatch shape that feature 003
    replaced with map dispatch before this build started
  Fix applied: added Analyze to the alias list and entered "analyze" in @commands beside the other
    commands; the visible contract (Gamio.API.run/3 and the CLI) is exactly as planned
  Follow-up: none
```

```
D3
  Cause: infeasible
  Evidence: test/support/elixir_project.ex track/1 runs git add and a commit in the root; with
    Sandbox.tmp_dir/0 the collect-then-analyze and umbrella-golden tests failed with a MatchError
    on {"", 128} (not a git repository) before any analyze assertion ran
  Why the plan missed it: the planned tests assumed track/1 works in any temporary directory, but
    it stages and commits, so it needs the git repository Sandbox.git_repo/0 creates (as the
    collect tests' generated/2 helper does)
  Fix applied: the two tests that call track/1 now start from Sandbox.git_repo/0; assertions are
    otherwise exactly as planned
  Follow-up: none
```

```
D4
  Cause: convention-conflict
  Evidence: lib/gamio/commands/options.ex builds the message as
    "Unknown option --NAME for command \"CMD\". Valid options: ...." and every other command test
    asserts that suffix; section 2.6 of the build doc also lists the Options unknown-option message
    as reused unchanged
  Why the plan missed it: the planned assertion quoted the message without its valid-options suffix
  Fix applied: the expected message in the analyze test now carries the suffix
    "Valid options: db, format, params, run."; the command code is unchanged
  Follow-up: none
```
