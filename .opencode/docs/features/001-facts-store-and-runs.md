# Feature: 001 — Facts store and runs

<!--
File name: .opencode/docs/features/001-facts-store-and-runs.md (NNN allocated by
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
Agents need the facts they collect to stay trustworthy over time, and the tool
that came before destroyed them on every new collection (`AUDIT.md` finding
F-201). This feature gives Gamio a SQLite store with a versioned schema in
which every collection is a new run that never changes an earlier one, and it
delivers the two commands that create and list runs: `collect` and `runs`.
Features 002 to 006 add collectors and analyses that write into and read from
this store.

## Roles touched
- Owner (the developer or architect) — may run `collect`, the only command
  that writes, and `runs`.
- Ordinary member (the AI coding agent) — the same, on the owner's behalf. The
  maintainer confirmed on 2026-12-09 that the agent may run `collect`.
- Outsider — nothing: there are no accounts and no network access.
- Unauthenticated visitor — nothing: Gamio is a local command.

## Candidate user stories
- As an agent, I want each collection saved as a new snapshot that leaves
  earlier snapshots untouched, so that I can compare the project before and
  after a change.
- As an agent, I want `collect` to report the status of every collection
  phase, so that I can tell whether the facts are complete instead of
  assuming they are.
- As an agent, I want a list of past runs with the commit each was taken at,
  so that I can tell whether my facts are stale.
- As an agent, I want a clear error when there is no store or no run yet, so
  that I know to run `collect` first.

## Candidate acceptance criteria
1. Given a Mix project and no store, when `gamio collect` runs, then it exits
   with status 0 and its envelope reports a new run with an id, the time it
   was collected, the git SHA of the project and the status of each requested
   phase.
2. Given a store holding run 1, when `gamio collect` runs again, then the
   store holds run 2 and every answer for run 1 is unchanged (AC-2 of
   `AUDIT.md` section 6.6).
3. Given a store with runs, when `gamio runs` runs, then each run shows its
   id, when it was collected, its git SHA and whether it is stale against the
   project's current `HEAD`.
4. Given no store at the chosen path, when a command other than `collect`
   runs, then the answer is the error `DB_NOT_FOUND`.
5. Given a store with no run, when a command other than `collect` runs, then
   the answer is the error `NO_RUNS`.
6. Given a phase that fails, when `gamio collect` finishes, then that phase's
   status says it failed, its error is part of the result, and the exit
   status is not 0.
7. Given a directory that is not a Mix project, when `gamio collect` runs,
   then the answer is the error `TARGET_NOT_MIX_PROJECT`.
8. Given the same repository state collected twice with the same options,
   when the two runs are compared, then they hold identical facts.

## Out of scope
- The collectors. Source, BEAM and app collectors are feature 002;
  cross-references are feature 004; importers are feature 005; git history is
  feature 006.
- Every read command except `runs`. `describe`, `query`, `find`, `module` and
  `graph` are feature 003; `analyze` is feature 004.
- Changing, replacing or deleting an existing run, from any command.
- Running the target project's test suite.

## Depends on
- `000-project-setup.md` section 2.4: the error codes `DB_NOT_FOUND`,
  `NO_RUNS`, `RUN_STALE`, `PHASE_FAILED` and `TARGET_NOT_MIX_PROJECT`; the
  `Gamio.Envelope` and its `run` field; the `Gamio.API.run/3` dispatch; the
  `Gamio.Interface.CLI` entry point.
- `000-project-setup.md` section 2.11: the `exqlite` dependency.

## Notes for the planner
- Position in the release order: the first feature after the scaffold. It
  builds the store every later feature uses and the first two commands an
  agent can run.
- `AUDIT.md` section 6.2 defines the tables `meta`, `runs` and
  `phase_results`. Findings F-201 to F-204 state the rules this feature must
  satisfy: runs are append-only, each phase writes in one transaction, foreign
  keys are enforced, and every run records when and where it was taken.
- Open question: the default path of the facts database. `AUDIT.md` finding
  F-207 asks for an explicit `--db PATH` and shows the previous tool's
  default; Gamio's default name is not chosen. Once it is chosen, the path
  must also be added to `.gitignore`, so that Gamio can audit its own
  repository (feature 005).
- Open question: what `collect` does before feature 002 delivers the first
  collector, for example whether it creates an empty run or reports that no
  phase is available.
- Open question: how the `runs` command learns the project's current `HEAD`
  in order to mark a run stale. This needs git, and the choice should match
  the one feature 006 makes for reading history.
- Open question: which exit status a partly failed `collect` returns.
  `AUDIT.md` finding F-405 says the exit status reflects the worst phase.
- Open question: how commands register with `Gamio.API.run/3` (see section
  2.1 of `000-project-setup.md`).
