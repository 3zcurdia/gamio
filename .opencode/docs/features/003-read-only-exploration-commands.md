# Feature: 003 — Read-only exploration commands

<!--
File name: .opencode/docs/features/003-read-only-exploration-commands.md (NNN allocated by
init-context when it drafted the feature).
Expanded in place by plan-feature from the init-context outline: the outline's
intent, roles, stories and candidate criteria became §1, corrected where the
interviews of 2026-12-21 corrected them. This file is never renumbered and
never deleted.
-->

**Status:** done
**Author:** plan agent, approved by Luis Ezcurdia
**Date:** 2026-12-21 (revised 2026-12-22 after the plan audit)
**Architecture version:** commit 07b46ad of `.opencode/docs/architecture.md`
**Build doc:** `.opencode/docs/builds/003-read-only-exploration-commands.md`

---

## 1. Product requirements

### 1.1 Problem

Collected facts are useful only if an agent can ask its own questions of them,
and the tool that came before offered one query interface: a compile-time
macro language that built SQL by pasting text together (`AUDIT.md` findings
F-301 and F-303). This feature adds the commands an agent uses to explore a
run without writing anything: `describe` (the schema, the meaning of each
column, the edge kinds and the analysis catalog), `query` (SQL with
parameters, reading only), `find` (a structured query with no SQL), `module`
(everything known about one module) and `graph` (part of the dependency graph
as data, with optional Mermaid text). `gamio help` lists every command and its
options, so an agent can discover the interface from the tool itself. The owner and the agent running on the owner's
behalf get answers that always name the run they read, never modify the store,
and always use the standard one-document JSON contract.

### 1.2 Users and roles

- Owner (the developer or architect) — may run all five commands and read
  their answers.
- Ordinary member (the AI coding agent) — the same, on the owner's behalf.
  These commands are the agent's main way of exploring a project.
- Outsider — nothing: there are no accounts and no network access.
- Unauthenticated visitor — nothing: Gamio is a local command and opens no
  network port.

### 1.3 User stories

- As an agent, I want to ask for the schema, the edge kinds and the list of
  analyses, so that I can form a correct question without reading Gamio's
  source.
- As an agent, I want to run my own read-only SQL with parameters, so that I
  can answer questions the built-in analyses do not cover.
- As an agent, I want a structured query over the main fact entities without
  SQL, so that I can filter, select and order facts without knowing the schema
  or risking a bad statement.
- As an agent, I want everything known about one module in a single answer, so
  that I can assess it without joining several queries.
- As an agent, I want a dependency graph extracted as data, with Mermaid
  text on request, so that I can reason over it or pass it on as a diagram.
- As an agent, I want `gamio help` to list every command with its options and
  defaults as JSON, so that I can learn the interface without reading docs.

### 1.4 Acceptance criteria

1. Given a store, when `gamio query "DELETE FROM units"` runs, then the
   answer is `ok: false` with a message saying the statement is not read-only,
   and the store is unchanged (outline candidate AC1, with the real table
   name; AC-3 of `AUDIT.md` section 6.6).
2. Given a store, when `gamio query "select ? as x" --params '["a'\''b"]'`
   runs, then the answer contains `a'b`, and values travel as statement
   parameters, never as interpolated text (AC-3 of `AUDIT.md` section 6.6).
3. Given a store, when `gamio describe` runs, then the answer names the run
   and lists every table with its columns (name, type, unit, meaning and
   whether the value can be null), every edge kind declared by the run's facts
   files with its language, meaning and whether it binds at compile time, and
   every analysis available for the run's languages with an example question
   (the list is empty when feature 003 is built, because the catalog arrives
   with feature 004; the shape does not change).
4. Given a store, when `gamio describe --topic X` runs, then the answer holds
   only that section or that one table's entry; an unknown topic is
   `ok: false` with a message naming the valid topics.
5. Given a query or find with more rows than the limit, when it runs, then
   the answer says the result is truncated, gives the total number of results
   and a cursor for the next page in keys this feature adds to the map
   (decision D-9); passing that cursor returns the next page. Without
   `--limit`, at most 100 rows are returned; a limit above 1000, zero or
   negative is rejected, never clamped.
6. Given a store with several runs, when any of the five commands runs, then
   without `--run` it reads the newest run and reports its id; with
   `--run ID` it reads that run; an unknown id is `ok: false` naming the id;
   a store with no runs is `ok: false` saying to run `gamio collect` first.
   For `query`, table names in the caller's SQL see only the selected run (the
   `main.` prefix remains the way to reach all runs).
7. Given a module name that the run does not hold, when `gamio module` runs,
   then the answer is `ok: false` with a message naming that module.
8. Given a module that the run holds, when `gamio module` runs, then one
   answer holds its facts (language, kind, group, file, line, loc, documented,
   attributes, a one-item list staying a list), its symbols, its edges in and
   out collapsed to one entry per `{from, to, kind}` with a `count` and the
   first reference's file and line (at most 100 each way, with
   `incoming_total` and `outgoing_total`), its unresolved references whose ref
   equals the unit name or starts with it followed by a dot, and a neighbours
   list of units within the requested depth (default 1, maximum 3) in either
   direction. When units of several languages share the name, the answer is
   `ok: false` naming the languages and asking for `--language`. Issues and
   coverage are not part of the dossier; those tables arrive with feature 005.
9. Given a scope, when `gamio graph` runs, then the answer holds nodes and
   edges collapsed to one entry per `{from, to, kind}` with a `count`, at most
   `--limit` edges (default 500, maximum 5000) with `total` and `truncated`;
   with the value-less flag `--mermaid` it holds the same JSON plus the same
   graph as Mermaid text under a `mermaid` key. The output is always JSON. The
   whole graph or a scoped part of it (`unit:NAME` or `group:NAME`),
   direction, depth, edge-kind filter, `--language` and the failure states are
   the ones set out in §2.2.
10. Given any of the four entities `units`, `symbols`, `edges` or `groups`,
    when `gamio find --entity NAME` runs with JSON `--where`, `--fields` and
    `--order`, then the answer holds rows with the requested fields, filtered,
    ordered and limited as asked, with boolean fields shown as true or false.
11. Given invalid input on any of the five commands — an unknown option
    (the message names the command's valid options), entity, field, operator,
    topic, scope, direction or edge kind; a value given to a value-less flag; a
    malformed JSON argument; a wrong argument count; invalid SQL or a wrong
    number of parameters; an out-of-range numeric option — then the answer is
    `ok: false` with one plain message naming the offending input, and nothing
    is written. Messages are never truncated.
12. Given any of the five commands against a fixed run, when it answers, then
    the output matches its golden file under `test/golden/`, compared after
    decoding (AC-4).
13. Given any of the five commands, when it runs, then nothing in the store
    changes: the database file bytes and its directory are identical before
    and after.
14. Given `gamio help`, `gamio --help` or any command line containing
    `--help`, when it runs, then the answer is `ok: true` with
    `data.commands`: every command sorted by name, each with `name`,
    `summary`, `usage` and `options` (`name`, `value`, `default`,
    `description`), matching `test/golden/help.json`; exit status 0. The
    missing-command and unknown-command errors end with `Run gamio help to
    list the commands.`

### 1.5 Out of scope

- Running the analyses listed by `describe`: `analyze` is feature 004, and
  the two data-dependent analyses are feature 005; history analyses are
  feature 006.
- Any write to the store, including creating or modifying runs.
- A query macro language like the old CQL.
- HTML, PNG or SVG output, and running the Graphviz program.
- Issues and coverage in the module dossier; `issues` and `coverage` tables do
  not exist until feature 005.
- `group_edges` and `unresolved` as `find` entities; `query` reaches every
  table.
- Finding or running external programs; these commands open no network
  connection and run no subprocess.
- Changing the store schema or creating new tables.

### 1.6 Open questions resolved

The outline's problem, roles and out-of-scope list were confirmed unchanged
at Gate 1, and its candidate criteria 1–9 became AC1–AC9 as corrected below.
The outline's four open questions (statement check with comments or several
statements; which run is read; default and maximum limit; whether graph
renders Mermaid itself) are answered in Q/E rows below. Engineering answers
E1–E8 were confirmed at Gate 2.

| # | Question | Answer |
| --- | --- | --- |
| Q0 | Confirm expanding outline 003 as restated (five read-only exploration commands, optional `--run` defaulting to newest) against the on-disk feature 001 work? | Proceed as restated. |
| Q1 | How should the product doc cover `find`? | Add story + criteria (the outline had neither for find). |
| Q2 | What should `module` return in feature 003? | Dossier without issues/coverage: unit facts, symbols, edges in and out, unresolved references naming the unit; issues and coverage are out of scope until feature 005. |
| Q3 | What should `describe` return for analyses in feature 003? | Always include; empty now (`[]`) because the catalog arrives in feature 004, and 004 fills it without changing describe's shape. |
| Q4 | How should each of the five commands choose which run to read? | Optional `--run ID`, default newest; an unknown id fails naming it; a store with no runs fails saying to collect first. |
| Q5 | What default and maximum should `query` and `find` use for `--limit`? | Default 100, max 1000; a limit above 1000 is rejected with `ok: false` naming the maximum, never clamped. |
| Q6 | How should `graph` deliver Mermaid output in feature 003? | Render Mermaid in 003: `--format json` (default) or `--format mermaid`; a pure `Gamio.Render.Mermaid` module under `lib/gamio/render/` encodes the text and feature 005 reuses it. AC7 stays. |
| Q7 | Which entities should `find --entity NAME` support in feature 003? | `units`, `symbols`, `edges`, `groups`; the rest stay reachable through `query`. |
| Q8 | Does feature 003 implement `describe --topic`? | Yes, optional topic filter: plain describe returns the whole schema document; `--topic` returns one section or one table entry; unknown topic fails naming the valid topics. |
| E1 | How should `--run` scope `query`'s arbitrary SQL? | Run-scoped temp views: the store adapter creates temporary views of the run's fact tables filtered to that run_id on the read-only connection; unqualified table names see only the selected run and `main.<table>` reaches all runs. The store file is untouched. |
| E2 | How should result rows be encoded in `data.rows` for `query` and `find`? | Objects keyed by column name; a SQL query whose result has duplicate column names fails naming the duplicate column. |
| E3 | What keys and option should paginate `query` and `find`? | `--cursor N` non-negative integer offset (default 0); `data` carries `columns`, `rows`, `total`, `truncated`, `next`; `next` is the integer offset of the next page when truncated and null otherwise. |
| E4 | How should `--where`, `--fields` and `--order` be encoded for `find`? | JSON arguments: `--where` object mapping field to scalar equality or an operator object (`eq`, `ne`, `lt`, `lte`, `gt`, `gte`, `like`, `in`); `--fields` array of field names; `--order` array of `"field"` or `"field asc|desc"`. |
| E5 | What should `module --depth N` control? | `incoming`/`outgoing` stay the direct edges; `--depth N` (default 1, max 3) adds a `neighbors` list of unit summaries reachable within N hops in either direction. |
| E6 | What contract should `graph` implement? | Explicit scopes `all` (default), `unit:NAME`, `group:NAME`; direction `out|in|both` (default `both`); depth 1..5 (default 1); `--edge-kinds` subset of the run's declared kinds; format json returns `{nodes, edges}`, format mermaid returns the same plus a `mermaid` key. |
| E7 | Which shape should the new query and store code take? | Semantic `Gamio.Ports.FactStore` read callbacks (`resolve_run`, `describe_run`, `query`, `module_info`, `graph`) implemented by the SQLite store/reader; pure modules under `lib/gamio/query/` (`Guard`, `Schema`, `Params`, `Builder`); `Gamio.Render.Mermaid`; `Gamio.Analysis.Catalog.list/1` returning `[]` until 004. |
| G1 | Gate 1 product summary corrections? | None. |
| G2 | Gate 2 engineering design corrections? | None. |
| A1 | Plan audit 2026-12-22: which Elixir is the minimum? | 1.18 (decision D-15); `String.replace_invalid/1` is used. |
| A2 | Plan audit: how does `graph` give Mermaid now that JSON is always the default? | `--format` is removed. The value-less flag `--mermaid` adds a `mermaid` key to the JSON answer. Q6 and E6 are superseded where they name `--format`. |
| A3 | Plan audit: how are large graph and module answers bounded? | Edges collapse to unique `{from, to, kind}` with `count` and the first reference by (file, line); `graph --limit` 1..5000, default 500, with `total` and `truncated`; module edges capped at 100 each way with `incoming_total` and `outgoing_total` (decision D-16). |
| A4 | Plan audit: what happens with invalid UTF-8 in stored text? | `query` values, `find` rows and every reader string pass `String.replace_invalid/1`; the bad bytes become U+FFFD and the JSON document always encodes. |
| A5 | Plan audit: how does an agent discover the commands? | `gamio help` (and `--help` anywhere) prints `Gamio.API.commands/0`; unknown-option errors list the valid options. |
| A6 | Plan audit: how are units with the same name in several languages chosen? | `module` and `graph` take `--language`; without it, a name held by several languages fails naming them. |
| A7 | Plan audit: known limits kept as documented behaviour? | SQL that starts with a `--` comment cannot be passed on the command line (the option parser reads it as an option), so start with `SELECT` or `WITH`; `query` pages follow the caller's `ORDER BY`, so SQL without one may page in an unstable order. Both are stated in `gamio help`. |
| A8 | Plan audit: how are one-item attribute lists stored? | As one JSON row (writer change in build step 1), so `module` returns `["GenServer"]`, not `"GenServer"`. |

---

## 2. Design decisions

Plain language. Exact paths, signatures, columns and messages are in the build
doc.

### 2.1 Design considered

**Command registration.** Option A: one module per command under
`lib/gamio/commands/` (`Describe`, `Query`, `Find`, `Module`, `Graph`) plus a
small shared `Gamio.Commands.Read` helper for context building, run
resolution and numeric option parsing, with `Gamio.API` dispatching.
Option B: functions inside `Gamio.API` or inside the command line. Chosen: A,
because dependencies point inward and the command line holds no business
logic (design rules 1 and 10), while the shared helper keeps the five read
commands from copying the same option contracts.

**Read-only statement check.** Option A: a pure tokenizer in
`Gamio.Query.Guard` that skips comments and quoted strings, allows one
statement with an optional trailing semicolon, and accepts `SELECT` or a
`WITH` whose main verb is `SELECT`; the store connection is opened read-only
as a second defense. Option B: a regular expression, or accepting whatever
SQLite's read-only connection refuses. Chosen: A, because the tokenizer lives
in `lib/gamio/query/` with no database access, as the layer map requires, and
gives every rejected write the same message saying the statement is not
read-only, which a SQLite error cannot (design rule 5).

**Query run scope.** Option A: the store adapter creates temporary views of
the run-scoped tables filtered to the selected run on the read-only
connection, so ordinary SQL sees one run while `main.<table>` still reaches
all runs. Option B: run the raw SQL over the whole store and use `--run` only
as a check. Chosen: A, because every command reads the chosen run, and a
temporary schema does not touch the store file (design rules 5 and 10).

**Store boundary and query modules.** Option A: extend `Gamio.Ports.FactStore`
with semantic read callbacks (`resolve_run`, `describe_run`, `query`,
`module_info`, `graph`), implemented by the SQLite store through its reader,
with pure `Gamio.Query.Schema` (table, column and entity metadata),
`Gamio.Query.Params`, `Gamio.Query.Builder` (structured find to parameterized
SQL and pagination wrapping) and `Gamio.Query.Guard`. Option B: one generic
select callback with every command writing its own SQL. Chosen: A, because
commands depend on a behaviour and never on SQLite, SQL stays parameterized
and testable in pure modules, and the port states what each feature needs
(design rule 1 and the layer map in `architecture.md` section 4).

**Pagination.** Option A: `--cursor N` is a non-negative offset and `next` is
the next offset or null. Option B: an opaque encoded token. Chosen: A,
because the store is stateless and an integer offset is deterministic and
transparent (design rule 9).

**Renderers and analyses.** Option A: `Gamio.Render.Mermaid` arrives in this
feature under `lib/gamio/render/` as a pure encoder used by `graph`, and
`Gamio.Analysis.Catalog.list/1` exists returning `[]` until feature 004 fills
it. Option B: defer Mermaid to feature 005 and omit the analyses key until
004. Chosen: A, because the command surface promises graph optionally as
Mermaid and the describe shape stays stable; both are pure modules with no
side effects (design rule 1).

**Dossier contents.** Option A: unit facts, symbols, direct in/out edges,
unresolved references naming the unit, and depth-limited neighbours.
Option B: include empty `issues` and `coverage` keys now. Chosen: A, because
the store has no such tables until feature 005 and empty keys would
misrepresent "not collected" as "none" (design rule 2: facts, not
placeholder opinions).

### 2.2 What changes

- **Data:** No schema or table change. Every response of the five commands
  carries the id of the run it read. `describe` documents all fourteen store
  tables with each column's name, type, unit, meaning and nullability from
  static metadata; its edge kinds come from the run's `edge_kinds` rows and
  its analyses from a catalog that is empty today. `find` exposes the stored
  columns of four entities (`units`, `symbols`, `edges`, `groups`) minus
  `run_id`, with boolean fields converted to true/false; rows are keyed by
  column name like `query` rows. `module` reconstructs a unit's attributes
  from the attribute rows, lists its symbols, direct inbound and outbound
  edges, unresolved references naming it, and depth-limited neighbour
  summaries. `graph` returns unit summaries as nodes and collapsed edges
  (`count`, first file and line) as edges. Strings that are not valid UTF-8
  are cleaned with `String.replace_invalid/1` before they reach the answer.
- **Behavior and rules:** The read-only rule lives in `Gamio.Query.Guard`
  (pure tokenizer) and the store's read-only connection; run resolution
  (`resolve_run`), run-scoped querying with temporary views, pagination,
  module assembly and graph selection live in the SQLite store reader behind
  `Gamio.Ports.FactStore`; option parsing and orchestration live in
  `lib/gamio/commands/` with shared helpers in `Gamio.Commands.Read`;
  structured find parsing and SQL building live in `Gamio.Query.Builder`,
  with table/column/entity metadata in `Gamio.Query.Schema` and `--params`
  decoding in `Gamio.Query.Params`; Mermaid text lives in
  `Gamio.Render.Mermaid`. `describe --topic` accepts `tables`, `analyses`,
  `edge_kinds`, or `table:<name>` for any table; each returns only its own
  key. `module --depth` defaults to 1 (maximum 3). `graph` accepts
  `--scope all|unit:NAME|group:NAME` (default `all`), `--direction
  out|in|both` (default `both`), `--depth` 1..5 (default 1),
  `--edge-kinds` a comma-separated subset of the run's declared kinds
  (default all), `--language LANG`, `--limit N` (default 500, maximum 5000)
  and the value-less flag `--mermaid`. The output is always JSON. A scope that is
  not `all` seeds from one unit or all units of a group and keeps the units
  within the requested direction and depth; edges are the stored edges of
  the allowed kinds whose two endpoints are both in the selected node set,
  collapsed and capped as in AC9. `module` takes `--language` and caps its
  edge lists at 100 each way. Unknown-option messages list the command's
  valid options. `gamio help` prints the command list from
  `Gamio.API.commands/0`; `--help` anywhere on the line does the same.
- **Screens and routes:** Five commands plus `help` on the existing command line, with
  the options listed in §1.6 and §2.1: `describe [--topic …]`,
  `query SQL [--params JSON] [--limit N] [--cursor N]`,
  `find --entity NAME [--where JSON] [--fields JSON] [--order JSON]
  [--limit N] [--cursor N]`,
  `module NAME [--depth N] [--language LANG]`,
  `graph [--scope …] [--direction …] [--depth N] [--edge-kinds CSV]
  [--language LANG] [--limit N] [--mermaid]`; all take `--run ID` and
  `--db PATH`; `help` takes nothing. Defaults:
  limits 100 (maximum 1000, rejected above it), cursor 0, run newest, db
  `<cwd>/.gamio/facts.db`. Success is the standard `ok`/`data` document with
  no warnings; every failure is one plain `error` message naming the
  offending input, store path, run id or unit. A store with no runs answers
  `ok: false` saying to run `gamio collect` first; an unknown run id names
  it and points at `gamio runs`.
- **Access:** Unchanged. The owner and the ordinary member may run all five
  commands and read their answers; an outsider and an unauthenticated visitor
  get nothing, because there are no accounts and no network access. Every
  command opens the store read-only and writes no file; `query` with a write
  statement or a write CTE is refused before execution with the not-read-only
  message (rule 5 and `architecture.md` section 8).
- **Background work:** None. No process, timer or retry; each command is one
  synchronous call.
- **Configuration:** None. No environment variable and no new config key; the
  doc path still comes from `--db` or the documented default, and the only
  new settings are per-call options with the defaults above.

### 2.3 External dependencies

- **SQLite (through the existing `exqlite` package inside the store
  adapter).** Relied on for opening the store read-only, for `CREATE TEMP
  VIEW` on that read-only connection (temporary schema only; the database
  file is never written), for preparing and parameter-binding any accepted
  `SELECT`/`WITH` statement, for reporting result column names (duplicate
  names fail with a message), and for counting rows through the wrapped
  query so `total`, `truncated` and `next` are exact. When SQLite reports an
  error for invalid SQL, the command answers `ok: false` with that plain
  reason; a wrong placeholder count is caught before binding with a message
  naming the expected and actual count. The owning module is
  `Gamio.Store.SQLite.Reader` behind `Gamio.Store.SQLite`; no other code
  references `Exqlite`.
- **No git, no external extractor and no other program.** The five commands
  run no subprocess and read no environment variable.

### 2.4 Assumptions and risks

- SQLite permits creating temporary views on a connection opened with
  `mode: :readonly`; the store step's query test proves it on the local
  engine. If it does not, the builder stops and reports instead of falling
  back to a writable connection.
- SQLite accepts a `WITH` query inside the count wrapper `SELECT COUNT(*)
  FROM (<sql>)`; the query pagination test proves it on the local engine and
  stops the step if not.
- Result column names from SQLite's prepare API are available before fetch
  and expose duplicate names; a test pins the duplicate-column error.
- Feature 002 is finished (`Status: done`) and the tree is clean before this
  build starts; the build doc makes that a precondition rather than planning
  against moving code.
- The minimum Elixir is 1.18 (decision D-15, `elixir: "~> 1.18"` in
  `mix.exs`); no function or option newer than 1.18 is used.
- Each build PR stays near 300 lines of library code (the build doc's §2.5)
  and passes `mix credo --strict` at every step.

---

## 3. How we verify

Every criterion is proven by a test in the suite; the project has a runner
and every result is observable by command, so there are no human rows.

| AC | What proves it | Kind |
| --- | --- | --- |
| AC1 | `Gamio.Query.GuardTest` non-read-only cases and `Gamio.Commands.QueryTest` "DELETE FROM units is refused as not read-only and the store is unchanged" | test |
| AC2 | `Gamio.Commands.QueryTest` "parameters are bound, not interpolated" (`select ? as x` with `a'b`) | test |
| AC3 | `Gamio.Commands.DescribeTest` "plain describe lists every table, the run's edge kinds and an empty analyses list" | test |
| AC4 | `Gamio.Commands.DescribeTest` topic tests (tables, edge_kinds, analyses, table:units) and "an unknown topic names the valid topics" | test |
| AC5 | `Gamio.Commands.QueryTest` "truncates with total and next and returns the next page with --cursor" and `Gamio.Commands.FindTest` "paginates find rows with total and next", plus limit-bound tests | test |
| AC6 | Each command test reads the newest run by default, reads `--run 1` explicitly, fails on an unknown id naming it and on a store with no runs; `Gamio.Commands.ReadTest` for the shared option parsing; `Gamio.Store.SQLite.ReaderTest` for run resolution and scoped query views | test |
| AC7 | `Gamio.Commands.ModuleTest` "an unknown unit is an error naming it" | test |
| AC8 | `Gamio.Commands.ModuleTest` "returns unit facts, attributes, symbols, collapsed edges and unresolved references", "reconstructs nested attributes from JSON rows", "depth adds neighbours within the requested hops" and "--language chooses between units that share a name"; `Gamio.Store.SQLite.WriterTest` one-item list test | test |
| AC9 | `Gamio.Commands.GraphTest` scope, direction, depth, edge-kinds, limit, language and `--mermaid` tests, `Gamio.Render.MermaidTest` "renders sorted nodes and edges as Mermaid text" and `Gamio.Interface.CLITest` value-less flag tests | test |
| AC10 | `Gamio.Commands.FindTest` tests for each entity, where operators, fields, order, limit and boolean conversion | test |
| AC11 | Validation cases in `GuardTest`, `ParamsTest`, `BuilderTest`, `OptionsTest`, `ReadTest` and every command test asserting the exact message | test |
| AC12 | Golden tests in the five command test files comparing decoded output with `test/golden/describe.json`, `query.json`, `find.json`, `module.json`, `graph.json` | test |
| AC13 | One "leaves the store unchanged" test in each of the five command test files hashing the database file and listing its directory before and after | test |
| AC14 | `Gamio.APITest` "help lists every command sorted by name" and `Gamio.Interface.CLITest` "help, --help and a command with --help print the help golden with status 0" | test |

---

## 4. Deviations

Filled by the builder.

| # | Build step | Plan said | Built instead |
| --- | --- | --- | --- |
| D1 | Steps 10, 12, 14, 16, 20, 21 | Add one `run/3` clause per command to `lib/gamio/api.ex`, matching an existing `"runs"` clause (and, in step 21, a `"help"` clause before a final catch-all clause, with missing/unknown messages changed there) | Registered `describe`, `find`, `graph`, `module` (as `ModuleCommand`) and `query` in the existing `@commands` map that `Gamio.API` already dispatches through; added the `"help"` clause before the generic `run/3` clause (help needs no `cwd`) and changed the missing/unknown messages in `run(nil, ...)` and `command_module/1`. Same observable contract (every test calls `Gamio.API.run/3` / `CLI.run/1`); no per-command clause was added |
| D2 | Steps 1, 17, 21 | Step 1 expects 5 tests in `writer_test.exs`; step 17 expects 12 tests in `cli_test.exs`; step 21 expects 17 tests across `api_test.exs` + `cli_test.exs` | 6, 15 and 20 tests respectively — the files already held 5, 13 and 3 tests before this feature (one extra writer test and three extra CLI tests beyond the planning tree); no test was added, removed or weakened beyond the steps' own edits, and each step was judged by `0 failures` at the higher count, as the user approved |

---

## 5. Drifts

Filled by the builder.

```
D1
  Cause: stale-context
  Evidence: pre-build lib/gamio/api.ex:15 held @commands %{"collect" => Collect, "ingest" => Ingest,
    "runs" => Runs} and lines 25-38 dispatched generically through command_module/1 — there was no
    "runs" clause and no catch-all clause to match or precede; .opencode/docs/architecture.md section 5
    (Elixir specifics) likewise states Gamio.API looks the command up in its @commands map. Built form:
    lib/gamio/api.ex:16 (@commands map), :38 ("help" clause), :40 (generic run/3), :245-251
    (command_module/1 unknown-command message)
  Why the plan missed it: the build doc was planned against an api.ex shape that feature 002's finished
    work had already replaced with map dispatch; the per-command clauses it describes no longer exist
  Fix applied: as the user approved at Step 0 — register the five commands in the existing @commands
    map, put "help" before the generic clause, and change the messages in run(nil, ...) and
    command_module/1; commands/0 and every command module are exactly as written
  Follow-up: none
```

```
D2
  Cause: stale-context
  Evidence: mix test test/gamio/store/sqlite/writer_test.exs reported 6 passed (Step 1 Expect: 5);
    mix test test/gamio/interface/cli_test.exs reported 15 passed (Step 17 Expect: 12);
    mix test test/gamio/api_test.exs test/gamio/interface/cli_test.exs reported 20 passed
    (Step 21 Expect: 17); pre-build counts were writer_test 5 tests, cli_test 13 tests, api_test 3 tests
  Why the plan missed it: the expected counts were taken from the tree at planning time, before the
    extra writer and CLI tests already present when feature 002 finished
  Fix applied: none needed in code — all tests pass at the higher counts; the counts here record the
    divergence, as the user approved at Step 0
  Follow-up: none
```
