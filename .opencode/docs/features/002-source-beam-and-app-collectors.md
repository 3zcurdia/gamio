# Feature: 002 — Source, BEAM and app collectors

<!--
File name: .opencode/docs/features/002-source-beam-and-app-collectors.md (NNN allocated by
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
A store is useful only once it holds facts about the target project, and the
tool that came before could gather them only by becoming a dependency of the
project it analysed (`AUDIT.md` findings F-401 and F-406). This feature
builds the first language extractor, for Elixir (decision D-14). It runs
inside a project that does not depend on Gamio, with `mix run --no-start`,
and writes a facts file (`../facts-format.md`) that feature 001 ingests. Its
phases read source files for modules, functions and macros with their size,
cyclomatic complexity and documentation; compiled `.beam` files for
behaviours, exports and structs; and the Mix configuration for OTP
applications and the edges between them. It never starts the target's
applications.

## Roles touched
- Owner (the developer or architect) — may run `collect` on an Elixir project
  and read the result of each phase.
- Ordinary member (the AI coding agent) — the same, on the owner's behalf.
- Outsider — nothing: there are no accounts and no network access.
- Unauthenticated visitor — nothing: Gamio is a local command.

## Candidate user stories
- As an agent, I want to collect an Elixir project's facts without adding
  Gamio to that project's dependencies, so that I can audit projects I must
  not modify.
- As an agent, I want each function recorded with its size and cyclomatic
  complexity, so that I can find the code that is hardest to change.
- As an agent, I want references that cannot be resolved to be listed rather
  than dropped, so that I know when the facts are incomplete.
- As an architect, I want the applications of an umbrella project and the
  dependencies between them recorded, so that I can see the project's
  boundaries.

## Candidate acceptance criteria
1. Given a fresh Phoenix app and an umbrella project, neither with Gamio in
   its `mix.exs`, when `gamio collect --root DIR` runs, then the `source`,
   `beam` and `groups` phases report `ok` and the number of units and
   symbols they recorded (part of AC-1).
2. Given a module with public and private functions, when the source phase
   runs, then each function is written as a `symbol` record with its unit,
   name, arity, kind, first and last line, lines of code, cyclomatic
   complexity, and whether it has documentation and a spec.
3. Given a compiled project, when the BEAM phase runs, then each module's
   behaviours, exported functions and whether it defines a struct are
   written to its `unit` record (`attributes`), read from `.beam` files
   without loading the module's code.
4. Given an umbrella project, when the groups phase runs, then every child
   application is a `group` record and every edge between two applications
   is a `group_edge` record.
5. Given a name that one phase cannot match to a recorded module, when the
   extractor finishes, then the name is an `unresolved` record with its phase
   and the reason, and the run's result says how many references are
   unresolved.
6. Given the same repository state extracted twice with the same options,
   then the two facts files are identical apart from `header.created_at`, and
   they match the fixture's golden facts file after decoding.
7. Given a project that has not been compiled, when the BEAM phase runs, then
   its `phase` record says compiled files are missing and the source phase
   still records what it can.
8. Given a target on Elixir 1.17 and a target on the newest release, when the
   extractor runs, then it works on both and uses no dependency the target
   does not already have.
9. Given any run of the extractor, then the target's `mix.exs`, source files
   and `mix.lock` are unchanged afterwards.

## Out of scope
- Cross-references between modules: the tracer phase is feature 004.
- Coverage, Credo issues and Ecto associations (feature 005).
- Git history, which the core collects itself (feature 006).
- Starting the target's applications.
- Using Credo to compute complexity: `AUDIT.md` finding F-401 rejects that
  approach; the extractor computes cyclomatic complexity itself.
- Extractors for other languages (decision D-13).

## Depends on
- `001-facts-store-and-runs.md`: the facts reader, `ingest`, the store, and
  `collect`'s language detection and extractor runner.
- `../facts-format.md`: the records this extractor writes (sections 2 and 5).
- Decisions D-8, D-9 and D-14 in `../architecture.md`.

## Notes for the planner
- Two halves: `lib/gamio/extract/elixir.ex` in Gamio writes the embedded
  sources (`priv/extractors/elixir/*`, embedded with `@external_resource` at
  compile time) to a temporary directory and runs
  `mix run --no-start <entry script> --out <file>` with `cd: root`; the
  sources in `priv/extractors/elixir/` run inside the target and write the
  facts file.
- Inside the target the extractor uses public Mix APIs only:
  `Mix.Project.config()[:elixirc_paths]` for source paths,
  `Mix.Project.apps_paths/0` and `Mix.Project.in_project/4` for umbrella
  children, `Mix.Project.build_path/0` for `ebin` directories. Private
  `Mix.Dep` functions are forbidden (design rule 8).
- The BEAM phase takes the source file of each module from its
  `compile_info` chunk, and docs and specs from `Code.fetch_docs/1` and
  `Code.Typespec.fetch_specs/1`, which accept a `.beam` path and load no
  code.
- Parse source with `Code.string_to_quoted/2` and the option
  `static_atoms_encoder: fn token, _meta -> {:ok, token} end`, which keeps
  every identifier as a string (verified on Elixir 1.17.3 and 1.20.3). Atoms
  that `:beam_lib` returns become strings before they are written.
- The extractor carries its own small JSON encoder: the target may not have
  Jason, and Elixir's `JSON` module starts at 1.18.
- `mix run` evaluates the target's `config/runtime.exs`. The plan checks what
  happens when it needs environment variables the agent does not have.
- Add `priv/extractors/**/*.{ex,exs}` to `.formatter.exs` inputs, and decide
  whether Credo checks those files.
- Fixture projects go under `test/fixtures/` and are generated by every test
  run (`AUDIT.md` finding F-603). AC-1 names a fresh Phoenix app, which needs
  `mix phx.new` and network access; the planner decides how CI proves it.
- Open question: which fixtures stand for "a fresh Phoenix app" and "an
  umbrella project".
- Open question: which feature delivers the `include_deps` parameter of
  `collect` (`AUDIT.md` idea K-10).
