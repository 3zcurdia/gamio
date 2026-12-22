# Feature documents

Every feature of Gamio has two documents with the same number and name: a
**product doc** in this directory and a **build doc** in `../builds/`. An agent
reads `../architecture.md` first, then the document of the feature it is
planning or building.

- `features/NNN-name.md` — the product doc, written for people: what, for
  whom, why this design, and how we will know it works.
- `builds/NNN-name.md` — the build doc, written for the executor: numbered
  steps, each ending in a validation, so `implement-feature` can execute it
  without making a design decision.

Outlines have no build doc yet; `plan-feature` writes it.

## Lifecycle

A feature moves through five states, recorded on the product doc's `Status:`
line (the build doc carries no status):

| State | Meaning | Who moves it there |
| --- | --- | --- |
| `outline` | An early version that records only what the product interview proved: intent, roles, stories, candidate acceptance criteria, open questions. No design, no build doc. | `init-context`, when it drafts the outline |
| `draft` | A full plan: the product doc and its build doc are written. An outline is expanded in place, keeping its number and file name. | `plan-feature` |
| `approved` | The user has reviewed the draft and accepts it as written. | The user (running `/implement-feature` implies approval) |
| `building` | `implement-feature` is executing the build doc step by step. | `implement-feature` |
| `done` | Every build-doc validation passed and the product doc's deviations and drifts sections are filled in. | `implement-feature` |

A builder never sets `Status: done` with an unfilled deviations or drifts
section, and never pre-fills those sections before building.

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
that point. Feature 000 was built under the old single-doc format and was
migrated to the product-doc/build-doc split on 2026-12-10 to match the
current templates.

| Product doc | Build doc | Title | Status | Intent |
| --- | --- | --- | --- | --- |
| `000-project-setup.md` | `../builds/000-project-setup.md` | 000 — Project setup | done | The scaffold: every dependency the roadmap needs, tooling, CI, the `gamio` escript and the output contract. Its envelope and error codes were removed by decisions D-8 and D-9. |
| `001-facts-store-and-runs.md` | `../builds/001-facts-store-and-runs.md` | 001 — Facts store and runs | done | The facts file reader, a language-neutral SQLite store where each collection is a new run, the escript's SQLite loader, and the `ingest`, `collect` (extractor discovery) and `runs` commands. |
| `002-source-beam-and-app-collectors.md` | `../builds/002-source-beam-and-app-collectors.md` | 002 — Source, BEAM and app collectors | draft | The built-in Elixir extractor: run inside the target with `mix run --no-start`, it writes modules, functions, complexity, behaviours, structs, OTP apps and app edges to a facts file. |
| `003-read-only-exploration-commands.md` | `../builds/003-read-only-exploration-commands.md` | 003 — Read-only exploration commands | draft | `describe`, `query` (parameterized, SELECT only), `find`, `module` and `graph`. |
| `004-cross-references-and-coupling-analyses.md` | `../builds/004-cross-references-and-coupling-analyses.md` | 004 — Cross-references and coupling analyses | draft | Tracer cross-references, pure DSM and centrality, and the analysis catalog with `analyze` for the nine analyses that need no imported data. |
| `005-importers-report-and-diff.md` | `../builds/005-importers-report-and-diff.md` | 005 — Importers, report and diff | draft | Import coverage, Credo and Ecto facts; the two analyses that need them; `report` (Markdown and Mermaid) and `diff`; the dogfooding checks for AC-5 and AC-6. |
| `006-git-history.md` | `../builds/006-git-history.md` | 006 — Git history | draft | Collect git history into a run and offer the five history analyses: churn hotspots, bus factor, bug clusters, momentum, firefighting. |

The drafts 002–006 were planned between 2026-12-17 and 2026-12-22 and
audited on 2026-12-22. The audit fixed their blockers and applied
decisions D-15 (Elixir 1.18 minimum) and D-16 (agent-first output: JSON by
default, `gamio help`, bounded lists, UTF-8 normalisation, whole error
messages). Each build doc now lists its pull requests in §2.5 and runs
`mix credo --strict` in every step.

## Build order

The features build in numeric order; each one relies on the ones before it.
Features 000 to 004 complete the flow v0.1 must get right: `gamio collect`,
then `gamio analyze coupling.cycles --format json`, on a fresh Phoenix app
or an umbrella project that does not depend on Gamio (decision D-12).

The acceptance criteria for v0.1 are the criteria inside each product doc.
The labels AC-1 to AC-6 (AC-7 retired by decision D-2) and the `F-…`/`K-…`
IDs come from `AUDIT.md`, which seeded these documents and is no longer in
the repository (decision D-11). They are historical labels: every document
states the requirement itself, and a plan that needs more of the audit
restates it instead of citing it.

The outlines were refreshed on 2026-12-10 for decisions D-8 to D-14: no error
codes or envelope (failures are message strings in the `ok`/`error` map);
Gamio is the standalone `gamio` escript and the analysed project never
depends on it; facts enter the store only through a facts file written by a
language extractor (`../facts-format.md`), with Elixir built in and other
languages open as external extractors.
