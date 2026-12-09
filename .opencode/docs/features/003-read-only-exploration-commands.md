# Feature: 003 — Read-only exploration commands

<!--
File name: .opencode/docs/features/003-read-only-exploration-commands.md (NNN allocated by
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
Collected facts are useful only if an agent can ask its own questions of them,
and the tool that came before offered one query interface: a compile-time
macro language that built SQL by pasting text together (`AUDIT.md` findings
F-301 and F-303). This feature adds the commands an agent uses to explore a
run without writing anything: `describe` (the schema, the meaning of each
column, the edge kinds and the analysis catalog), `query` (SQL with
parameters, reading only), `find` (a structured query with no SQL), `module`
(everything known about one module) and `graph` (part of the dependency graph
as data).

## Roles touched
- Owner (the developer or architect) — may run all five commands and read
  their answers.
- Ordinary member (the AI coding agent) — the same. These commands are the
  agent's main way of exploring a project.
- Outsider — nothing: there are no accounts and no network access.
- Unauthenticated visitor — nothing: Gamio is a local command.

## Candidate user stories
- As an agent, I want to ask for the schema, the edge kinds and the list of
  analyses, so that I can form a correct question without reading Gamio's
  source.
- As an agent, I want to run my own read-only SQL with parameters, so that I
  can answer questions the built-in analyses do not cover.
- As an agent, I want everything known about one module in a single answer, so
  that I can assess it without joining several queries.
- As an agent, I want a dependency graph extracted as data, so that I can
  reason over it or pass it on as a diagram.

## Candidate acceptance criteria
1. Given a store, when `gamio query "DELETE FROM modules"` runs, then the
   answer is the error `SQL_NOT_READ_ONLY` and the store is unchanged (AC-3
   of `AUDIT.md` section 6.6).
2. Given a store, when `gamio query "select ? as x" --params '["a'\''b"]'`
   runs, then the answer contains `a'b` (AC-3 of `AUDIT.md` section 6.6).
3. Given a store, when `gamio describe` runs, then the answer lists every
   table with its columns (type, unit, meaning, and whether the value can be
   null), every edge kind, and every available analysis with an example
   question.
4. Given a query with more results than the limit, when it runs, then the
   envelope's `page` says that the result is truncated, gives the total
   number of results and a cursor for the next page.
5. Given a module name that the run does not hold, when `gamio module` runs,
   then the answer is the error `UNKNOWN_MODULE`.
6. Given a module that the run holds, when `gamio module` runs, then one
   answer holds its metrics, its functions, the edges in and out, its issues
   and its coverage.
7. Given a scope, when `gamio graph` runs, then the answer holds nodes and
   edges and, when asked for, the same graph as Mermaid text.
8. Given any of these five commands, when it answers, then the output matches
   its published shape (AC-4 of `AUDIT.md` section 6.6).
9. Given any of these five commands, when it runs, then nothing in the store
   changes.

## Out of scope
- The analyses run by `analyze` (features 004, 005 and 006). `describe` lists
  them but does not run them.
- Any write to the store.
- A query macro language like the old CQL.
- HTML, PNG or SVG output, and the Graphviz program.

## Depends on
- `001-facts-store-and-runs.md`: the store, opened read-only for these
  commands, and the choice of the run to read.
- `002-source-beam-and-app-collectors.md`: the tables and columns that
  `describe` reports.
- `000-project-setup.md` section 2.4: the envelope's `page` field and the
  error codes `SQL_NOT_READ_ONLY`, `SQL_ERROR`, `UNKNOWN_MODULE` and
  `INVALID_PARAMS`.

## Notes for the planner
- `AUDIT.md` section 6.3 gives the parameters of each command. Findings
  F-301 to F-304 and F-501 to F-504 state the rules: values travel as
  statement parameters and never as pasted text; the store is opened with
  `mode=ro` or `PRAGMA query_only`; only `SELECT` and `WITH` statements are
  accepted; graphs are returned as data.
- Decision D-6 in `architecture.md` section 1 places `describe` in this
  feature. Its analysis catalog can list only what exists when the feature is
  built; feature 004 adds the analyses.
- Open question: how the statement check tells a reading statement from a
  writing one when the text starts with a comment or holds more than one
  statement.
- Open question: which run a command reads when the caller does not name
  one. The newest run is the natural default.
- Open question: the default and the maximum of `limit`.
- Open question: whether `graph` returns Mermaid text itself or leaves that
  to the Mermaid renderer that feature 005 creates.
