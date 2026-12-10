# Gamio — Architecture

Shared context for every agent working on this project. It describes the system
as it exists today, the target domain it is growing toward, and the rules every
plan and every change must follow. When this file and the code disagree, the
code wins and this file is fixed in the same change.

- Docs root: `.opencode/docs/`. Feature documents live in `.opencode/docs/features/`.
- Specification source: `AUDIT.md` in the repository root. Its section 6 is the
  target design, section 8 the phases and section 9 the open questions. The
  maintainer owns that file; agents read it and record any deviation in this
  file instead of editing it.
- Last reconciled: 2026-12-09, at commit `35e8aa5` (the bare `mix new` scaffold).

---

## 1. Product

Gamio is a software archaeology tool for Elixir projects: a local command-line
program that an AI coding agent points at any Mix project. One command,
`gamio collect`, gathers facts about the project's code and history into a
SQLite store, and every collection is a new snapshot that overwrites nothing.
The agent then answers architecture questions with read-only commands, each
replying in a JSON document with `ok` and `data` or `error`. Gamio exists because architecture
erosion (dependency cycles, hub modules, boundary leaks) goes unnoticed while
the checks are expensive to run; Gamio makes those checks one command, and as
a side effect an agent spends less of its context re-reading source.

Users and roles:

| Role | Who | May do |
| --- | --- | --- |
| Owner | The developer or architect who installs Gamio and chooses which project to analyse | Everything: run `collect`, explore, read reports |
| Ordinary member | The AI coding agent, the main user | Everything the owner can, on the owner's behalf, including `collect` |
| Outsider | Anyone without access to that machine | Nothing: no accounts, no network access |
| Unauthenticated visitor | Not applicable | Gamio is a local command and opens no network port |

Current state (what is built):

| Area | Status |
| --- | --- |
| Package scaffold from `mix new` (`mix.exs`, application module) | built |
| Command-line entry (the `gamio` escript) | built |
| JSON output (the `ok`/`error` map) | built |
| Facts store and runs (`collect`, `runs`) | not started |
| Source, BEAM and app collectors | not started |
| Read-only exploration commands (`describe`, `query`, `find`, `module`, `graph`) | not started |
| Cross-references and coupling analyses (`analyze`) | not started |
| Importers, `report` and `diff` | not started |
| Git history collection and analyses | not started |

A row flips to `built` in the same change that builds it, never before.

**Decisions that supersede `AUDIT.md`.** Where `AUDIT.md` and this file
disagree, this file wins.

| # | Decision | Date | What it supersedes |
| --- | --- | --- | --- |
| D-1 | The package is named Gamio, the namespace is `Gamio`, the command is `gamio`. | 2026-12-09 | The working name `archeo` / `Archeo` in `AUDIT.md` section 6 and question Q-1 |
| D-2 | There is no MCP server. The command-line interface is the only interface, and acceptance criterion AC-7 is retired. | 2026-12-09 | `AUDIT.md` section 6.1 (`interface/mcp/`), section 6.3 ("MCP resources"), section 6.6 (AC-7) and question Q-5 |
| D-3 | Git history is collected and analysed in v0.1, with the five signals of the `git-autopsy` skill. | 2026-12-09 | `AUDIT.md` section 6.2 (no history tables) and section 6.5 (no history analyses) |
| D-4 | Supported Elixir is `~> 1.17`, and CI runs one row per minor from 1.17 to the newest stable release. | 2026-12-09 | `AUDIT.md` finding F-601 and question Q-3 ("the latest two minors"), and the pin `~> 1.20` currently in `mix.exs` |
| D-5 | JSON is encoded with the `jason` package, not with Elixir's built-in `JSON` module, which exists only from Elixir 1.18. | 2026-12-09 | `AUDIT.md` finding F-602 ("standard library only") |
| D-6 | `describe` ships with the read-only commands (feature 003), not with the scaffold. | 2026-12-09 | `AUDIT.md` section 8, phase P0 |
| D-7 | Mix tasks are not built in v0.1. The command line is the only interface. | 2026-12-09 | `AUDIT.md` section 6.1 (`interface/mix_tasks/`) and the last row of its section 7 |
| D-8 | Failures are plain strings: `Gamio.API.run/3` returns `{:error, String.t()}` and the envelope's `error` field holds that message. There is no `Gamio.Error` module, no error codes and no hint/details structure. | 2026-12-10 | `AUDIT.md` section 6.4 (the error-code list) and feature 000's §2.2/§2.4 (the `Gamio.Error` struct), both superseded before any command shipped |
| D-9 | The wire output is a minimal map: `%{"ok" => true, "data" => ...}` or `%{"ok" => false, "error" => ...}` — nothing else. There is no `Gamio.Envelope` and no `Gamio.Render.JSON`; the command line encodes the result map with `Jason.encode!/1` itself. | 2026-12-10 | `AUDIT.md` section 5 principle 2 (the versioned envelope with `schema_version` and `page`), feature 000's §2.2/§2.4 (the `Gamio.Envelope` struct and `Gamio.Render.JSON`), and the envelope wording of D-8 |

### 1.1 Monetization

- **Model and price:** none. Gamio is free and open source under the MIT
  license and is published on hex.pm.
- **Conversion event:** none. No feature doc will add one.
- **Payment provider:** none. No feature doc will add one.
- **Free boundary:** there is no paid tier. Everything Gamio does is free.

---

## 2. Stack

- Elixir, pinned with `elixir: "~> 1.17"` in `mix.exs` (decision D-4). Change
  the pin and this line together or neither.
- Toolchain used for this revision: Elixir 1.20.3 on Erlang/OTP 29, with Hex
  2.3.2. Version pinning exists only in `mix.exs`; the repository has no
  `.tool-versions` file.
- No framework. Gamio is a library plus an escript. It uses no web framework
  and no Ecto.
- Database: none today. The target is one SQLite file holding facts about the
  analysed project, reached only through the `exqlite` package inside
  `lib/gamio/store/sqlite/` (feature 001). Gamio keeps no data of its own.
- Interface: the command line only. Agents read the JSON document on stdout;
  people read Markdown and Mermaid text. There is no HTML and no image output.
- JSON: the `jason` package, installed (decision D-5).
- Authentication, background work, caching and file storage: none. No
  accounts, no jobs, no hosted storage, no network calls.
- Testing: ExUnit through `mix test`. Today the suite has 6 tests in
  `test/gamio/`, mirroring `lib/`, plus the golden file
  `test/golden/cli_unknown_command.json`.
- Lint and formatting: `mix format` with `.formatter.exs`, working today.
  `mix credo --strict` is wired up by feature 000 with Credo's default
  configuration. The only custom Credo check allowed is the one acceptance
  criterion AC-5 asks for (feature 005).
- Deploy target: nothing hosted. The tool is built locally as the escript
  `gamio` (`mix escript.build`, wired up by feature 000), and the package is
  published on hex.pm.

Commands the build agent runs (always through the project's own entry points):

```
mix deps.get
mix compile --warnings-as-errors
mix format --check-formatted
mix credo --strict
mix test
mix escript.build
mix docs
```

This list is authoritative. A feature doc's verify step and
`implement-feature`'s final verification both come from here, so every line
must be copy-pasteable on a clean checkout of this machine.

Which commands work today, and which feature wires up the rest:

| Command | Works on 2026-12-09 | Wired up by |
| --- | --- | --- |
| `mix deps.get` | Yes: fetches the four dependencies and writes `mix.lock` | Feature 000 |
| `mix compile --warnings-as-errors` | Yes | Already present |
| `mix format --check-formatted` | Yes, and the project is formatted | Already present |
| `mix credo --strict` | Yes | Feature 000 |
| `mix test` | Yes: 6 tests | Already present |
| `mix escript.build` | Yes: writes the `gamio` escript | Feature 000 |
| `mix docs` | Yes | Feature 000 |

Notes on the commands:

- `mix compile --warnings-as-errors --force` recompiles everything;
  `AGENTS.md` names it the preferred compile check.
- `mix test test/gamio/api_test.exs:9` runs a single test by file and line.
- Every command must pass on each CI row (Elixir 1.17.3, 1.18.6, 1.19.7 and
  1.20.5), except the format check, which runs on the newest row only because
  the formatter's output is not guaranteed to be identical across versions.
- Building the `exqlite` dependency needs `make` and a C compiler on the
  machine; hex.pm lists `make` as a build tool for exqlite 0.44.0.

---

## 3. Domain map

One subsection per bounded area, one line per concept, each naming the file
that owns it. A reader who has never opened the repo should be able to predict
where a thing lives.

### Package scaffold (exists today)

- `Gamio` — the package's entry module; documentation only, it holds no
  functions.
- `Gamio.Application` — the OTP application callback. It starts
  `Gamio.Supervisor` with strategy `:one_for_one` and an empty child list.
  File: `lib/gamio/application.ex`.

### Output contract (built by feature 000)

- `Gamio.API` — the only entry point that interfaces use. Every call returns
  `{:ok, result}` or `{:error, String.t()}` (decision D-8). File:
  `lib/gamio/api.ex`.

The printed document itself has no module: the command line builds the
result map (`ok` plus `data` or `error`, decision D-9) and encodes it with
`Jason.encode!/1` directly.

### Target domain (to be built, name things this way)

Names come from `AUDIT.md` section 6 with the `Gamio` prefix. A concept whose
file is not yet named gets it from the plan of the feature that first needs
it, and that plan updates this list.

Domain (pure functions over data, no input or output):

- `Gamio.Context` — the explicit context threaded through every call, holding
  the database path resolved once at the interface edge. It is never read from
  application environment or `Mix.env()`. File: `lib/gamio/context.ex`
  (feature 001).
- `Finding` — what an analysis returns: `id`, `severity`, `title`, `subject`,
  `metrics` (a map), `evidence` (a list of `%{file, line}`) and `rationale`.
- `Run` — one collection: a new numbered snapshot with start and finish
  times, git SHA, tool and toolchain versions, and the status of each phase.
  A finished run is never modified.
- `Gamio.DSM` — DSM triangularization: it orders a dependency matrix and
  returns its cyclic groups. File: `lib/gamio/domain/dsm.ex` (feature 004).
- `Gamio.Centrality` — degree centrality over a graph, used to rank hub
  modules. File: `lib/gamio/domain/centrality.ex` (feature 004).
- Module, Function, Edge, Graph and Metrics — the remaining domain concepts
  named in `AUDIT.md` section 6.1. Files under `lib/gamio/domain/`, named by
  the plan of feature 001, 002 or 004.

Ports (behaviours only, under `lib/gamio/ports/`):

- `Gamio.FactSource` — one implementation per collector.
- `Gamio.FactStore` — implemented by the SQLite store.
- `Gamio.Renderer` — implemented by each text renderer (feature 005). The
  JSON output is not a renderer: the command line encodes with `Jason`
  directly (decision D-9).
- `Gamio.Analysis` — the behaviour every catalog analysis implements:
  `id/0`, `describe/0` and `run/2` (`AUDIT.md` section 6.5). File under
  `lib/gamio/analysis/` (feature 004).

Facts store (target; feature 001):

- One SQLite file with a versioned schema. hex.pm's exqlite package is
  reached only inside `lib/gamio/store/sqlite/`, which holds the migrations,
  the batch writer and the read-only reader.
- Tables from `AUDIT.md` section 6.2: `meta`, `runs`, `phase_results`,
  `apps`, `modules`, `functions`, `edges`, `app_edges`, `coverage`, `issues`,
  `unresolved`. Every fact row carries `run_id`. Modules are identified by
  their name, functions by module, name, arity and kind.
- Edge kinds from `AUDIT.md` section 6.2: `remote_call`, `import`, `alias`,
  `require`, `struct`, `macro`, `ecto_assoc`, `behaviour`.
- History tables are added by feature 006.

Collectors (target; files named in `AUDIT.md` section 6.1):

- `lib/gamio/collect/source_ast.ex` — modules, functions, macros, cyclomatic
  complexity, size, and whether documentation and specs are present.
- `lib/gamio/collect/beam.ex` — behaviours, exports and structs, read from
  compiled `.beam` files in `_build`.
- `lib/gamio/collect/apps.ex` — OTP applications and the edges between them.
- `lib/gamio/collect/tracer.ex` — cross-references recorded while the target
  compiles (an optional phase).
- `lib/gamio/collect/ecto.ex`, `lib/gamio/collect/coverage.ex`,
  `lib/gamio/collect/credo.ex` — optional importers (feature 005).
- A git history collector under `lib/gamio/collect/`, file named by the plan
  of feature 006.

Analysis catalog (target; `AUDIT.md` section 6.5 plus decision D-3). Each
analysis is a module under `lib/gamio/analysis/` implementing
`Gamio.Analysis`, and is run by name with `gamio analyze <id>`:

| id | Question it answers | Built by |
| --- | --- | --- |
| `size.largest_modules` | Where is the bulk of the code? | 004 |
| `complexity.hotspots` | Which functions are the most complex? | 004 |
| `coupling.hubs` | Which modules have the highest in and out degree? | 004 |
| `coupling.cycles` | Which modules form cycles, and what layering avoids them? | 004 |
| `coupling.compile_time_chains` | Which modules cause wide recompilations? | 004 |
| `boundaries.cross_app` | Which application edges break the allowed layering? | 004 |
| `boundaries.namespace_leaks` | Where does outside code call into `Foo.Internal.*`? | 004 |
| `hygiene.undocumented_public` | Which public functions have no documentation or spec? | 004 |
| `hygiene.dead_candidates` | Which public functions have no inbound reference? | 004 |
| `risk.untested_complexity` | Which code is complex and poorly covered? | 005 |
| `data.ecto_graph` | How are Ecto schemas associated? | 005 |
| Five history analyses (churn hotspots, bus factor, bug clusters, momentum, firefighting) | How has the project changed, and where is the risk in its history? | 006 |

Renderers (target; `AUDIT.md` section 6.1):

- `lib/gamio/render/markdown.ex` and `lib/gamio/render/mermaid.ex` — text
  for people (feature 005).
- `lib/gamio/render/dot.ex` — DOT text. No Graphviz binary is ever run.
  JSON needs no renderer: the command line encodes with `Jason` directly
  (decision D-9).

Later (no v0.1 feature builds these):

- Treemap SVG renderer (`lib/gamio/render/treemap_svg.ex`).
- Mix tasks under `lib/gamio/interface/mix_tasks/`.
- HTML and Livebook reports, PNG and SVG image rendering, and a query DSL
  layer above the structured query.

---

## 4. Where code lives

| Kind of code | Location | Rule |
| --- | --- | --- |
| Package entry and application | `lib/gamio.ex`, `lib/gamio/application.ex` | `Gamio` is documentation only; new processes go into the child list of `Gamio.Supervisor`, never into a second supervision tree |
| Output contract and API | `lib/gamio/api.ex`, `lib/gamio/context.ex` | Top-level `Gamio.*` modules that every layer may reference |
| Pure domain | `lib/gamio/domain/` | Functions over data only. No file, database or process access, and no reference to `Mix`, `Exqlite` or `File` |
| Ports | `lib/gamio/ports/` | Behaviour definitions only; no implementations |
| Collectors | `lib/gamio/collect/` | Adapters that read a project and produce facts. They may read files and use public Mix APIs; they never write to the store directly |
| SQLite store | `lib/gamio/store/sqlite/` | The only place that references `Exqlite`. Migrations, the batch writer and the read-only reader live here |
| Query guard and builder | `lib/gamio/query/` | Enforces read-only SQL and builds SQL with parameters from a structured query. No database access of its own |
| Analyses | `lib/gamio/analysis/` | One module per catalog analysis, implementing `Gamio.Analysis`. Returns data; never renders, never touches a database or a file |
| Renderers | `lib/gamio/render/` | Text encoders only. No shell command and no image rendering |
| Command-line interface | `lib/gamio/interface/cli.ex` | Parses arguments, calls `Gamio.API`, prints the JSON document, sets the exit status. No business logic |
| Mix tasks | `lib/gamio/interface/mix_tasks/` | Reserved by the layout. Empty in v0.1 (decision D-7) |
| Tests | `test/` | Mirrors `lib/`: `lib/gamio/x/y.ex` is tested in `test/gamio/x/y_test.exs` |
| Test helpers | `test/support/` | None today; shared helpers go here |
| Fixture projects | `test/fixtures/` | Projects for tests to analyse, generated by the test run, never committed as binary databases |
| Golden files | `test/golden/` | Expected JSON outputs, compared after decoding |
| Documentation for agents | `.opencode/docs/` | This tree: `architecture.md`, `feature-template.md`, `features/` |
| Specification | `AUDIT.md` | Read-only input owned by the maintainer |

The one rule that decides which layer owns a decision: dependencies point
inward. `interface/` calls only `Gamio.API`; `Gamio.API` and the use cases
it orchestrates call domain functions and ports; `collect/`, `store/sqlite/`
and `render/` implement ports. Only adapters perform input or output. A module
in `domain/` or `ports/` that references an adapter, `Mix`, `Exqlite` or
`File` is in the wrong layer, whatever else it does.

---

## 5. Design rules

1. **Dependencies point inward.** Interfaces call only `Gamio.API`; use
   cases use domain functions and ports; adapters implement ports. Source:
   `AUDIT.md` section 4. It prevents findings F-101 and F-102.
2. **Facts in the store, opinions in analyses.** Collectors write only
   observations. A derived judgement lives in `lib/gamio/analysis/` and says
   how it was computed. Source: `AUDIT.md` section 5, principle 1.
3. **Append-only runs with natural keys.** `collect` creates a new run, and
   no statement changes or deletes an earlier run's rows. Rows are keyed by
   natural keys such as the module name, not by ids a later run invalidates.
   A reference that cannot be resolved is recorded in the `unresolved`
   table, never dropped silently. Source: `AUDIT.md` findings F-201 and
   F-106.
4. **Every response is one JSON document with `ok`.** Each command prints
   exactly one map — `%{"ok" => true, "data" => ...}` or
   `%{"ok" => false, "error" => ...}` (decision D-9) — and exits with status
   0 when `ok` is true and 1 when it is false. A feature that needs more
   keys (a run id, a page bound, a warning) adds them to the map in the same
   change. Source: `AUDIT.md` section 5 principle 2 and finding F-501,
   narrowed by decision D-9.
5. **Read-only by default.** Only `collect` writes, and only a new run. Every
   other command opens the store read-only, rejects any statement other than
   `SELECT` or `WITH` with an error message saying the statement is not
   read-only, and passes values as
   statement parameters, never as interpolated text. Source: `AUDIT.md`
   section 5 principle 3 and finding F-301.
6. **No code evaluation and no shell in analysis paths.** `lib/gamio/domain/`,
   `lib/gamio/query/`, `lib/gamio/analysis/` and `lib/gamio/render/` contain
   no call to `Code.eval_string`, `System.cmd` or `Mix.Shell.cmd`. Reports
   are composed from data, never from evaluated templates. Source:
   `AUDIT.md` section 5 principle 6 and acceptance criterion AC-5.
7. **Evidence-linked findings.** Every finding carries `file` and `line`
   locations that let an agent open the source and check. A finding with no
   source location, such as a repository-wide history finding, has
   `evidence: []` and names its evidence in `rationale`. Source: `AUDIT.md`
   section 5 principle 5; the exception follows from decision D-3.
8. **Run outside the target's dependencies.** Nothing requires adding Gamio
   to the analysed project's `mix.exs`. Collectors read source files and
   `_build` artifacts through public APIs (`Mix.Project.deps_paths/0`,
   `Mix.Project.apps_paths/0`, `:beam_lib.chunks/2`). Private APIs such as
   `Mix.Dep.Loader` are forbidden. Source: `AUDIT.md` findings F-402 and
   F-406 and section 5 principle 7.
9. **Deterministic facts and findings.** The same repository state and the
   same options produce the same facts, the same findings and the same
   finding order. Golden files under `test/golden/` protect this. Source:
   `AUDIT.md` section 5 principle 8 and finding F-603.
10. **One definition per command.** A command, its parameters and its result
    shape are defined once, behind `Gamio.API`. The command line only parses
    arguments, calls the API and prints the JSON document. Source: `AUDIT.md`
    section 6.3, with the MCP half removed by decision D-2.
11. **Atoms are downcase and defined only in code.** Every atom literal is
    written in lower case (`:one_for_one`, never `:ONE_FOR_ONE`).
    Never turn a string into an atom — no `String.to_atom/1`,
    `String.to_existing_atom/1`, no `List.to_atom/1` — so user input, file
    content and database values always stay strings. An atom exists only
    because a literal in the source defines it; nothing creates one at
    runtime, and the atom table never grows from input. Source: decision of
    2026-12-09.

### Elixir specifics that follow from the rules

- Domain modules have zero references to `Mix`, `Exqlite` and `File`
  (acceptance criterion AC-6). The directories that may reference them are
  `lib/gamio/collect/` (`Mix`, `File`), `lib/gamio/store/sqlite/`
  (`Exqlite`, `File`) and `lib/gamio/interface/`, which builds the context at
  the edge.
- JSON is encoded at the interface edge with `Jason.encode!/1`; there is no
  wrapper module (decision D-9), and no other module calls `Jason`. Do not
  use Elixir's built-in `JSON` module: it does not exist on Elixir 1.17
  (decision D-5). Test code may decode with `Jason.decode!/1`, because golden
  outputs are compared after decoding (section 7).
- Code must compile without warnings and pass `mix credo --strict` on Elixir
  1.17.3, 1.18.6, 1.19.7 and 1.20.5. No function or option introduced after
  Elixir 1.17 may be used (decision D-4).
- Every module has a `@moduledoc`: real text for modules that agents or
  developers call, and `@moduledoc false` for internal ones. Every public
  function has `@doc` and `@spec`.
- `mix format` with `.formatter.exs` is the only formatter. Its inputs cover
  `config/` although that directory does not exist yet; that is intentional.
- An `iex>` example in a `@doc` runs as a test when a test module calls
  `doctest`. Today no `@doc` contains an `iex>` example, so no test module
  calls `doctest`.
- Each collection phase is one transaction, and foreign keys are enforced
  (`PRAGMA foreign_keys=ON`) — `AUDIT.md` findings F-202 and F-203.

---

## 6. Interface conventions

- **Default output:** one compact JSON document on stdout, written for
  agents: `ok` plus `data` or `error` (decision D-9). `--format` selects
  `json` (the default when stdout is not a terminal), `md` or `table` for
  people. The one exception is `report`, which produces a Markdown document
  by design. Source: `AUDIT.md` section 6.1 and finding F-501.
- **Component library:** not applicable, because there is no graphical
  interface. The command line builds its result map and encodes it with
  `Jason.encode!/1`; it never concatenates JSON text by hand. Text renderers
  under `lib/gamio/render/` arrive with feature 005 (decision D-9).
- **Color and theme:** none. The JSON output carries no terminal escape
  sequences, and Markdown output uses no color and no images. Diagrams are
  Mermaid code blocks.
- **State handling:** a failure is always `ok: false` with a plain message
  string in `error` (decisions D-8 and D-9); never a bare atom, a nested
  object or a stack trace. An empty result is `ok: true` with an empty list
  in `data`. A feature that needs warnings or pagination adds those keys
  itself (decision D-9).
- **Error codes:** none. Decision D-8 removed the code list that
  `AUDIT.md` section 6.4 specifies: a failure carries its message string
  directly, and a feature that needs more context puts it in the message.
- **Accessibility floor:** every human-readable output is plain Markdown
  (headings, tables, fenced code blocks) that reads without color, images or
  scripts.

Command surface (target, from `AUDIT.md` section 6.3). The command-line
command is the only interface:

| Command | Purpose | Key parameters | Returns |
| --- | --- | --- | --- |
| `collect` | Create a new run | `phases`, `include_deps`, `db` | A run summary and the result of each phase |
| `runs` | List runs and show whether each is stale against the current `git HEAD` | `limit` | Runs with a `stale` flag |
| `describe` | The schema, the meaning of columns, the edge kinds and the analysis catalog | `topic` (optional) | A schema document |
| `query` | Read-only SQL with `?` parameters | `sql`, `params`, `limit`, `run` | Rows, columns and a `truncated` flag |
| `find` | A structured query without SQL | `entity`, `where`, `fields`, `order`, `limit` | Rows |
| `module` | Everything known about one module | `name`, `depth` | A module dossier |
| `graph` | Part of the dependency graph | `scope`, `direction`, `depth`, `edge_kinds` | Nodes and edges, optionally as Mermaid |
| `analyze` | Run one analysis from the catalog | `id`, `params` | Findings with evidence |
| `report` | Compose analyses into a document | `profile` (overview, boundaries or risk), `scope` | A Markdown document |
| `diff` | Compare two runs | `from`, `to` | Added and removed modules, new cycles, metric deltas |

---

## 7. Testing contract

- **Runner and style:** ExUnit through `mix test`. Tests live in `test/` and
  mirror `lib/`. Assertions use `assert`, `refute` and `assert_raise`; no
  third-party assertion library.
- **What every new surface is tested for:** the shape of a successful
  response (`ok: true` with `data`); every error message the surface can
  return; determinism (the
  same input gives the same output, checked against a golden file when the
  output is large or ordered); and, for every command except `collect`, that
  it writes nothing.
- **External systems:** none. The projects a test analyses are generated
  fixture projects under `test/fixtures/`. No binary database is committed
  as a fixture (`AUDIT.md` finding F-603). Golden outputs are JSON files
  under `test/golden/`, compared after decoding, so that key order in the
  encoded text does not matter.
- **Done means:** the seven commands in section 2 all exit with status 0
  locally, and CI is green on its four rows.

Today's suite: 6 tests in `test/gamio/` — `api` and `interface/cli` — plus
the golden file `test/golden/cli_unknown_command.json`, compared after
decoding.

---

## 8. Security and data

- **What must never be returned:** nothing is secret today, because the tool
  only prints an error document. In the target, the facts about an analysed
  project (file paths, module and function names) and the author names
  recorded in its git history are stored and returned. They are the user's
  own data and never leave the machine.
- **Authors are reported as risk, never as blame.** History analyses keep
  author names as git records them, but findings and reports describe
  concentration risk to the project. No output ranks a person. Decision of
  2026-12-09, taken from the `git-autopsy` skill.
- **Ownership and the write boundary:** Gamio is a single-user local tool
  with no accounts. The only write is `collect`, which adds one run to the
  SQLite file chosen by `--db` or by the default path. Every other command
  opens that file read-only and rejects any other kind of statement with an
  error saying the statement is not read-only. Breaking this rule is the most
  severe kind of defect.
- **No code execution from data:** `lib/gamio/domain/`, `lib/gamio/query/`,
  `lib/gamio/analysis/` and `lib/gamio/render/` contain no `Code.eval_string`,
  `System.cmd` or `Mix.Shell.cmd` call (acceptance criterion AC-5).
- **Secrets:** Gamio reads no credentials and needs no environment variable.
  The repository contains no secret.
- **Rate limiting and network:** none. Gamio opens no network port and makes
  no network call; `mix deps.get` is the only network use, made by Mix.
- **External programs:** none today. Feature 006 (git history) is the first
  feature that may need one. Its plan decides how git is read, and any call
  must pass arguments as a list, never through a shell string.
