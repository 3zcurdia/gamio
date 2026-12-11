# Feature: 005 — Importers, report and diff

<!--
File name: .opencode/docs/features/005-importers-report-and-diff.md (NNN allocated by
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
Complexity is a risk only when the code is also poorly covered, and architects
need to read findings without writing a query. This feature adds the three
optional importers — coverage from exported cover data, Credo issues from the
JSON output of `mix credo`, and Ecto associations as their own edge kind — and
the two analyses that need them, `risk.untested_complexity` and
`data.ecto_graph`. It adds the `report` command, which composes analyses into
a Markdown document with Mermaid diagrams, and the `diff` command, which
compares two runs. It also makes Gamio audit its own repository, so that its
layering rules are enforced by the tool itself (AC-5 and AC-6).

## Roles touched
- Owner (the developer or architect) — may run `collect` with the import
  phases, and may run `report` and `diff`. The owner is the main reader of
  the report.
- Ordinary member (the AI coding agent) — the same, on the owner's behalf.
- Outsider — nothing: there are no accounts and no network access.
- Unauthenticated visitor — nothing: Gamio is a local command.

## Candidate user stories
- As an architect, I want a Markdown report with Mermaid diagrams and a
  comparison of two snapshots, so that I can read the findings and what
  changed without querying anything.
- As the Gamio maintainer, I want Gamio to audit its own codebase, so that its
  layering rules are enforced by the tool itself.

## Candidate acceptance criteria
1. Given exported coverage data, when the coverage phase runs, then covered
   and relevant lines are stored per function and per module.
2. Given no coverage data, when `collect` finishes, then coverage is stored
   as absent, the answer carries a warning message in a key this feature
   adds to the map (decision D-9), and no coverage of 100% is invented.
3. Given the JSON output of `mix credo --format json`, when the Credo phase
   runs, then each issue is stored with its check, severity, module, file,
   line and message.
4. Given a project with Ecto schemas, when the Ecto phase runs, then
   associations are stored as edges of their own kind, separate from
   cross-references between modules.
5. Given a run with coverage, when `risk.untested_complexity` runs, then it
   lists the functions that are both complex and poorly covered, most at risk
   first.
6. Given a run with Ecto associations, when `data.ecto_graph` runs, then it
   returns the association graph as data.
7. Given two runs, when `gamio diff` runs with one as `from` and the other as
   `to`, then the answer lists the modules added and removed, the cycles that
   appeared and disappeared, and the change in each metric.
8. Given a run and a profile (`overview`, `boundaries` or `risk`), when
   `gamio report` runs, then it produces a Markdown document with Mermaid
   diagrams that reads without color or images.
9. Given a run of Gamio's own repository, when Gamio checks itself, then the
   domain modules are shown to have no reference to `Mix`, `Exqlite` or
   `File`, and the same check runs in CI (AC-6 of `AUDIT.md` section 6.6).
10. Given the source tree, then `lib/gamio/domain/`, `lib/gamio/query/`,
    `lib/gamio/analysis/` and `lib/gamio/render/` contain no
    `Code.eval_string`, `System.cmd` or `Mix.Shell.cmd` call, enforced by a
    custom Credo check or by a test based on `mix xref` (AC-5 of `AUDIT.md`
    section 6.6).
11. Given any report, when it is produced, then no template is evaluated as
    code and no shell command runs.
12. Given a target project, when Gamio collects it, then Gamio never runs the
    target's test suite.

## Out of scope
- Running the target's test suite to obtain coverage.
- HTML and Livebook reports, treemaps, PNG and SVG images, and the Graphviz
  program.
- History in reports and in `diff`. Feature 006 decides whether a profile or
  a comparison includes history.

## Depends on
- `001-facts-store-and-runs.md`: runs and phase results.
- `002-source-beam-and-app-collectors.md`: the modules and functions that
  imported data is attached to.
- `004-cross-references-and-coupling-analyses.md`: the analysis catalog and
  the `analyze` command, which this feature extends with two analyses.
- `000-project-setup.md` section 2.11: Credo, which the AC-5 check builds on.

## Notes for the planner
- Phase P5 of `AUDIT.md` section 8 is this feature. Its exit checks are AC-5
  and AC-6, proved by running Gamio on itself.
- `AUDIT.md` findings that apply: F-205 (store covered and relevant lines,
  and never invent full coverage), F-206 (Ecto edges get their own kind),
  F-404 (import exported cover data instead of running tests) and F-302
  (reports are composed from data, never from evaluated templates). Section 7
  says to keep the through-association resolution when porting the Ecto
  collector, and to keep the list of questions from the old report
  definitions.
- The three importers are Elixir-specific, so they become phases of the
  Elixir extractor (decision D-14) that write `coverage` and `issue` records.
  Those record types are reserved in `../facts-format.md`; this feature
  defines them and bumps or extends the schema in the same change, checked
  against Go as the reference second language (design rule 15).
- Open question: the exact file formats the coverage importer reads, for
  example the cover data exported by `mix test --cover --export-coverage`,
  and whether LCOV files are read as well.
- Open question: the default path of Gamio's own facts database must be
  ignored by git before Gamio can audit itself (see feature 001).
- Open question: whether a custom Credo check or a test based on `mix xref`
  enforces AC-5. A `.credo.exs` file is created only if the custom check
  needs one.
- Open question: which analyses each of the three report profiles contains.
