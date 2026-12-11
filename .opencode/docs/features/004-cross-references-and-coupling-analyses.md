# Feature: 004 — Cross-references and coupling analyses

<!--
File name: .opencode/docs/features/004-cross-references-and-coupling-analyses.md (NNN allocated by
init-context when it drafted the feature).
Drafted by init-context from the product interview. Expanded in place by
plan-feature, which replaces every line below with the full feature-template
sections. This file is never renumbered and never deleted.
-->

**Status:** outline
**Drafted by:** init-context, 2026-12-09
**Architecture version:** commit 35e8aa5 of `.opencode/docs/architecture.md`

---

## Intent
Architecture erosion shows in what depends on what: cycles, overloaded hubs
and calls across boundaries. This feature records cross-references with their
kind, whether they bind at compile time, and the file and line of each. It
brings DSM triangularization and degree centrality into Gamio as pure
functions, and it introduces the analysis catalog and the `analyze` command
with the nine analyses that need only collected source, BEAM and
cross-reference facts. With this feature the flow that v0.1 must get right is
complete: `gamio collect`, then `gamio analyze coupling.cycles --format json`.

## Roles touched
- Owner (the developer or architect) — may run `collect` with the
  cross-reference phase, and `analyze`.
- Ordinary member (the AI coding agent) — the same, on the owner's behalf.
- Outsider — nothing: there are no accounts and no network access.
- Unauthenticated visitor — nothing: Gamio is a local command.

## Candidate user stories
- As an agent, I want to run a named analysis such as `coupling.cycles` and
  get findings with file and line evidence, so that I can open the source and
  check each one.
- As an architect, I want to know which modules form dependency cycles and
  which order would remove the cycles, so that I know where to start.

## Candidate acceptance criteria
1. Given a fresh Phoenix app and an umbrella project, neither with Gamio in
   its `mix.exs`, when `gamio collect` and then
   `gamio analyze coupling.cycles --format json` run, then both commands
   succeed (AC-1 of `AUDIT.md` section 6.6).
2. Given a run with modules that form a cycle, when `coupling.cycles` runs,
   then each cyclic group lists its members and a suggested layering, and its
   finding carries the file and line of the edges that close the cycle.
3. Given the fixture umbrella project, when `coupling.cycles` runs, then the
   output matches the golden file (the exit check of phase P3 in `AUDIT.md`
   section 8).
4. Given an analysis id that is not in the catalog, when `gamio analyze`
   runs, then the answer is `ok: false` with a message naming the unknown
   id.
5. Given any of the nine analyses, when it runs, then each finding has the
   fields `id`, `severity`, `title`, `subject`, `metrics`, `evidence` and
   `rationale` (`AUDIT.md` section 6.5).
6. Given a run, when each of `size.largest_modules`, `complexity.hotspots`,
   `coupling.hubs`, `coupling.cycles`, `coupling.compile_time_chains`,
   `boundaries.cross_app`, `boundaries.namespace_leaks`,
   `hygiene.undocumented_public` and `hygiene.dead_candidates` runs, then it
   returns its findings in an order that does not change between runs.
7. Given a namespace `Foo`, when an analysis scoped to it runs, then `Foo.Bar`
   is inside the scope and `Food` is not (`AUDIT.md` idea K-11).
8. Given the same graph, when DSM and centrality run on it twice, then they
   return the same result. Both are pure functions, and their examples run as
   doctests that act as golden cases.
9. Given this feature built, when `gamio describe` runs, then the catalog
   lists the nine analyses, the question each answers and its parameters.
10. Given an analysis whose `languages/0` does not include the run's
    language, when `gamio analyze` runs it, then the answer is `ok: false`
    with a message naming the languages it supports.

## Out of scope
- `risk.untested_complexity` and `data.ecto_graph`, which need imported data
  (feature 005).
- The five history analyses (feature 006).
- Treemaps, PNG and SVG images, the Graphviz program and HTML output.

## Depends on
- `001-facts-store-and-runs.md`: the store and the run.
- `002-source-beam-and-app-collectors.md`: the modules, functions and apps
  the analyses read.
- `003-read-only-exploration-commands.md`: the catalog section of `describe`,
  which this feature fills, and the conventions an `analyze` answer follows.
- Decisions D-8 and D-9 in `../architecture.md`: a failure is
  `{:error, message}` from `Gamio.API.run/3` and `{"ok": false, "error":
  message}` on stdout; success is `{"ok": true, "data": ...}`. There are no
  error codes and no envelope module: where this outline names a failure, the
  plan writes the exact message and its test.
- `Gamio.API.run/3` and the `gamio` escript.

## Notes for the planner
- `AUDIT.md` ideas K-02 (the kinds of cross-reference the compiler tracer
  reports), K-04 (DSM), K-05 (centrality), K-09 (curated investigations) and
  K-11 (namespace scoping). Section 7 maps the old code to
  `lib/gamio/collect/tracer.ex`, `lib/gamio/domain/dsm.ex` and
  `lib/gamio/domain/centrality.ex`. Finding F-403 asks for a table that is
  not named globally, so that two collections cannot collide.
- Phase P3 of `AUDIT.md` section 8 is this feature.
- Decision D-14 answers most of the next question: the Elixir extractor
  runs inside the target with `mix run --no-start`, so its `xref` phase can
  attach a tracer defined in its own sources with the public
  `Mix.Task.run("compile", ["--force", "--tracer", Tracer])`, as archeometer
  did, at the cost of a full recompilation that its `phase` record must
  report. The tracer writes `edge` records with file and line, and declares
  its `edge_kind` records with `compile_time` set. The plan still compares it with reading the `debug_info` chunk of
  `.beam` files (no recompilation, but macro, import, alias and require
  edges are gone after expansion) and with `mix xref graph --label compile`
  for compile-time chains.
- The analyses read only language-neutral tables and declare
  `languages/0` (architecture section 3, catalog table). DSM and centrality
  run over units and edges of any language.
- Original question, to resolve before designing: where cross-references come
  from when the target does not depend on Gamio. AC-1 requires
  `coupling.cycles` to work on a project without Gamio in its `mix.exs`,
  while `AUDIT.md` section 5 principle 7 and question Q-4 make the tracer an
  optional phase that attaches to the host project, and finding F-406
  prefers reading compiled artifacts over loading the target's code. The plan
  must choose the source used when the tracer is not attached, or define how
  the optional phase is started from outside the project, and it must keep
  AC-1 true. When the needed compiled data is missing, the phase status
  carries a message that says so (decision D-8).
- Open question: the format and the default of the allowed-edges settings
  that `boundaries.cross_app` compares against.
- Open question: which kinds of edge each analysis uses by default.
