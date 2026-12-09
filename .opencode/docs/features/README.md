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
| `000-project-setup.md` | 000 — Project setup | draft | The executable build spec for the scaffold: every dependency the roadmap needs, tooling, CI, the command-line entry and the output contract (JSON envelope and error codes). |
| `001-facts-store-and-runs.md` | 001 — Facts store and runs | outline | A SQLite store with a versioned schema where each collection is a new run that never overwrites an earlier one, plus the `collect` and `runs` commands. |
| `002-source-beam-and-app-collectors.md` | 002 — Source, BEAM and app collectors | outline | Collect modules, functions, complexity, behaviours, structs, OTP apps and app edges from source files and compiled BEAM files, without loading the target's code. |
| `003-read-only-exploration-commands.md` | 003 — Read-only exploration commands | outline | `describe`, `query` (parameterized, SELECT only), `find`, `module` and `graph`. |
| `004-cross-references-and-coupling-analyses.md` | 004 — Cross-references and coupling analyses | outline | Tracer cross-references, pure DSM and centrality, and the analysis catalog with `analyze` for the nine analyses that need no imported data. |
| `005-importers-report-and-diff.md` | 005 — Importers, report and diff | outline | Import coverage, Credo and Ecto facts; the two analyses that need them; `report` (Markdown and Mermaid) and `diff`; the dogfooding checks for AC-5 and AC-6. |
| `006-git-history.md` | 006 — Git history | outline | Collect git history into a run and offer the five history analyses: churn hotspots, bus factor, bug clusters, momentum, firefighting. |

## Build order

The features build in numeric order; each one relies on the ones before it.
Features 000 to 004 complete the flow v0.1 must get right: `gamio collect`,
then `gamio analyze coupling.cycles --format json`, on a fresh Phoenix app or
an umbrella project that does not depend on Gamio.

The acceptance criteria for v0.1 are AC-1 to AC-6 of `AUDIT.md` section 6.6,
retired AC-7 excepted (see decision D-2 in `../architecture.md`), plus the
criteria inside each feature document.
