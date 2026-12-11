# Build: 000 — Project setup

<!--
Historical build record. This feature was planned and built under the old
single-doc format on 2026-12-09, then migrated to the product-doc/build-doc
split on 2026-12-10 to match the current templates. The original executable
detail lived in features/000-project-setup.md §2/§4/§5; this file preserves
that build record in the build-doc shape. Status is tracked in the product
doc only.
-->

**Product doc:** `.opencode/docs/features/000-project-setup.md`
**Planned:** 2026-12-09 at commit 35e8aa5
**Steps:** 13 (executed)

---

## 1. Rules for the executor

Copy this section verbatim into every build doc.

1. Do the steps in §4 in order, one at a time. Do not skip, reorder or merge
   steps.
2. Do exactly what a step says. Do not add files, dependencies, refactors or
   improvements that the step does not name.
3. Change only the files that the step lists under **Files**.
4. When a step has tests, write the tests first.
5. After each step, run its **Validate** command and paste the last lines of
   its output.
6. The step passes only when the output matches **Expect**. Any other result
   is a fail.
7. On a fail, read **If it fails**, fix the code you wrote in this step, and
   validate again. After 3 failed attempts, stop and report.
8. To get a pass, never rename or delete a test, weaken an assertion, edit a
   **Validate** command, or change a name or signature that this doc writes
   out.
9. Stop and report, without guessing, when: an instruction is unclear; an
   instruction conflicts with the code you find; a file, function, column or
   route that the step expects does not exist; a step needs a file or a
   dependency it does not list; a validation fails 3 times; a step asks for a
   human check.
10. A report gives: the step number, the instruction, what you found (file and
    line, or the command output), and the smallest change that would fix it.
    Then wait for the user.
11. Function bodies are the only thing you design. Keep them short, readable
    top to bottom, and in the style of the files in §2.2.

## 2. Context

### 2.1 Goal
Build the Gamio scaffold: dependencies, tooling, CI, the `gamio` escript, and
the output contract so an agent can call `gamio` and get one JSON document
with a reliable exit status.

### 2.2 Read before step 1
- `mix.exs` — existing project definition (name, version, elixir pin, deps).
- `lib/gamio.ex` — existing entry module.
- `lib/gamio/application.ex` — existing OTP application.
- `.formatter.exs` — formatter inputs.
- `test/test_helper.exs` — ExUnit bootstrap.
- `.opencode/docs/architecture.md` — commands, rules, and the output contract.

### 2.3 Commands

| Purpose | Command | Pass |
| --- | --- | --- |
| Run one test file | `mix test {{path}}` | exit 0, all tests in the file pass |
| Run all tests | `mix test` | exit 0, `0 failures` in the summary |
| Lint | `mix credo --strict` | exit 0, no issues |
| Format check | `mix format --check-formatted` | exit 0 |
| Compile | `mix compile --warnings-as-errors` | exit 0 |
| Build escript | `mix escript.build` | exit 0, `./gamio` exists |
| Docs | `mix docs` | exit 0, `doc/index.html` exists |

### 2.4 Conventions
1. **Output contract (D-9).** Every command prints one JSON map: `{"ok": true, "data": ...}` or `{"ok": false, "error": ...}`. Encode with `Jason.encode!/1` at the interface edge only.
2. **Failures are plain strings (D-8).** `Gamio.API.run/3` returns `{:ok, result}` or `{:error, String.t()}`. No error-code module.
3. **No runtime atom creation.** No `String.to_atom/1` or equivalent on any input.
4. **Command-line only.** `System.halt/1` only in `main/1`. No Mix task, no MCP.
5. **Elixir ~> 1.17.** No function or option newer than Elixir 1.17.
6. **Dependencies point inward.** `interface/` calls only `Gamio.API`; domain/ports know no adapter.

## 3. Preconditions
Check these before step 1. If one fails, stop and report. Do not fix it.

| Check | Command | Expect |
| --- | --- | --- |
| Git repo present | `git status --short` | exit 0 (may be non-empty during work) |
| Elixir available | `elixir --version` | prints an Elixir 1.17+ version |
| Mix available | `mix --version` | exit 0 |

## 4. Steps (historical record)

The original doc specified exact files and signatures. This record summarizes
the executed steps; the original detail is preserved in git history and in the
product doc's decisions/deviations.

### Step 1 — Dependencies and project metadata
**Covers:** AC1, AC14
**Files:** `mix.exs`, `.gitignore`
**Do:** Set `elixir: "~> 1.17"`, add `exqlite ~> 0.44`, `jason ~> 1.4`, `credo ~> 1.7` (dev/test), `ex_doc ~> 0.40` (dev), escript `main_module: Gamio.Interface.CLI`, package/docs metadata; append `/gamio` to `.gitignore`.
**Validate:** `mix deps.get`
**Expect:** exit 0 and `mix.lock` exists listing `exqlite`, `jason`, `credo`, `ex_doc`.
**If it fails:** check hex.pm reachability and the Elixir version.

### Step 2 — Output contract (API + CLI)
**Covers:** AC5, AC7, AC8
**Files:** `lib/gamio/api.ex`, `lib/gamio/interface/cli.ex`, `test/gamio/api_test.exs`, `test/gamio/interface/cli_test.exs`, `test/golden/cli_unknown_command.json`
**Do:** Implement `Gamio.API.run/3` returning `{:ok, result}` or `{:error, String.t()}` (fallback for unknown commands). Implement `Gamio.Interface.CLI.main/1` to parse argv, call API, print one JSON map to stdout, and `System.halt(0|1)`. Write tests before code.
**Validate:** `mix test test/gamio/api_test.exs test/gamio/interface/cli_test.exs`
**Expect:** exit 0, named tests pass.
**If it fails:** confirm JSON shape is exactly `ok`/`data` or `ok`/`error` and stdout contains only the JSON line.

### Step 3 — Format, lint, compile
**Covers:** AC2, AC3, AC4
**Files:** (format/lint fixes only as needed)
**Do:** Run formatter; ensure no Credo issues; ensure warning-free compile.
**Validate:** `mix format --check-formatted && mix credo --strict && mix compile --warnings-as-errors`
**Expect:** all exit 0.
**If it fails:** fix the reported file/line; do not weaken checks.

### Step 4 — Escript build and smoke
**Covers:** AC6, AC7, AC8
**Files:** (none; build artifact)
**Do:** Build the escript and run it with an unknown command and with no args.
**Validate:** `mix escript.build && ./gamio __no_such_command__`
**Expect:** exit status 1 and stdout is one JSON document with `"ok":false` and an `"error"` string.
**If it fails:** confirm escript main module and that CLI prints JSON before halting.

### Step 5 — Docs, README, license
**Covers:** AC9, AC12, AC13
**Files:** `README.md`, `LICENSE`, `lib/gamio.ex`
**Do:** Update README to describe the real product and `mix escript.build` install; add MIT license for Luis Ezcurdia (2026); set `Gamio` moduledoc.
**Validate:** `mix docs`
**Expect:** exit 0 and `doc/index.html` exists.
**If it fails:** check `docs` config in `mix.exs`.

### Step 6 — CI
**Covers:** AC10
**Files:** `.github/workflows/ci.yml`
**Do:** Add a GitHub Actions workflow with four Elixir rows (1.17.3, 1.18.6, 1.19.7, 1.20.5) running the authoritative commands; format check on the newest row only.
**Validate:** `grep -n "1.17.3" .github/workflows/ci.yml && grep -n "mix credo --strict" .github/workflows/ci.yml`
**Expect:** both lines print.
**If it fails:** stop and report.

### Step 7 — Final verification and architecture status
**Covers:** AC11
**Files:** `.opencode/docs/architecture.md` (status rows)
**Do:** Run the full command set; confirm only intended files changed; update architecture status rows made true by the scaffold.
**Validate:** `mix test`
**Expect:** exit 0, `0 failures`.
**If it fails:** stop and report.

## 5. Final validation

| # | Command | Expect |
| --- | --- | --- |
| 1 | `mix format --check-formatted` | exit 0 |
| 2 | `mix compile --warnings-as-errors` | exit 0 |
| 3 | `mix credo --strict` | exit 0 |
| 4 | `mix test` | exit 0, 0 failures |
| 5 | `mix escript.build` | exit 0, `./gamio` exists |
| 6 | `./gamio __no_such_command__` | exit 1, stdout is one JSON object with `"ok":false` and `"error"` |
| 7 | `mix docs` | exit 0, `doc/index.html` exists |

Acceptance criteria (as executed):

| AC | Proven by | Command | Expect |
| --- | --- | --- | --- |
| AC1 | deps/lock | `mix deps.get` | exit 0, `mix.lock` lists exqlite/jason/credo/ex_doc |
| AC2 | compile | `mix compile --warnings-as-errors` | exit 0 |
| AC3 | format | `mix format --check-formatted` | exit 0 |
| AC4 | credo | `mix credo --strict` | exit 0 |
| AC5 | tests | `mix test` | exit 0, 0 failures |
| AC6 | escript | `mix escript.build` | exit 0, `./gamio` exists |
| AC7 | unknown command | `./gamio __no_such_command__` | exit 1, JSON `ok:false` with `error` string |
| AC8 | no args | `./gamio` | exit 1, JSON `ok:false` with `error` string |
| AC9 | docs | `mix docs` | exit 0, `doc/index.html` exists |
| AC10 | CI file | `grep` checks in `.github/workflows/ci.yml` | rows 1.17.3/1.18.6/1.19.7/1.20.5 present |
| AC11 | scope | `git status --short` + review | only intended files changed |
| AC12 | license | `grep "Luis Ezcurdia" LICENSE` | line present |
| AC13 | README | `grep "mix escript.build" README.md` | present; no mix.exs dep instruction |
| AC14 | elixir pin | `grep "~> 1.17" mix.exs` | present |
