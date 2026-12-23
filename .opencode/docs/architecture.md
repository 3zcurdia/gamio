# Gamio — Architecture

Shared context for every agent working on this project. It describes the system
as it exists today, the few parts not built yet, and the rules every
plan and every change must follow. When this file and the code disagree, the
code wins and this file is fixed in the same change.

- Docs root: `.opencode/docs/`. Each feature has a product doc in
  `.opencode/docs/features/NNN-name.md` and a build doc in
  `.opencode/docs/builds/NNN-name.md` (same number and name).
- Facts contract: `.opencode/docs/facts-format.md` — the facts file format and
  the extractor protocol that every language extractor follows (decision
  D-13).
- Specification: this file plus the feature documents. `AUDIT.md`, the audit
  of archeometer that seeded the project, was used once to initialise these
  documents and is no longer in the repository (decision D-11). Its IDs
  (findings `F-…`, ideas `K-…`, criteria `AC-…`, sections) stay in the
  documents as historical labels; each citation must state the requirement
  itself, so nothing depends on reading `AUDIT.md`.
- Last reconciled: 2026-12-23, after closing the audit's timeout, compile-time-chain,
  flag-order, output-bound and corrupt-store gaps (section 9 keeps the rest).
  Section 9 lists the known gaps between the two.

---

## 1. Product

Gamio is a software archaeology tool, built for Elixir projects first and
open to other languages: a local command-line program (an Elixir escript)
that an AI coding agent points at a project's directory. The project does not
depend on Gamio. One command, `gamio collect`, runs a language extractor that
writes the project's facts to a facts file, then stores that file and the
project's git history in a SQLite store; every collection is a new snapshot
that overwrites nothing.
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
| Facts file reader, facts store and runs (`ingest`, `collect`, `runs`) | built |
| Elixir extractor (source, BEAM, app and cross-reference phases) | built |
| Read-only exploration commands (`describe`, `query`, `find`, `module`, `graph`) and `gamio help` | built |
| Cross-references and coupling analyses (`analyze`) | built |
| Importers, `report` and `diff` | built |
| Git history collection and analyses | built |

A row flips to `built` in the same change that builds it, never before.

**Decisions that supersede `AUDIT.md`.** Where `AUDIT.md` and this file
disagree, this file wins.

| # | Decision | Date | What it supersedes |
| --- | --- | --- | --- |
| D-1 | The package is named Gamio, the namespace is `Gamio`, the command is `gamio`. | 2026-12-09 | The working name `archeo` / `Archeo` in `AUDIT.md` section 6 and question Q-1 |
| D-2 | There is no MCP server. The command-line interface is the only interface, and acceptance criterion AC-7 is retired. | 2026-12-09 | `AUDIT.md` section 6.1 (`interface/mcp/`), section 6.3 ("MCP resources"), section 6.6 (AC-7) and question Q-5 |
| D-3 | Git history is collected and analysed in v0.1, with the five signals of the `git-autopsy` skill. | 2026-12-09 | `AUDIT.md` section 6.2 (no history tables) and section 6.5 (no history analyses) |
| D-4 | **Superseded by D-15.** Supported Elixir is `~> 1.17`, and CI runs one row per minor from 1.17 to the newest stable release. | 2026-12-09 | `AUDIT.md` finding F-601 and question Q-3 ("the latest two minors"), and the pin `~> 1.20` currently in `mix.exs` |
| D-5 | JSON is encoded with the `jason` package, not with Elixir's built-in `JSON` module, which exists only from Elixir 1.18. | 2026-12-09 | `AUDIT.md` finding F-602 ("standard library only") |
| D-6 | `describe` ships with the read-only commands (feature 003), not with the scaffold. | 2026-12-09 | `AUDIT.md` section 8, phase P0 |
| D-7 | Mix tasks are not built in v0.1. The command line is the only interface. (D-10 superseded it; D-12 restores it.) | 2026-12-09 | `AUDIT.md` section 6.1 (`interface/mix_tasks/`) and the last row of its section 7 |
| D-8 | Failures are plain strings: `Gamio.API.run/3` returns `{:error, String.t()}` and the envelope's `error` field holds that message. There is no `Gamio.Error` module, no error codes and no hint/details structure. | 2026-12-10 | `AUDIT.md` section 6.4 (the error-code list) and feature 000's §2.2/§2.4 (the `Gamio.Error` struct), both superseded before any command shipped |
| D-9 | The wire output is a minimal map: `%{"ok" => true, "data" => ...}` or `%{"ok" => false, "error" => ...}` — nothing else. There is no `Gamio.Envelope` and no `Gamio.Render.JSON`; the command line encodes the result map with `Jason.encode!/1` itself. | 2026-12-10 | `AUDIT.md` section 5 principle 2 (the versioned envelope with `schema_version` and `page`), feature 000's §2.2/§2.4 (the `Gamio.Envelope` struct and `Gamio.Render.JSON`), and the envelope wording of D-8 |
| D-10 | **Superseded by D-12.** There is no escript. Gamio runs as the Mix task `mix gamio COMMAND` inside the analysed project, which adds `{:gamio, only: :dev, runtime: false}` to its `mix.exs`, the way archeometer was installed. An escript would have to extract exqlite's native library from `priv/` with `:escript.extract/2` (see `mix help escript.build`), and Mix tasks give collectors the target's own Mix project. Collectors run in the target's Mix VM, so they use public Mix APIs (`Mix.Project.config/0`, `Mix.Project.deps_paths/0`, `Mix.Project.apps_paths/0`, `mix compile --tracer`) directly. | 2026-12-10 | D-7; design rule 8 as first written ("nothing requires adding Gamio to the analysed project"); `AUDIT.md` criterion AC-1 ("without Gamio in its `mix.exs`"); the escript of feature 000 |
| D-11 | `AUDIT.md` is removed from the repository. It was input for initialising the docs only. A feature that needs one of its requirements restates it in its own document. | 2026-12-10 | The "Specification source" line of this file |
| D-12 | Gamio is a standalone Elixir CLI: the escript `gamio`, published on hex.pm and installed with `mix escript.install hex gamio`. It runs outside the analysed project, which never lists Gamio in its `mix.exs`. The escript ships exqlite's `priv` (`include_priv_for: [:exqlite]`) and, before the store is first opened, extracts exqlite to a versioned directory under `:filename.basedir(:user_cache, "gamio")` and points the code path there with `:code.replace_path/2`. A spike on 2026-12-10 proved it: loading the NIF from inside the escript fails (`errno=20`), and the extraction makes `select ?` with a bound value work. | 2026-12-10 | D-10 (Mix task as dev dependency); it restores design rule 8's "no dependency" intent and criterion AC-1 |
| D-13 | The core is language-neutral. Facts enter the store only through a facts file (JSON Lines, versioned) written by a language extractor and described in `facts-format.md`. Elixir is the first and only language built in v0.1; another language is added as an external executable `gamio-extract-<language>` on `PATH`. Go is the second reference language: every schema change is checked against Elixir and Go, but no Go extractor is built in v0.1. The store's tables use neutral names (groups, units, symbols, edges); language-specific facts are data (kinds, `attributes`), never columns. | 2026-12-10 | The Elixir-named tables (`apps`, `modules`, `functions`, `app_edges`) and the collectors under `lib/gamio/collect/` that ran in Gamio's own VM |
| D-14 | The Elixir extractor is plain Elixir source under `priv/extractors/elixir/`, embedded in Gamio at compile time. `collect` writes it to a temporary directory and runs it in the target with `mix run --no-start`, so the target's own Elixir compiles it and it sees the target's Mix project through public APIs. It uses no dependency and supports targets on Elixir 1.18 or newer (D-15). | 2026-12-10 | The tracer and Mix-API questions of features 002 and 004, which assumed Gamio's VM was the target's |
| D-15 | Supported Elixir is `~> 1.18`, for Gamio and for the targets the Elixir extractor runs in. CI runs one row per minor from 1.18 to the newest stable release (1.18.6, 1.19.7, 1.20.5). No function or option newer than Elixir 1.18 may be used. Gamio itself keeps Jason (D-5). The Elixir extractor encodes the facts file with Elixir's built-in `JSON` module, which every supported target now has; it stays dependency-free (D-14). `JSON.encode!/1` writes the same bytes for the same map, so facts files stay deterministic for one toolchain, and goldens are compared after decoding. | 2026-12-22 | D-4 (`~> 1.17` and the 1.17.3 CI row, removed from CI in commit `07b46ad`) |
| D-16 | Output is written for agents first. (1) JSON is always the default; text (`md`, `table`) is printed only when the caller passes an explicit `--format`, and errors are always the JSON document. There is no terminal detection. (2) `gamio help`, `gamio --help` and `gamio <command> --help` list every command with its options, defined once in `Gamio.API.commands/0`. (3) Output is bounded: lists that can grow with the project carry a cap plus a `total` (or `*_total`) and a `truncated` flag. (4) Every string from outside Gamio (SQLite values, git output, extractor output) passes `String.replace_invalid/1` before it enters a result, so encoding never fails. (5) Error messages are never truncated: an extractor's captured output is kept whole. | 2026-12-22 | Section 6's "`json` (the default when stdout is not a terminal)", the 2000-character cut in `Gamio.Extract.Runner`, and `graph --format mermaid` (now the flag `--mermaid`) |
| D-17 | Gamio writes picture files on request. `graph --image FILE` and `report --images DIR` write `svg`, `png` or `dot`. The renderer `Gamio.Render.Dot` stays a pure text encoder; the adapter `Gamio.Image.Graphviz` (port `Gamio.Ports.Image`) runs the Graphviz program `dot` through `Gamio.Exec`. Graphviz is optional: only `svg` and `png` need it, and a missing program is a plain error. Stdout still holds the one JSON document, or the Markdown of `--format md`. | 2026-12-23 | "There is no HTML and no image output" and "No Graphviz binary is ever run" |
| D-18 | Test code is recorded and left out by default. An extractor marks a unit of test code with the attribute `test: true`; `analyze`, `graph`, `report` and `diff` ignore those units unless the caller passes `--include-tests` or names the unit in a `unit:` or `units:` scope. The Elixir `tests` phase reads source only and records no references from tests. | 2026-12-23 | Nothing; `.exs` files were not read before |

### 1.1 Monetization

- **Model and price:** none. Gamio is free and open source under the MIT
  license. The package version is 0.2.0 (`mix.exs`); it is not yet
  published on hex.pm and is installed from source (see `README.md`).
- **Conversion event:** none. No feature doc will add one.
- **Payment provider:** none. No feature doc will add one.
- **Free boundary:** there is no paid tier. Everything Gamio does is free.

---

## 2. Stack

- Elixir, pinned with `elixir: "~> 1.18"` in `mix.exs` (decision D-15). Change
  the pin and this line together or neither.
- Toolchain used for this revision: Elixir 1.20.3 on Erlang/OTP 29, with Hex
  2.3.2. Version pinning exists only in `mix.exs`; the repository has no
  `.tool-versions` file.
- No framework. Gamio is a library plus the escript `gamio` (decision
  D-12). It uses no web framework and no Ecto.
- Languages: Elixir is built in (decision D-14); other languages plug in as
  external extractors that write the facts file (decision D-13). Running the
  Elixir extractor needs the target's own `mix` on `PATH`.
- Database: one SQLite file holding facts about the
  analysed project, reached only through the `exqlite` package inside
  `lib/gamio/store/sqlite/` (feature 001). Gamio keeps no data of its own,
  apart from the extracted exqlite library in the user cache directory
  (decision D-12).
- Interface: the command line only. Agents read the JSON document on stdout;
  people read Markdown, Mermaid text and, on request, picture files
  (decision D-17). There is no HTML output.
- JSON: the `jason` package, installed (decision D-5).
- Authentication, background work, caching and file storage: none. No
  accounts, no jobs, no hosted storage, no network calls.
- Testing: ExUnit through `mix test`. Tests live in `test/gamio/`,
  `test/support/` and `test/credo/`; section 7 has the contract. This file
  gives no test count, because every change makes one stale.
- Lint and formatting: `mix format` with `.formatter.exs`, working today.
  `mix credo --strict` is wired up by feature 000 with Credo's default
  configuration plus one custom check: `Gamio.Credo.LayerRules` in
  `credo/checks/layer_rules.ex`, outside `lib/` because Credo is a dev/test
  dependency, loaded through `requires` in `.credo.exs`. It enforces the
  purity rules of design rule 6 and the domain-layer ban on `Mix`,
  `Exqlite` and `File` (feature 005).
- Deploy target: nothing hosted. Version 0.2.0 is not yet published; when
  released it will be published on hex.pm and
  installed as an escript with `mix escript.install hex gamio`, which builds
  it on the user's machine, so exqlite's native library matches that
  machine (decision D-12). From a clone: `mix escript.install` in the
  repository. Running it needs Erlang/OTP on the machine.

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

This list is authoritative. Every build doc copies its commands, its step
validations and its final validation from here, and `implement-feature` runs
them as written, so every line must be copy-pasteable on a clean checkout of
this machine.

Which commands work today, and which feature wires up the rest:

| Command | Works on 2026-12-09 | Wired up by |
| --- | --- | --- |
| `mix deps.get` | Yes: fetches the four dependencies and writes `mix.lock` | Feature 000 |
| `mix compile --warnings-as-errors` | Yes | Already present |
| `mix format --check-formatted` | Yes, and the project is formatted | Already present |
| `mix credo --strict` | Yes | Feature 000 |
| `mix test` | Yes | Already present |
| `mix escript.build` | Yes: writes the `gamio` escript | Feature 000 |
| `mix docs` | Yes | Feature 000 |

CI also runs the built escript to prove it prints one JSON document and
exits with status 1 on an unknown command, and that it opens the store
through the extracted exqlite library.

Notes on the commands:

- `mix compile --warnings-as-errors --force` recompiles everything;
  `AGENTS.md` names it the preferred compile check.
- `mix test test/gamio/api_test.exs:9` runs a single test by file and line.
- Every command must pass on each CI row (Elixir 1.18.6, 1.19.7 and 1.20.5), except the format check, which runs on the newest row only because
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

### Domain (built by features 001 to 006)

Names come from `AUDIT.md` section 6 with the `Gamio` prefix. A plan that adds
a concept updates this list.

Domain (pure functions over data, no input or output):

- `Gamio.Context` — the explicit context threaded through every call, holding
  the database path resolved once at the interface edge. It is never read from
  application environment or `Mix.env()`. File: `lib/gamio/context.ex`. It
  also carries the port implementations (`store`, `git`) wired by
  `Gamio.API`.
- `Gamio.Commands.Collect`, `Gamio.Commands.Ingest`, `Gamio.Commands.Runs`,
  `Gamio.Commands.Describe`, `Gamio.Commands.Query`, `Gamio.Commands.Find`,
  `Gamio.Commands.Module`, `Gamio.Commands.Graph`, `Gamio.Commands.Analyze` — one module per command,
  under `lib/gamio/commands/`; `Gamio.Commands.Options` validates their
  options and `Gamio.Commands.Read` holds the read commands' shared
  context, run selection and numeric option helpers. `Gamio.API.commands/0`
  is the one list of commands and options that `gamio help` prints.
- `Gamio.Query.Guard`, `Gamio.Query.Schema`, `Gamio.Query.Params` and
  `Gamio.Query.Builder` — pure query helpers under `lib/gamio/query/`:
  the read-only statement check, the static table and find-entity
  metadata, `--params` decoding, and structured find SQL (feature 003).
- `Finding` — what an analysis returns: `id`, `severity`, `title`, `subject`,
  `metrics` (a map), `evidence` (a list of `%{file, line}`) and `rationale`.
- `Run` — one collection: a new numbered snapshot with start and finish
  times, git SHA, tool and toolchain versions, and the status of each phase.
  A finished run is never modified.
- `Gamio.DSM` — DSM triangularization: it orders a dependency matrix and
  returns its cyclic groups. File: `lib/gamio/domain/dsm.ex` (feature 004).
- `Gamio.Centrality` — degree centrality over a graph, used to rank hub
  modules. File: `lib/gamio/domain/centrality.ex` (feature 004).
- `Gamio.Matrix` — the dependency matrix of a graph over `Gamio.DSM`: names
  with dependencies first, reference counts, cycles and a cap. File:
  `lib/gamio/domain/matrix.ex`.
- `Gamio.GroupGraph` — the graph between groups: declared edges joined with
  the number of references between their units. File:
  `lib/gamio/domain/group_graph.ex`.
- `Gamio.Selection` — leaves test units out of a snapshot and resolves a
  scope (a namespace or `group:NAME`). File: `lib/gamio/domain/selection.ex`.
- `Gamio.Report` — composes a report document from data: the graph between
  the project's own groups, a collapsed dependency graph of dependency edge
  kinds capped at 100 nodes, its matrix capped at 50 names, the
  optional association graph and the sections the `report` command
  computed. `Gamio.Diff` — compares two run snapshots and their cycle
  groups. Neither calls an analysis. Files: `lib/gamio/domain/report.ex`
  and `lib/gamio/domain/diff.ex` (feature 005).
- Unit, Symbol, Edge, Group, Graph and Metrics — the remaining domain
  concepts, named after the facts file (decision D-13): a unit is an Elixir
  module or a Go package, a symbol a function or a type. Files under
  `lib/gamio/domain/`, named by the plan of feature 001 or 004.

Ports (behaviours only, under `lib/gamio/ports/`). The boundary to
extractors is a file format, not a behaviour (decision D-13):

- `Gamio.Ports.FactStore` — implemented by the SQLite store: writes runs and serves the read-only exploration reads (run resolution, describe data, run-scoped queries, module dossiers, graph views with collapsed edges and analysis data snapshots).
- `Gamio.Ports.Git` — implemented by `Gamio.Git.CLI`, which runs the `git` program
  with argument lists and an explicit working directory. Feature 001 reads
  HEAD and checks cleanliness with a 10-second timeout; feature 006 reads
  commits, touched files, tracked files and the shallow flag with a
  120-second timeout, stdout only, paths relative to the root and invalid
  UTF-8 replaced by U+FFFD. The clean check and every history read ignore
  the `.gamio` directory (pathspec `-- . ":(exclude).gamio"`). File:
  `lib/gamio/ports/git.ex`.
- `Gamio.Ports.Image` — implemented by `Gamio.Image.Graphviz`, which writes
  DOT text or runs `dot` with a 60-second timeout in a temporary directory
  (decision D-17). File: `lib/gamio/ports/image.ex`.
- `Gamio.Renderer` — implemented by `Gamio.Render.Mermaid`,
  `Gamio.Render.Markdown`, `Gamio.Render.Dot`, `Gamio.Render.MatrixText` and `Gamio.Render.Table`, each returning text
  from data. File: `lib/gamio/ports/renderer.ex` (feature 005). The JSON
  output is not a renderer: the command line encodes with `Jason`
  directly (decision D-9).
- `Gamio.Analysis` — the behaviour every catalog analysis implements:
  `id/0`, `describe/0`, `languages/0` (a list of language ids, or `["*"]`
  for every language) and `run/2`. File under `lib/gamio/analysis/`
  (feature 004).
- `Gamio.Analysis.Finding` and `Gamio.Analysis.Params` — pure helpers under
  `lib/gamio/analysis/`: the finding builder with required fields and sorted
  evidence, and analysis parameter decoding, validation and namespace scope
  matching (feature 004).
- `Gamio.Analysis.History` — shared pure history rules under
  `lib/gamio/analysis/history.ex`: window resolution anchored at the newest
  commit, path matching, the noise rule, live-file filtering, churn and
  bug-fix counts, firefighting commits, author shares, squash-merge hint and
  the shared read-first finding. The five history analyses
  `Gamio.Analysis.HistoryChurnHotspots`, `HistoryBusFactor`,
  `HistoryBugClusters`, `HistoryMomentum` and `HistoryFirefighting` live
  under `lib/gamio/analysis/` and implement `Gamio.Analysis` (feature 006).
- `Gamio.Analysis.SizeLargestModules`, `ComplexityHotspots`, `CouplingHubs`,
  `CouplingCycles`, `CouplingCompileTimeChains`, `BoundariesCrossApp`,
  `BoundariesNamespaceLeaks`, `HygieneUndocumentedPublic` and
  `HygieneDeadCandidates` — the nine catalog analyses under
  `lib/gamio/analysis/`, each implementing `Gamio.Analysis` (feature 004).
- `Gamio.Analysis.Catalog` — lists the analyses applicable to a run's
  languages (the nine for an elixir run; entries carry id, question,
  parameters and languages) and fetches one analysis module by id. File:
  `lib/gamio/analysis/catalog.ex` (feature 004).

Facts file (feature 001 reads it, feature 002 writes it):

- `Gamio.Facts` — decodes and validates the lines of a facts file into
  records, following `facts-format.md`. Pure: it takes lines and returns
  `{:ok, records}` or `{:error, message}`; it never reads a file. File:
  `lib/gamio/facts.ex`; `Gamio.Facts.Reader` (`lib/gamio/facts/reader.ex`)
  reads the file from disk.

Facts store (feature 001):

- One SQLite file with a versioned schema. hex.pm's exqlite package is
  reached only inside `lib/gamio/store/sqlite/`, which holds
  `Gamio.Store.SQLite` (the adapter), `Schema` (the migrations), `Writer`
  (the batch writer) and `Reader` (the read-only reader).
- Tables, language-neutral (decision D-13): `meta`, `runs`, `run_sources`
  (one row per ingested facts file: language, extractor, versions),
  `phase_results`, `phase_counts`, `source_toolchains`, `groups`,
  `group_edges`, `units`, `unit_attributes`, `symbols`, `edges`,
  `edge_kinds`, `unresolved`; `coverage` and `issues` (feature 005).
  Every fact row carries `run_id` and its `language`. Units are identified by
  language and name, symbols by unit, name, arity and kind.
- Edge kinds are data, declared by each facts file. The Elixir extractor
  declares `remote_call`, `import`, `alias`, `require`, `struct`, `macro`,
  `behaviour` and `reference`, and the four `ecto_*` association kinds when the ecto phase runs.
  `alias` and the `ecto_*` kinds declare `dependency: false`: an alias only
  shortens a name, and an association is not a code reference. Analyses that
  read dependency kinds, report graphs and diff edge counts leave both out
  unless asked for by name. `reference` is a module named as a value, such as
  a child in a supervisor's list; it is recorded only when no other
  dependency kind links the two modules. Runs collected before 2026-12-23
  store `alias` as a dependency and have no `reference` edges.
- History tables are built by feature 006: `history_runs`, `history_commits`, `history_commit_files` and `history_files`. Git history is language-neutral, so the core collects it itself, not an extractor.

Extractors (contract in `facts-format.md`):

- `Gamio.Extract` — detects the project's languages from marker files
  (`mix.exs`, `go.mod`) and picks the built-in Elixir extractor or an
  external `gamio-extract-<language>` on `PATH`. File:
  `lib/gamio/extract.ex` (feature 001).
- `Gamio.TempDir` — creates every temporary directory, in the extractor
  runner, the Elixir launcher, the native library loader and the test
  sandbox. `File.mkdir/1` refuses an existing directory, so two `gamio`
  programs never share one. A name from `System.unique_integer/1` alone is
  unique only inside one VM. File: `lib/gamio/temp_dir.ex`.
- `Gamio.Extract.Runner` — runs an extractor as an external program with an
  argument list, a working directory and a timeout, and returns the path of
  the facts file or a message with the captured output. File:
  `lib/gamio/extract/runner.ex` (feature 001).
- `Gamio.Extract.BuiltinElixir` — the built-in Elixir extractor's launcher: writes
  the embedded sources to a temporary directory and runs them with
  `mix run --no-start --no-compile` in the target; only the xref phase
  compiles the target (decision D-14). File:
  `lib/gamio/extract/builtin_elixir.ex` (feature 002; not named `Elixir`, because an alias `Elixir` would shadow the root namespace).
- `priv/extractors/elixir/` — the Elixir extractor itself, run inside the
  target, not inside Gamio: its source, BEAM and group phases (feature 002),
  its cross-reference phase with the compiler tracer (feature 004) and its
  importers (feature 005). The importers are `coverage.ex`, `credo.ex` and `ecto.ex`, required by `extractor.exs` and listed in the `@files` list of `Gamio.Extract.BuiltinElixir`.
- `Gamio.Interface.NativeLibs` — extracts exqlite from the escript to the
  user cache directory and points the code path at it, before the store is
  first opened (decision D-12). File: `lib/gamio/interface/native_libs.ex`
  (feature 001).

Analysis catalog (`AUDIT.md` section 6.5 plus decision D-3). Each
analysis is a module under `lib/gamio/analysis/` implementing
`Gamio.Analysis`, and is run by name with `gamio analyze <id>`. "Module" in
an id means a unit of any language; `describe` lists only the analyses whose
languages match the run:

| id | Question it answers | Languages | Built by |
| --- | --- | --- | --- |
| `size.largest_modules` | Where is the bulk of the code? | any | 004 |
| `complexity.hotspots` | Which functions are the most complex? | any | 004 |
| `coupling.hubs` | Which modules have the highest in and out degree? | any | 004 |
| `coupling.cycles` | Which modules form cycles, and what layering avoids them? | any (Go forbids package import cycles, so it finds them only between symbols) | 004 |
| `coupling.compile_time_chains` | Which modules cause wide recompilations? | elixir | 004 |
| `boundaries.cross_app` | Which group edges break the allowed layering? | any | 004 |
| `boundaries.namespace_leaks` | Where does outside code call into `Foo.Internal.*`? | elixir (Go's compiler already enforces `internal/`) | 004 |
| `hygiene.undocumented_public` | Which public functions have no documentation or spec? | any | 004 |
| `hygiene.dead_candidates` | Which public functions have no inbound reference? | any | 004 |
| `risk.untested_complexity` | Which code is complex and poorly covered? | elixir | 005 |
| `data.ecto_graph` | How are Ecto schemas associated? | elixir | 005 |
| `history.churn_hotspots` | Which files changed most in the window? | any | 006 |
| `history.bus_factor` | How concentrated is authorship, and what risk does it show? | any | 006 |
| `history.bug_clusters` | Which files collect bug-fix commits and risk overlap? | any | 006 |
| `history.momentum` | How has commit activity changed over time? | any | 006 |
| `history.firefighting` | How many emergency or revert commits appear in the window? | any | 006 |

Renderers (`AUDIT.md` section 6.1):

- `Gamio.Render.Mermaid` (`lib/gamio/render/mermaid.ex`, feature 003),
  `Gamio.Render.Markdown` (`lib/gamio/render/markdown.ex`) and
  `Gamio.Render.Table` (`lib/gamio/render/table.ex`) (feature 005) — text
  encoders only: `Mermaid.graph/1` and `render/1`, `Markdown.render/1`
  and `findings/1`, `Table.render/1`.
- `Gamio.Render.Dot` (`lib/gamio/render/dot.ex`) — `graph/1` and `matrix/1`
  as Graphviz DOT text; `Gamio.Render.MatrixText`
  (`lib/gamio/render/matrix_text.ex`) — the matrix as plain text.
- JSON needs no renderer: the command line encodes with `Jason` directly
  (decision D-9).

Later (no v0.1 feature builds these):

- Treemap SVG renderer (`lib/gamio/render/treemap_svg.ex`).
- Extractors for languages other than Elixir (Go first), as external
  `gamio-extract-<language>` programs (decision D-13).
- HTML and Livebook reports, and a query DSL
  layer above the structured query.

---

## 4. Where code lives

| Kind of code | Location | Rule |
| --- | --- | --- |
| Package entry and application | `lib/gamio.ex`, `lib/gamio/application.ex` | `Gamio` is documentation only; new processes go into the child list of `Gamio.Supervisor`, never into a second supervision tree |
| Output contract and API | `lib/gamio/api.ex`, `lib/gamio/context.ex` | Top-level `Gamio.*` modules that every layer may reference |
| Command use cases | `lib/gamio/commands/` | One module per command: owns its options, store-path rule and orchestration; depends on behaviours, never on concrete adapters; builds `Gamio.Context` |
| Pure domain | `lib/gamio/domain/` | Functions over data only. No file, database or process access, and no reference to `Mix`, `Exqlite` or `File` |
| Ports | `lib/gamio/ports/` | Behaviour definitions only; no implementations |
| Facts file reader | `lib/gamio/facts.ex`, `lib/gamio/facts/reader.ex` | `Gamio.Facts` is pure decoding and validation; `Gamio.Facts.Reader` is the only reader of facts files on disk |
| Extractor launcher | `lib/gamio/extract.ex`, `lib/gamio/extract/` | Detects languages, runs extractors as external programs, returns a facts file path. The only core code that names a language |
| Elixir extractor | `priv/extractors/elixir/` | Plain Elixir run inside the target by `mix run --no-start` (decision D-14). Dependency-free, public Mix APIs only, Elixir `~> 1.18`. Writes the facts file; never touches the store |
| SQLite store | `lib/gamio/store/sqlite/` | The only place that references `Exqlite`. The adapter, the migrations, the batch writer and the read-only reader live here |
| Query guard and builder | `lib/gamio/query/` | Enforces read-only SQL, holds the static table and find-entity metadata, decodes option JSON and builds SQL with parameters from a structured query. No database access of its own |
| Git | `lib/gamio/ports/git.ex` (behaviour), `lib/gamio/git/cli.ex` (adapter) | Runs git with argument lists, an explicit working directory, captured output and a timeout; the only place that runs git; reads HEAD, cleanliness, commits, touched files, tracked files and the shallow flag |
| Temporary directories | `lib/gamio/temp_dir.ex` | `Gamio.TempDir.create/1`: the one way to make a temporary directory, exclusive across programs |
| External programs | `lib/gamio/exec.ex` | `Gamio.Exec.run/4`: how every external program is started (the extractor runner, the built-in Elixir extractor launcher, the git adapter and the picture adapter). Argument list, explicit working directory, captured output made valid UTF-8, and a timeout that kills the program's whole process group (`System.cmd/3` has no timeout, and killing its task leaves the program running) |
| Analyses | `lib/gamio/analysis/` | One module per catalog analysis, implementing `Gamio.Analysis`, plus `Gamio.Analysis.Catalog` listing them. Returns data; never renders, never touches a database or a file |
| Renderers | `lib/gamio/render/` | Text encoders only. No shell command and no file |
| Pictures | `lib/gamio/ports/image.ex` (behaviour), `lib/gamio/image/graphviz.ex` (adapter) | The only place that runs Graphviz and writes picture files (decision D-17) |
| Credo check | `credo/checks/layer_rules.ex` | The one custom Credo check, loaded by `.credo.exs`; never compiled into the package; enforces purity and domain references |
| Command-line interface | `lib/gamio/interface/cli.ex` | The escript's `main/1`: parses arguments, calls `Gamio.API`, prints the JSON document, sets the exit status. No business logic |
| Native library loader | `lib/gamio/interface/native_libs.ex` | Extracts exqlite from the escript to the user cache directory before the store is first opened (decision D-12) |
| Tests | `test/` | Mirrors `lib/`: `lib/gamio/x/y.ex` is tested in `test/gamio/x/y_test.exs` |
| Test helpers | `test/support/` | `Gamio.Test.Sandbox` generates temporary directories and git repositories; tests that change `PATH` are `async: false` |
| Fixture projects | `test/fixtures/` | Projects for tests to analyse, generated by the test run, never committed as binary databases |
| Golden files | `test/golden/` | Expected JSON outputs, compared after decoding |
| Facts file fixtures | `test/fixtures/facts/` | Hand-written facts files that test the reader, the store and the analyses without running any extractor |
| Documentation for agents | `.opencode/docs/` | This tree: `architecture.md`, `facts-format.md`, `feature-template.md` (product doc), `build-template.md` (build doc), `features/`, `builds/` |

The one rule that decides which layer owns a decision: dependencies point
inward. `interface/` calls only `Gamio.API`; `Gamio.API` and the use cases
it orchestrates call domain functions and ports; `store/sqlite/` and
`render/` implement ports, and `extract/` hands the core a facts file. Only
adapters perform input or output. A module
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
5. **Read-only by default.** Only `collect` and `ingest` write, and only a new run. Every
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
8. **Outside the target, except for its own build.** Gamio is never a
   dependency of the analysed project and never edits its files (decision
   D-12). The only code it runs in the target is an extractor. The Elixir
   extractor runs with `mix run --no-start`, which evaluates the target's
   `mix.exs` and config and compiles it, like any build; a phase that
   recompiles (for example with `--tracer`) says so in its `phase` record.
   It uses public APIs only: `Mix.Project.config/0`,
   `Mix.Project.deps_paths/0`, `Mix.Project.apps_paths/0`,
   `Mix.Project.in_project/4`, `mix compile`'s public `--tracer` option,
   `:beam_lib.chunks/2` and `Code.fetch_docs/1`. Private APIs such as
   `Mix.Dep.load_and_cache/0`, `Mix.Dep.in_dependency/3` and
   `Mix.Dep.Loader` are forbidden, even though archeometer used them.
   Source: `AUDIT.md` findings F-402 and F-406, and decisions D-12 and D-14.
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
    2026-12-09. The facts file holds strings only; the Elixir extractor
    parses with `static_atoms_encoder` and turns the atoms OTP's readers
    return into strings before writing, and the core never turns a facts
    value into an atom.
12. **Failures are values.** A function that can fail returns `{:ok, value}`
    or `{:error, reason}`, and callers branch with pattern matching,
    multi-clause functions and `with`, not with `try`/`rescue`. At the
    `Gamio.API` boundary `reason` is a plain string (decision D-8). `raise`
    is kept for programmer errors and bang functions, and its message names
    the input that caused it; no exception module is added for an expected
    failure. Source: the grimoire Elixir rules, adopted 2026-12-10.
13. **Processes for state, not for structure.** A GenServer, Agent or Task
    exists only when the code holds state or needs concurrency. It is started
    under `Gamio.Supervisor` with a supervision strategy chosen on purpose;
    processes are found through `Registry`, and data read by many processes
    lives in ETS. Domain code, analyses and renderers start no process.
    Source: the grimoire Elixir rules, adopted 2026-12-10.
14. **Small, scoped changes.** A change holds only what its feature needs:
    no unrelated refactor or clean-up, though small fixes on the path being
    changed are fine. A pull request stays at or under 300 lines of net new
    code, except for mechanical renames, mass deletions, scaffolding, agent
    Markdown files and code whose size is mostly test branches. A larger
    feature ships in several pull requests. Source: the grimoire development
    rules, adopted 2026-12-10.
15. **A language-neutral core.** Outside `lib/gamio/extract/` and
    `priv/extractors/`, no code knows a language's syntax, files or tools.
    Facts reach the store only through a facts file (`facts-format.md`).
    Language-specific meaning is data — edge, unit and group kinds, and
    `attributes` — and an analysis says which languages it supports. Adding a
    language means writing an extractor (and, if needed, analyses); it never
    adds a column for one language. A schema change is checked against Elixir
    and Go before it lands. Source: decision D-13.
16. **Output is for agents first.** JSON is the default on every command;
    text only with an explicit `--format`. Lists that grow with the project
    are capped and report `total`/`truncated`; strings from outside pass
    `String.replace_invalid/1`; error messages are never cut. Example:
    `graph` answers at most 500 collapsed edges with `"total": 1840,
    "truncated": true`, not 40,000 call sites. Reason: the main reader is an
    agent with a bounded context that parses stdout as JSON. Source:
    decision D-16.

### Elixir specifics that follow from the rules

- Domain modules have zero references to `Mix`, `Exqlite` and `File`
  (acceptance criterion AC-6). The places that may reference them are
  `lib/gamio/extract/` (`File`, `System.cmd`), `lib/gamio/store/sqlite/`
  (`Exqlite`, `File`), `lib/gamio/git/` (`System.cmd`, `File`),
  `lib/gamio/exec.ex` (`Port`, `System.cmd`), `lib/gamio/temp_dir.ex` (`File`), `lib/gamio/facts/reader.ex`
  (`File`) and `lib/gamio/interface/`.
  `Gamio.API` looks the command up in its `@commands` map and passes the port
  adapters; each command resolves its store path and builds `Gamio.Context`
  with `Gamio.Commands.Shared.context/3`. Gamio itself never calls `Mix`
  at runtime: the escript has no Mix project; only the Elixir extractor,
  inside the target, does.
- `System.halt/1` is called only in the escript's `main/1`.
- The Elixir extractor under `priv/extractors/elixir/` is compiled by the
  target's Elixir, not by Gamio's: it must run on Elixir 1.18 to the newest
  release, use no dependency (it encodes with Elixir's built-in `JSON` module,
  decision D-15), and stay inside
  `.formatter.exs`'s inputs. Feature 002 adds that path to the formatter and,
  if Credo needs it, a `.credo.exs`.
- The extractor's own stdout (Mix's compile messages) is captured by
  `Gamio.Extract.Runner`; it never reaches Gamio's stdout, which holds only
  the JSON document.
- Jason is called in exactly seven modules: `Gamio.Facts` decodes
  facts-file lines, `Gamio.Store.SQLite.Writer` encodes the JSON rows of
  `unit_attributes`, `Gamio.Store.SQLite.Reader` decodes those JSON rows
  back into unit attributes, `Gamio.Query.Params` decodes `--params`,
  `Gamio.Query.Builder` decodes `--where`, `--fields` and `--order`,
  `Gamio.Analysis.Params` decodes analysis `--params`, and the interface
  edge encodes the output document (decision D-9). No other module calls
  `Jason`. Do not use Elixir's built-in `JSON` module (decisions D-5 and
  D-15). Test code may decode with `Jason.decode!/1`,
  because golden outputs are compared after decoding (section 7).
- Code must compile without warnings and pass `mix credo --strict` on Elixir
  1.18.6, 1.19.7 and 1.20.5. No function or option introduced after
  Elixir 1.18 may be used (decision D-15).
- Every module has a `@moduledoc`: real text for modules that agents or
  developers call, and `@moduledoc false` for internal ones. Every public
  function has `@doc` and `@spec`.
- Each adapter declares `@behaviour` for its port in `lib/gamio/ports/` and
  marks every callback with `@impl true`, so the compiler checks the
  contract. Interfaces and use cases depend on the behaviour, never on a
  concrete adapter module.
- Prefer the standard library and the installed dependencies (`exqlite`,
  `jason`, `credo`, `ex_doc`). A new dependency is a decision recorded in
  section 1 before it is added to `mix.exs`.
- Code introduces no warning, new or old: `mix compile --warnings-as-errors`
  and `mix credo --strict` stay at zero. Dialyzer and Sobelow are not wired
  up; no rule or plan may depend on them.
- `mix format` with `.formatter.exs` is the only formatter. Its inputs cover
  `config/` although that directory does not exist yet; that is intentional.
- An `iex>` example in a `@doc` runs as a test when a test module calls
  `doctest`. `Gamio.DSM` and `Gamio.Centrality` have examples, and their tests
  call it. A module that adds an example adds the `doctest` line too.
- Values reach SQLite only through `Gamio.Store.SQLite.bind/2`. exqlite raises
  on an integer beyond 64 bits, so the function returns an error first; the
  reader likewise refuses a page with an infinite number. Example:
  `--run 9223372036854775808` answers an `ok: false` document, not a stack
  trace.
- Each run is ingested in one transaction, and foreign keys are enforced
  (`PRAGMA foreign_keys=ON`) — `AUDIT.md` findings F-202 and F-203. Booleans
  are stored as 1/0.

---

## 6. Interface conventions

- **Default output:** one compact JSON document on stdout, written for
  agents: `ok` plus `data` or `error` (decision D-9). JSON is always the
  default, whether or not stdout is a terminal (decision D-16). A command
  that offers text takes an explicit `--format md` or `--format table` and
  then prints only that text; errors stay the JSON document with exit 1.
  `report` answers JSON with the whole Markdown document in
  `data.markdown`, and prints raw Markdown only with `--format md`.
  Source: `AUDIT.md` section 6.1 and finding F-501, changed by D-16.
- **Discovery:** `gamio help` (also `--help` on any command) lists every
  command, its usage and its options, from `Gamio.API.commands/0`. Missing
  and unknown command messages end with `Run gamio help to list the
  commands.`; an unknown option or parameter message names the valid ones.
- **Bounded output:** a list that grows with the project has a cap and
  reports `total` (or `*_total`) and `truncated`; edges are collapsed to
  unique `{from, to, kind}` with a `count`; a finding's `evidence` holds at
  most 20 locations, with `metrics.evidence_total` (decision D-16).
- **Encoding:** strings from outside Gamio pass `String.replace_invalid/1`
  before they enter a result, so the document always encodes. Error
  messages are never truncated.
- **Component library:** not applicable, because there is no graphical
  interface. The command line builds its result map and encodes it with
  `Jason.encode!/1`; it never concatenates JSON text by hand. Text renderers
  under `lib/gamio/render/` arrive with feature 005 (decision D-9).
- **Color and theme:** none. The JSON output carries no terminal escape
  sequences, and Markdown output uses no color. Diagrams are Mermaid code
  blocks and the matrix is a text block, unless the caller asks for picture
  files with `--images` (decision D-17).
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
  scripts. Only a report written with `--images` links pictures.

Command surface (target, from `AUDIT.md` section 6.3). The command-line
command is the only interface:

| Command | Purpose | Key parameters | Returns |
| --- | --- | --- | --- |
| `collect` | Run the extractors for the project's languages, ingest their facts files and the git history into a new run | `root` (default: the current directory), `language` (default: detected), `db` (default: `<root>/.gamio/facts.db`); `phases` (default `source,beam,groups,xref,tests`), `include-deps` (`true` or `false`, default `false`); both apply to elixir only; `coverage` (repeatable, one file per umbrella child) and `credo-json` (file paths) add the coverage and credo phases, and `phases` also accepts `coverage`, `credo` and `ecto` (feature 005) | A run summary, the result of each phase and the history phase status, message and counts |
| `ingest` | Store a facts file written by any extractor as a new run; the root must be a clean git repository and no git history is collected (use `collect` for history analyses) | `file`, `root` (overrides the file's `header.root`), `db` (default: `<cwd>/.gamio/facts.db`) | A run summary |
| `help` | List every command with its usage and options (also `--help` on any command) | none | Commands from `Gamio.API.commands/0` (feature 003) |
| `runs` | List runs and show whether each is stale against the current `git HEAD` | `limit` (default 20), `db` (default: `<cwd>/.gamio/facts.db`) | Runs with a `stale` flag |
| `describe` | The schema, the meaning of columns, the edge kinds declared by the run's facts files and the analyses for its languages | `topic` (optional) | A schema document |
| `query` | Read-only SQL with `?` parameters | `sql`, `params`, `limit` (default 100, at most 1000), `cursor`, `run` | Rows, columns and a `truncated` flag |
| `find` | A structured query without SQL | `entity`, `where`, `fields`, `order`, `limit` (default 100, at most 1000), `cursor`, `run` | Rows |
| `module` | Everything known about one unit (an Elixir module, a Go package) | `name`, `depth` (default 1, at most 3), `language`, `run` | A dossier |
| `graph` | Part of the dependency graph, or the graph between groups | `level` (unit or group), `scope` (all, `unit:`, `units:`, `group:` or `namespace:`), `direction`, `depth` (0 to 5), `edge-kinds`, `language`, `limit` (default 500, at most 5000), `include-tests`, `matrix` and `mermaid` (flags), `image` (file), `run` | Nodes and collapsed edges with `total` and `truncated`; `--mermaid`, `--matrix` (at most 100 names) and `--image` (the path written) add a key each |
| `analyze` | Run one analysis from the catalog | `id`, `params` (JSON object; `limit` among them), `format` (json default; md or table on request), `run` | Findings with evidence (at most 20 per finding, with `metrics.evidence_total`), plus `total` and `truncated`; `md` and `table` print text; `data.ecto_graph` caps its metrics edge list at 100 with `edges_total` and `nodes_total` |
| `report` | Compose analyses into a document | `profile` (overview, boundaries or risk), `scope` (a namespace or `group:NAME`), `format` (json default; md on request), `images` (directory), `image-format`, `include-tests` (flag) | JSON with the Markdown document in `data.markdown` |
| `diff` | Compare two runs | `from`, `to`, `db` | Units added and removed and cycles that appeared or disappeared (each list capped at 100 with its `*_total` and a top-level `truncated`), and metric deltas |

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
- **Coverage of new code:** every new public function or module has tests,
  and the tests of modified code pass. Tests for one function are grouped
  in `describe "name/arity"`. Coverage (the `Total` line of
  `mix test --cover`, 93.64% on 2026-12-23: `main/1` halts the VM and is
  covered by CI's escript step instead) does not go down, except
  in a change that only removes code. Read the `Total` line, not the exit
  status: the command exits 1 below ExUnit's default 90% threshold.
- **Focused runs:** while working, run the tests of the changed files
  (`mix test test/gamio/x/`); before finishing, run the full suite.
- **Test doubles:** hand-written modules that implement the port behaviour.
  No mocking or property-testing library is installed; adding Mox or
  StreamData is a dependency decision (section 5, Elixir specifics).
- **Core without extractors:** the reader, the store, the queries and the
  analyses are tested from hand-written facts files under
  `test/fixtures/facts/`, so no test of the core needs Mix or a target
  project.
- **Extractors:** the Elixir extractor is tested by running it for real
  (`mix run --no-start`) on fixture projects generated by the test run, and
  its output is compared with a golden facts file after decoding, ignoring
  `header.created_at`.
- **The escript:** CI builds it and runs it, so the native-library loader
  (decision D-12) is proven on every CI row once the store exists.
- **External systems:** none. The projects a test analyses are generated
  fixture projects under `test/fixtures/`. No binary database is committed
  as a fixture (`AUDIT.md` finding F-603). Golden outputs are JSON files
  under `test/golden/`, compared after decoding, so that key order in the
  encoded text does not matter.
- **Done means:** the seven commands in section 2 all exit with status 0
  locally, and CI is green on its three rows.

Golden files: `test/golden/cli_unknown_command.json`, `test/golden/help.json`, `test/golden/describe.json`, `test/golden/find.json`, `test/golden/graph.json`, `test/golden/module.json`, `test/golden/query.json`, `test/golden/elixir_single.jsonl`, `test/golden/analyze_coupling_cycles.json` and `test/golden/report_boundaries.md`, compared after decoding (the Markdown golden byte for byte);
the command, store and git tests build temporary repositories and set a
hermetic `PATH` when an extractor must be missing.

---

## 8. Security and data

- **What must never be returned:** nothing is secret. The facts about an analysed
  project (file paths, module and function names) and the author names
  recorded in its git history are stored and returned. They are the user's
  own data and never leave the machine.
- **Authors are reported as risk, never as blame.** History analyses keep author names resolved through git's mailmap, count every non-merge commit including automated authors, and describe concentration risk to the project. No output ranks a person. Decision of
  2026-12-09, taken from the `git-autopsy` skill.
- **Ownership and the write boundary:** Gamio is a single-user local tool
  with no accounts. The only writes are `collect` and `ingest`, which add one run to the
  SQLite file chosen by `--db` or by the default path. Every other command
  opens that file read-only and rejects any other kind of statement with an
  error saying the statement is not read-only. The exploration commands' temporary views live only in the connection's temporary schema and never touch the file. Breaking this rule is the most
  severe kind of defect. A version 1 or version 2 store is upgraded to version 3 only by a write transaction (`collect` or `ingest`); read-only commands reject older versions until then.
- **Running the target's build:** `collect` on an Elixir project runs
  `mix run --no-start` in it (decision D-14), which evaluates its `mix.exs`
  and config and compiles its code, macros included. That is the same trust
  as compiling the project yourself; agents run `collect` only on projects
  the owner would build. Gamio never starts the target's applications and
  never edits its source; the extractor may write `_build`, as any compile
  does, and says so in its `phase` records. The xref phase recompiles the project with the public compiler tracer and records that in its phase message.
- **Writes outside the store:** only the extracted exqlite library in the
  user cache directory (decision D-12), the `.gamio/` directory Gamio
  creates in the analysed project's root (holding the store and a
  self-ignoring `.gitignore`), the temporary directory holding the
  facts files, removed after ingestion, and the picture files a caller names
  with `--image` or `--images` (decision D-17). Pictures written inside the
  analysed repository make it dirty, so `collect` refuses it until they are
  committed or ignored.
- **No code execution from data:** `lib/gamio/domain/`, `lib/gamio/query/`,
  `lib/gamio/analysis/` and `lib/gamio/render/` contain no `Code.eval_string`,
  `System.cmd` or `Mix.Shell.cmd` call (acceptance criterion AC-5).
- **Secrets:** Gamio reads no credentials and needs no environment variable.
  The repository contains no secret.
- **Rate limiting and network:** none. Gamio opens no network port and makes
  no network call; `mix deps.get` is the only network use, made by Mix.
- **External programs:** git (feature 001 reads
  HEAD and checks cleanliness, feature 006 reads history), the target's `mix`
  (the Elixir extractor, feature 002) and external
  `gamio-extract-<language>` programs (decision D-13). Every call passes
  arguments as a list, never through a shell string, sets the working
  directory explicitly and has a timeout.

---

## 9. Known gaps

The rules above are the contract. The code does not meet it in these places,
found by the audit of 2026-12-23. The change that closes a gap removes its row.

| Gap | Where | Rule it breaks |
| --- | --- | --- |
| `module` returns symbols, issues, unresolved references and neighbours without a cap, and no `truncated` flag for its capped edges | `lib/gamio/store/sqlite/reader.ex` | Design rule 16 |
| `collect` names Elixir and calls the extractor modules directly | `lib/gamio/commands/collect.ex` | Design rule 15 and section 4, "Command use cases" |
| `hygiene.dead_candidates` lists behaviour callbacks, which are called through the behaviour | `lib/gamio/analysis/hygiene_dead_candidates.ex` | None; noisy results |
