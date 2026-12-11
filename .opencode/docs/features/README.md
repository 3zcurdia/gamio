# Feature documents

Every feature of Gamio has one document in this directory. An agent reads
`../architecture.md` first, then the document of the feature it is planning or
building.

## Lifecycle

A document moves through five states, recorded on its `Status:` line:

| State | Meaning | Who moves it there |
| --- | --- | --- |
| `outline` | An early version that records only what the product interview proved: intent, roles, stories, candidate acceptance criteria, open questions. No design. | `init-context`, when it drafts the outline |
| `draft` | A full plan with every section of `../feature-template.md` filled in. An outline is expanded in place, keeping its number and file name. | `plan-feature` |
| `approved` | The user has reviewed the draft and accepts it as written. | The user |
| `building` | `implement-feature` is executing the plan step by step. | `implement-feature` |
| `done` | Every verification box is ticked and the deviations and drifts sections are filled in. | `implement-feature` |

A builder never ticks a verification box while planning, and never sets
`Status: done` with an unticked box.

## Numbering rule

- `000` is always project setup and is never reused for anything else.
- `001` and up are allocated in order when a feature is drafted: by
  `init-context` for the outlines it writes, and by `plan-feature` for a
  request that has no outline yet (it takes the next unused number).
- A document is never deleted and never renumbered, even when the feature is
  cancelled.
- A document that replaces an older one leaves the older one in place with a
  line `Superseded by NNN-name.md` at its top.

## Contents

All documents were drafted on 2026-12-09. "Commit" is the repository HEAD when
the document was written; the documents themselves were not yet committed at
that point.

| File | Title | Status | Intent |
| --- | --- | --- | --- |
| `000-project-setup.md` | 000 — Project setup | done | The executable build spec for the scaffold: every dependency the roadmap needs, tooling, CI, the command-line entry (the `gamio` escript) and the output contract. Its envelope and error codes were removed by decisions D-8 and D-9. |
| `001-facts-store-and-runs.md` | 001 — Facts store and runs | outline | The facts file reader, a language-neutral SQLite store where each collection is a new run, the escript's SQLite loader, and the `ingest`, `collect` (extractor discovery) and `runs` commands. |
| `002-source-beam-and-app-collectors.md` | 002 — Source, BEAM and app collectors | outline | The built-in Elixir extractor: run inside the target with `mix run --no-start`, it writes modules, functions, complexity, behaviours, structs, OTP apps and app edges to a facts file. |
| `003-read-only-exploration-commands.md` | 003 — Read-only exploration commands | outline | `describe`, `query` (parameterized, SELECT only), `find`, `module` and `graph`. |
| `004-cross-references-and-coupling-analyses.md` | 004 — Cross-references and coupling analyses | outline | Tracer cross-references, pure DSM and centrality, and the analysis catalog with `analyze` for the nine analyses that need no imported data. |
| `005-importers-report-and-diff.md` | 005 — Importers, report and diff | outline | Import coverage, Credo and Ecto facts; the two analyses that need them; `report` (Markdown and Mermaid) and `diff`; the dogfooding checks for AC-5 and AC-6. |
| `006-git-history.md` | 006 — Git history | outline | Collect git history into a run and offer the five history analyses: churn hotspots, bus factor, bug clusters, momentum, firefighting. |

## Build order

The features build in numeric order; each one relies on the ones before it.
Features 000 to 004 complete the flow v0.1 must get right: `gamio collect`,
then `gamio analyze coupling.cycles --format json`, on a fresh Phoenix app
or an umbrella project that does not depend on Gamio (decision D-12).

The acceptance criteria for v0.1 are the criteria inside each feature
document. The labels AC-1 to AC-6 (AC-7 retired by decision D-2) and the
`F-…`/`K-…` IDs come from `AUDIT.md`, which seeded these documents and is no
longer in the repository (decision D-11). They are historical labels: every
document states the requirement itself, and a plan that needs more of the
audit restates it instead of citing it.

The outlines were refreshed on 2026-12-10 for decisions D-8 to D-14: no error
codes or envelope (failures are message strings in the `ok`/`error` map);
Gamio is the standalone `gamio` escript and the analysed project never
depends on it; facts enter the store only through a facts file written by a
language extractor (`../facts-format.md`), with Elixir built in and other
languages open as external extractors.
