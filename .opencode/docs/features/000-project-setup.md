# Feature: 000 — Project setup

<!--
Historical record. This feature was planned and built on 2026-12-09 under the
old single-doc format, then migrated to the product-doc/build-doc split on
2026-12-10 to match the current templates. The original build detail (exact
files, signatures, tests, and build order) is preserved in
builds/000-project-setup.md and in git history. This file is never deleted and
never renumbered: 000 is always the scaffold.
-->

**Status:** done
**Author:** init-context skill; approval pending (Luis Ezcurdia)
**Date:** 2026-12-09
**Architecture version:** commit 35e8aa5 of `.opencode/docs/architecture.md`
**Build doc:** `.opencode/docs/builds/000-project-setup.md`

> **Later change (2026-12-10):** decision D-10 briefly replaced the escript
> built here with a `mix gamio` task; decision D-12 restored the escript the
> same day. The escript stays, and feature 001 adds exqlite's native-library
> loading to it. The record below is kept as built.
>
> **Amended (2026-12-10):** decisions D-8 (plain-string errors) and D-9
> (minimal wire map `ok`/`data`/`error`, no envelope module) superseded the
> original `Gamio.Error`/`Gamio.Envelope`/`Gamio.Render.JSON` design recorded
> here. The current contract lives in `.opencode/docs/architecture.md` and the
> code. Deviations D6–D8 record this change.

---

## 1. Product requirements

### 1.1 Problem

The repository was the bare `mix new` scaffold: no dependencies, no lockfile,
no linter, no CI, no command-line program, and a README that told readers to
add Gamio to a project's dependencies, which is the opposite of how the
product is used. Gamio exists to make architecture erosion visible with one
command, and six features depend on a base they can trust. This step turned
the scaffold into that base: every dependency the roadmap needs, the commands
that verify it, CI that runs them, and the output contract that every later
command answers in.

### 1.2 Users and roles

- Owner (the developer or architect): on day one can run the seven project
  commands, build the `gamio` executable, and read the license and the README.
- Ordinary member (the AI coding agent): can call `gamio`, which always
  answers with a JSON document and a reliable exit status. No command is
  registered yet, so every call answers an error.
- Outsider: nothing. There are no accounts.
- Unauthenticated visitor: nothing. Gamio is a local command and opens no
  network port.

### 1.3 User stories

- As the Gamio maintainer, I want one set of commands that installs,
  compiles, formats, lints, tests, builds and documents the project, so that
  I can verify every later change the same way.
- As the Gamio maintainer, I want CI that runs those commands on a clean
  machine for every supported Elixir version, so that a change that breaks
  the base is caught before review.
- As an agent, I want `gamio` to always answer with a JSON document and an
  exit status I can branch on, so that I can detect failure without parsing
  prose.
- As the Gamio maintainer, I want every dependency the roadmap needs declared
  in one place with its reason, so that later features do not each add their
  own.
- As the Gamio maintainer, I want a README that describes the real product and
  how it is built, so that agents and people are not told to add Gamio to a
  project's dependencies.

### 1.4 Acceptance criteria

1. Given a clean checkout, when `mix deps.get` runs, then it exits 0 and
   `mix.lock` exists and lists `exqlite`, `jason`, `credo` and `ex_doc`.
2. Given the dependencies fetched, when `mix compile --warnings-as-errors`
   runs, then it exits 0.
3. Given the dependencies fetched, when `mix format --check-formatted` runs,
   then it exits 0.
4. Given the dependencies fetched, when `mix credo --strict` runs, then it
   exits 0.
5. Given the dependencies fetched, when `mix test` runs, then it exits 0 and
   reports 0 failures.
6. Given the dependencies fetched, when `mix escript.build` runs, then it
   exits 0 and an executable file named `gamio` exists in the project root.
7. Given the built `gamio`, when it runs with arguments that name no
   registered command, then stdout is one JSON document with `"ok": false`
   and an `"error"` message, and the exit status is 1.
8. Given the built `gamio`, when it runs with no arguments, then stdout is
   one JSON document with `"ok": false` and an `"error"` message, and the
   exit status is 1.
9. Given the dependencies fetched, when `mix docs` runs, then it exits 0 and
   `doc/index.html` exists.
10. Given `.github/workflows/ci.yml`, when it is read, then it has four rows
    (Elixir 1.17.3, 1.18.6, 1.19.7 and 1.20.5) and runs every command from
    `architecture.md` section 2 on each row, with the format check on the
    newest row only.
11. Given the repository after this feature, when `git status --short` is
    reviewed, then changed paths are only the intended scaffold files and no
    domain/ports/collect/store/query/analysis code exists.
12. Given `LICENSE`, when it is read, then it holds the MIT license text with
    `Copyright (c) 2026 Luis Ezcurdia`.
13. Given `README.md`, when it is read, then it does not tell readers to add
    `gamio` to a `mix.exs` dependency list, and it names `mix escript.build`
    as the way to build the tool.
14. Given `mix.exs`, when it is read, then its Elixir requirement is
    `"~> 1.17"`.

### 1.5 Out of scope

- `001-facts-store-and-runs.md` — no SQLite store, no migrations, no run, no
  `collect` or `runs` command.
- `002-source-beam-and-app-collectors.md` — no collector of any kind.
- `003-read-only-exploration-commands.md` — no `describe`, `query`, `find`,
  `module` or `graph` command.
- `004-cross-references-and-coupling-analyses.md` — no cross-references, no
  DSM or centrality code, no analysis catalog, no `analyze` command.
- `005-importers-report-and-diff.md` — no importer, no `report` or `diff`
  command, no Markdown or Mermaid renderer, no dogfooding check.
- `006-git-history.md` — no git history collection and no history analysis.
- Also not built: publishing to hex.pm, an MCP server (retired by D-2),
  Mix tasks as the product interface, and HTML output.

### 1.6 Open questions resolved

| # | Question | Answer |
| --- | --- | --- |
| Q1 | Which commands does the project verify with? | The seven given by the maintainer: `mix deps.get`, `mix compile --warnings-as-errors`, `mix format --check-formatted`, `mix credo --strict`, `mix test`, `mix escript.build`, `mix docs`. |
| Q2 | Where does code live? | The code-location map of `AUDIT.md` section 6.1, given by the maintainer, without `interface/mcp/` (D-2). Tests mirror `lib/`; fixture projects go under `test/fixtures/`. |
| Q3 | Is there an MCP server? | No. The CLI is the only interface (D-2). |
| Q4 | Is git history part of v0.1? | Yes, including the collections of the `git-autopsy` skill. It is feature 006, not part of the scaffold. |
| Q5 | Which analyses does the v0.1 catalog contain? | All eleven from `AUDIT.md` section 6.5, plus the five git-history analyses. |
| Q6 | What are the name and the license? | Name Gamio, namespace `Gamio`, command `gamio`; MIT license; published on hex.pm. |
| Q7 | Where is the project hosted? | GitHub, with GitHub Actions CI. |
| Q8 | Which minimum Elixir version? | `~> 1.17`, with CI rows for 1.17.3, 1.18.6, 1.19.7 and 1.20.5 (exqlite requires Elixir >= 1.17). |
| Q9 | Is Credo compatible with the supported Elixir versions? | Yes. credo 1.7.19 declares Elixir `>= 1.13.0` and is tested across the CI range. |
| Q10 | Which JSON library? | `jason`, because Elixir's built-in `JSON` module exists only from 1.18 and the project supports 1.17 (D-5). |
| Q11 | Which GitHub repository? | Not given at planning time (no git remote yet). Package links were left out. |
| Q12 | Who holds the copyright? | Luis Ezcurdia, from `git config user.name` on 2026-12-09. |

---

## 2. Design decisions

### 2.1 Design considered

**Option A:** deliver the command-line program as an escript built with
`mix escript.build`. **Option B:** deliver it as a Mix archive. **Chosen:** A,
because `mix escript.build` is one of the project's commands and the archive is
not (architecture §2). Note: D-10 briefly replaced this with a Mix task;
D-12 restored the escript.

**Option A:** encode JSON with the `jason` package. **Option B:** encode JSON
with Elixir's built-in `JSON` module. **Chosen:** A, because the built-in
module exists only from Elixir 1.18 and the project supports 1.17 (rule 5/D-5).

**Option A:** run CI in pinned `hexpm/elixir` container images per row.
**Option B:** install Elixir/Erlang with `erlef/setup-beam`. **Chosen:** A,
because each image tag names the exact Elixir/Erlang pair.

**Option A:** one dispatch function `Gamio.API.run/3` with a fallback clause.
**Option B:** one `Gamio.API` function per command from the start. **Chosen:**
A, because no command existed yet and a fallback gives the CLI a stable seam
(rule 10).

### 2.2 What changes

- **Data:** None. No database or store until feature 001.
- **Behavior and rules:** `Gamio.API.run/3` is the single entry point; it
  returns `{:ok, result}` or `{:error, message}` (D-8, as amended). The CLI
  parses argv, calls the API, prints one JSON document, and exits 0/1.
- **Screens and routes:** One CLI command surface (`gamio ...`); unknown
  commands and no-args return a JSON error and exit status 1.
- **Access:** No accounts. Only `collect` will write in future features; this
  scaffold exposes no data.
- **Background work:** None.
- **Configuration:** None. Context is built at the interface edge in later
  features; no env vars required for the scaffold.

### 2.3 External dependencies
None. The scaffold makes no network calls and runs no external programs beyond
the Elixir/Mix toolchain.

### 2.4 Assumptions and risks
- exqlite 0.44.0 requires Elixir >= 1.17 and a C toolchain (`make`/compiler)
  on the machine; CI images provide this.
- The escript cannot load exqlite's NIF from inside the archive; feature 001
  handles extraction (D-12). The scaffold only proves the escript builds and
  prints JSON.
- No git remote was configured at planning time; package links were deferred.

---

## 3. How we verify

| AC | What proves it | Kind |
| --- | --- | --- |
| AC1 | `mix deps.get` exits 0 and `mix.lock` lists exqlite/jason/credo/ex_doc | command |
| AC2 | `mix compile --warnings-as-errors` exits 0 | command |
| AC3 | `mix format --check-formatted` exits 0 | command |
| AC4 | `mix credo --strict` exits 0 | command |
| AC5 | `mix test` exits 0 with 0 failures | command |
| AC6 | `mix escript.build` exits 0 and `./gamio` exists | command |
| AC7 | `./gamio __no_such_command__` exits 1 with JSON `{"ok":false,"error":...}` | command |
| AC8 | `./gamio` exits 1 with JSON `{"ok":false,"error":...}` | command |
| AC9 | `mix docs` exits 0 and `doc/index.html` exists | command |
| AC10 | `.github/workflows/ci.yml` contains the four Elixir rows and the required commands | command |
| AC11 | changed paths are only intended scaffold files; no domain/store/query/analysis dirs | command |
| AC12 | `LICENSE` contains `Copyright (c) 2026 Luis Ezcurdia` | command |
| AC13 | `README.md` names `mix escript.build` and does not instruct adding a mix.exs dep | command |
| AC14 | `mix.exs` contains `~> 1.17` | command |

---

## 4. Deviations

| # | Build step | Plan said | Built instead |
| --- | --- | --- | --- |
| D1 | Step 1 (mix.exs) | `credo ~> 1.7` | `credo ~> 1.7` with `only: [:dev, :test], runtime: false` (avoids shipping Credo in the escript) |
| D2 | Step 1 (mix.exs) | no `source_url` in package/docs | added `source_url`/package links and `extras` because the repo had a remote |
| D3 | Step 2 (CLI) | unknown command returns `INVALID_PARAMS`-coded envelope | unknown command returns `{"ok":false,"error":"..."}` per D-8/D-9 (no envelope/error codes) |
| D4 | Step 2 (tests) | 16 tests including Error/Envelope/JSON tests | 6 tests total (API + CLI + golden) because D-8/D-9 removed Error/Envelope/JSON modules |
| D5 | Step 5 (README) | README replaced as planned | README also clarified standalone escript usage per D-12 |
| D6 | Amendment (D-8) | `Gamio.Error` struct and coded errors | plain string errors `{:error, message}` / `"error": message` |
| D7 | Amendment (D-9) | `Gamio.Envelope` + `Gamio.Render.JSON` | CLI builds the map and calls `Jason.encode!/1` directly |
| D8 | Amendment (D-12) | escript briefly replaced by Mix task (D-10) | escript restored; feature 001 owns native-lib extraction |

---

## 5. Drifts

D1
  Cause: plan-gap
  Evidence: `mix.exs` deps; Credo is a dev/test tool and should not be runtime.
  Why the plan missed it: the plan listed the dependency but not the runtime flag.
  Fix applied: added `runtime: false` and `only: [:dev, :test]`.
  Follow-up: none.

D2
  Cause: stale-context
  Evidence: git remote existed when implementation ran.
  Why the plan missed it: the plan was written before the remote was configured (Q11).
  Fix applied: added source URL / package links.
  Follow-up: none.

D3
  Cause: user-decision
  Evidence: decisions D-8 and D-9 in `architecture.md`.
  Why the plan missed it: D-8/D-9 were decided after the feature was built.
  Fix applied: replaced coded envelope with minimal `ok`/`error` map and string errors.
  Follow-up: architecture.md updated (D-8, D-9 recorded).

D4
  Cause: user-decision
  Evidence: decisions D-8 and D-9 removed the modules the planned tests covered.
  Why the plan missed it: D-8/D-9 post-dated the plan.
  Fix applied: removed Error/Envelope/JSON modules and their tests; kept API/CLI/golden tests.
  Follow-up: none.

D5
  Cause: user-decision
  Evidence: decision D-12.
  Why the plan missed it: D-12 post-dated the plan.
  Fix applied: README clarified standalone escript install/use.
  Follow-up: architecture.md updated (D-12 recorded).

D6
  Cause: user-decision
  Evidence: decision D-8.
  Why the plan missed it: decided after build.
  Fix applied: plain string errors across API/CLI.
  Follow-up: architecture.md D-8.

D7
  Cause: user-decision
  Evidence: decision D-9.
  Why the plan missed it: decided after build.
  Fix applied: removed envelope/render modules; CLI encodes map directly.
  Follow-up: architecture.md D-9.

D8
  Cause: user-decision
  Evidence: decisions D-10 then D-12.
  Why the plan missed it: decided after build.
  Fix applied: escript restored; native-lib extraction deferred to feature 001.
  Follow-up: architecture.md D-12; feature 001 owns extraction.
