# Build: 005 — Importers, report and diff

**Product doc:** `.opencode/docs/features/005-importers-report-and-diff.md`
**Planned:** 2026-12-21 at commit e31b4c6; revised 2026-12-22 (shared decisions S1–S13; reconciled with the final 002, 003 and 004 build docs)
**Steps:** 27

---

## 1. Rules for the executor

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
   dependency it does not list; a test this doc writes out contradicts the
   spec it tests; a validation fails 3 times; a step asks for a human check.
10. A report gives: the step number, the instruction, what you found (file and
    line, or the command output), and the smallest change that would fix it.
    Then wait for the user.
11. Function bodies are the only thing you design. Keep them short, readable
    top to bottom, and in the style of the files in §2.2.

## 2. Context

### 2.1 Goal

Give the owner and the agent optional Elixir importers for exported coverage,
Credo JSON and Ecto associations, the two analyses that consume them, the
`report` and `diff` commands (JSON by default, text only on request), the
`analyze` text formats, and a custom Credo check that enforces Gamio's
purity rules. Every new fact stays in the store and every read command stays
read-only.

### 2.2 Read before step 1

- `lib/gamio/facts.ex` — the pure facts reader: record specs, natural keys,
  reference checks, `build/5`, counts map, warning messages.
- `lib/gamio/store/sqlite/schema.ex` — versioned DDL, `statements/0`,
  `version/0`; copy its statement style.
- `lib/gamio/store/sqlite.ex` — `open_write/1`, `open_readonly/1`,
  `classify_version/2`, error helpers `s1`–`s4`.
- `lib/gamio/store/sqlite/writer.ex` — transaction, batched inserts with
  prepared statements, `bool/1`, `bool_or_nil/1`, ordered insert pipeline.
- `lib/gamio/store/sqlite/reader.ex` — read-only query helper, run-scoped
  temporary views, `module_info/4`, `analysis_data/2`.
- `lib/gamio/query/schema.ex` — static table metadata and entity metadata.
- `lib/gamio/commands/collect.ex` — option validation, phase parsing, mixed
  language rule, launcher call, summary counts, warnings list.
- `priv/extractors/elixir/xref.ex` and `priv/extractors/elixir/tracer.ex` —
  nearest extractor phase: edge-kind records, edge records, unresolved
  records, sorting, `:persistent_term`, phase return shape.
- `priv/extractors/elixir/source.ex` — module-forming AST walk and
  `Code.string_to_quoted/2` with `static_atoms_encoder`.
- `priv/extractors/elixir/facts.ex` — `write/3` (one map of record lists;
  a missing key counts as `[]`), `counts/1` (keeps only non-zero numbers),
  sort and dedupe rules, `clean/1` (UTF-8) and `JSON.encode!/1` per record.
- `priv/extractors/elixir/extractor.exs` — `FactsExtractor.Main`: argv
  parsing, the require list, phase order (groups, source, xref, beam) and
  the per-phase `rescue`. 004 Step 2 Do.5 holds its exact content.
- `lib/gamio/extract/builtin_elixir.ex` — `Gamio.Extract.BuiltinElixir`:
  the `@files` list of embedded extractor files, `@default_phases`
  (`source, beam, groups, xref`), the `mix run` argv, timeout and cleanup.
- `lib/gamio/analysis/complexity_hotspots.ex` and
  `lib/gamio/analysis/coupling_cycles.ex` — nearest analyses: `@behaviour
  Gamio.Analysis`, `Params`, `Finding.new/7`, finding shape and order.
- `lib/gamio/analysis/catalog.ex`, `lib/gamio/analysis/params.ex`,
  `lib/gamio/analysis/finding.ex` — catalog entries, parameter helpers,
  seven-field finding builder.
- `lib/gamio/commands/analyze.ex`, `lib/gamio/commands/module.ex`,
  `lib/gamio/commands/read.ex` — command option validation, format check,
  shared context/run helpers.
- `lib/gamio/render/mermaid.ex` — pure text renderer shape.
- `lib/gamio/interface/cli.ex` — JSON printing, exit statuses and the
  value-less flags list.
- `lib/gamio/api.ex` — `Gamio.API.commands/0` (the `gamio help` list) and
  `test/golden/help.json`, both built by feature 003.
- `lib/gamio/analysis/params.ex` — `edge_kinds/3`, `in_scope?/2` and the
  metadata helpers.
- `deps/credo/lib/credo/test/case.ex` — `Credo.Test.Case`:
  `to_source_file/2`, `run_check/2`.
- `test/support/elixir_project.ex` and `test/support/exploration.ex` — fixture
  generators and fact-store seeding helpers.
- `test/support/analysis_data.ex` — shared pure analysis fixture.
- `test/gamio/extract/builtin_elixir_test.exs` (helpers `project/2`,
  `extract/3`, `records_named/2`, `phase_view/1`, `write_extra/3`),
  `test/gamio/commands/collect_test.exs`,
  `test/gamio/store/sqlite/reader_test.exs`,
  `test/gamio/analysis/catalog_test.exs`,
  `test/gamio/commands/module_test.exs`,
  `test/gamio/commands/describe_test.exs` — test style, exact-message
  assertions, golden usage.
- `.opencode/docs/facts-format.md` — sections 1–6: record order, required
  fields, reading rules, extractor protocol and Elixir mappings.

### 2.3 Commands

| Purpose | Command | Pass |
| --- | --- | --- |
| Fetch dependencies | `mix deps.get` | exit 0 |
| Compile with no warnings | `mix compile --warnings-as-errors` | exit 0 |
| Format check | `mix format --check-formatted` | exit 0 |
| Lint | `mix credo --strict` | exit 0, no violations |
| Run all tests | `mix test` | exit 0, 0 failures |
| Run one test file | `mix test test/gamio/facts_test.exs` | exit 0, all tests in the file pass |
| Coverage | `mix test --cover` | read the `Total` line; it does not go below the baseline recorded in §3 |
| Build escript | `mix escript.build` | exit 0, `./gamio` exists |
| Build docs | `mix docs` | exit 0 |

### 2.4 Conventions

1. Dependencies point inward (rule 1): interface calls only `Gamio.API`;
   commands use domain functions and ports; adapters implement ports.
2. Facts in the store, opinions in analyses (rule 2): collectors write
   observations; derived judgements live under `lib/gamio/analysis/`.
3. Append-only runs with natural keys (rule 3): `collect` creates a new run;
   no statement changes or deletes an earlier run's rows; every table has a
   natural primary key; unresolved references are never dropped silently.
4. One JSON document with `ok` (rule 4): every command prints one map with
   `ok` plus `data` or `error`, exit 0 when true and 1 when false. JSON is
   always the default; there is no terminal detection. Text is printed only
   when the caller asks for it: `report --format md` and `analyze --format
   md|table` print the raw text with exit 0. `report` without `--format`
   answers `{"ok":true,"data":{"run_id":N,"profile":"…","markdown":"…"}}`.
   Errors are always the JSON error document with exit 1.
5. Read-only by default (rule 5): only `collect` writes, including the
   version 1 to 2 migration; every read command opens the store read-only
   with `mode: :readonly`; `query` rejects non-SELECT/WITH statements with
   the not-read-only message and binds values as parameters.
6. No code evaluation and no shell in analysis paths (rule 6): no
   `Code.eval_string`, `System.cmd` or `Mix.Shell.cmd` in `lib/gamio/domain/`,
   `lib/gamio/query/`, `lib/gamio/analysis/` or `lib/gamio/render/`; reports
   are composed from data, never evaluated templates. Tell: the custom Credo
   check passes under `mix credo --strict`.
7. Evidence-linked findings (rule 7): every finding carries sorted `{file,
   line}` evidence; a repository-wide finding has `evidence: []` and states
   its evidence in `rationale`.
8. Outside the target except its own build (rule 8): the extractor uses
   public APIs only, has no dependency, and never loads and executes project
   modules for coverage, Credo or Ecto facts; `mix run --no-start
   --no-compile` is the only target invocation.
9. Deterministic facts and findings (rule 9): every record list, finding list
   and report is sorted deterministically; the two-run tests pass on every
   run.
10. One definition per command (rule 10): command options and result shapes
    are defined once behind `Gamio.API`; the CLI only parses, calls and
    prints.
11. Atoms are downcase and defined only in code (rule 11): never
    `String.to_atom/1`, `String.to_existing_atom/1` or `List.to_atom/1` in
    `lib/`, `priv/`, `test/support/`; facts values stay strings or are built
    from atoms with `Atom.to_string/1`. Tell: `grep -rn "to_atom"
    lib priv test/support` prints nothing.
12. Failures are values (rule 12): functions that can fail return `{:ok,
    value}` or `{:error, plain string}`; branch with `with` and pattern
    matching. Two exceptions, and no others: the extractor phase
    `try/rescue` turns an exception into one `failed` phase record; and
    `FactsExtractor.Coverage` wraps `:cover.import/1` in `catch :exit` (Step
    10), because OTP's cover server exits (it does not return `{:error, _}`)
    when the file is not cover data.
13. No processes for structure (rule 13): no GenServer, Agent or Task is
    added in this feature; analyses, renderers, report and diff start no
    process.
14. Small scoped changes (rule 14): no new dependency, no unrelated
    refactor; `mix.exs` is not edited by any step.
15. Language-neutral core (rule 15): Elixir-specific names, ASTs and tools
    live only under `priv/extractors/elixir/` and `lib/gamio/extract/`;
    `lib/gamio/domain/`, `lib/gamio/analysis/` and `lib/gamio/render/` know
    no Elixir syntax; the store tables use neutral columns. Whether an edge
    kind is a code dependency is data (the `dependency` field of
    `edge_kind`, facts-format §2), never a kind name written in the core.
    Coupling analyses, report graphs and diff edge counts use only kinds
    whose `dependency` is true, unless the caller names kinds explicitly.
16. Module and docs standard: every module has `@moduledoc`; every public
    function in `lib/` has `@doc` and `@spec`; extractor files under
    `priv/extractors/elixir/` keep `@moduledoc false` and no `@doc`/`@spec`.
    The custom Credo check lives outside `lib/` (`credo/checks/`), because
    Credo is a dev/test dependency and `lib/` must compile in `prod` for the
    hex escript.
17. Elixir `~> 1.18` compatibility (decision D-4): no function or option
    introduced after Elixir 1.18; the extractor supports targets on Elixir
    1.18 or newer. Gamio uses `jason` (D-5); the extractor, which has no
    dependencies, uses Elixir's built-in `JSON` module (`JSON.encode!/1`,
    `JSON.decode/1`), present since Elixir 1.18.
18. JSON library boundary: this feature adds no `Jason` call in `lib/`.
    `Jason` stays in exactly the seven production modules feature 004
    leaves: `Gamio.Facts`, `Gamio.Store.SQLite.Writer`,
    `Gamio.Store.SQLite.Reader`, `Gamio.Query.Params`,
    `Gamio.Query.Builder`, `Gamio.Analysis.Params` and
    `Gamio.Interface.CLI`. Tell:
    `grep -rln "Jason" lib/gamio --include='*.ex' | sort` prints exactly
    those seven files. The extractor uses Elixir's built-in `JSON`;
    tests may use `Jason.decode!/1` and `Jason.encode!/1`.
19. Stdout boundary: nothing in `lib/` or `priv/extractors/elixir/` calls
    `IO.puts`; the extractor writes only its facts file; the CLI prints the
    single output and calls `System.halt/1` only in `main/1`.
20. Quality gates: `mix compile --warnings-as-errors`, `mix format
    --check-formatted` and `mix credo --strict` stay clean; tests mirror
    `lib/`; coverage `Total` does not go down; no binary database fixture is
    committed; temp dirs come from `Gamio.Test.Sandbox` and are removed in
    `on_exit`.
21. Lessons from feature 001 drifts: do not write `~s(...)` around a string
    that contains `)`; derive expected counts by counting the fixture in the
    same step; a hermetic `PATH` includes git's directory plus `:/bin:/usr/bin`.
22. Records parsed by `Gamio.Facts` have atom keys (`record.unit`,
    `record.symbol`); nested objects inside them (`record.symbol`) keep
    string keys (`symbol["name"]`). Store and snapshot maps have string
    keys.
23. Bounded output (S9): report Mermaid graphs draw collapsed edges (one per
    `{language, from, to, kind}`) and at most 100 nodes, and print
    `Graph truncated: showing N of M units.` when cut. Findings keep feature
    004's evidence cap (20) and `metrics["evidence_total"]`.
24. Strings from outside Gamio that enter facts pass
    `String.replace_invalid/1` (the Credo importer's strings), so
    `Jason.encode!` never raises on them.

### 2.5 Pull requests

Every PR ends on a step whose **Validate** runs the full gate set (`mix
format --check-formatted`, `mix test`, `mix credo --strict`), so each PR is
green on its own. Each holds at most about 300 net new lines of `lib/` and
`priv/` code (tests excluded).

- PR 1 — steps 1–7: coverage and issue facts, store schema version 2 with the
  `dependency` column, writer, reader, query metadata.
- PR 2 — steps 8–10: seven phase records, coverage and Credo importers.
- PR 3 — steps 11–12: Ecto importer and the `collect` options.
- PR 4 — steps 13–17: the two analyses, the catalog, and dependency-only
  default edge kinds.
- PR 5 — steps 18–20: renderer behaviour, Markdown and table renderers.
- PR 6 — steps 21–23: report builder, `report` command, `analyze --format
  md|table`.
- PR 7 — steps 24–27: diff, `gamio help` entries, the custom Credo check,
  architecture.md.

## 3. Preconditions

Check these before step 1. If one fails, stop and report. Do not fix it.

| Check | Command | Expect |
| --- | --- | --- |
| Clean working tree | `git status --short` | empty output |
| Feature 002 done | `grep -n "^\*\*Status:\*\* done" .opencode/docs/features/002-source-beam-and-app-collectors.md` | one line |
| Feature 003 done | `grep -n "^\*\*Status:\*\* done" .opencode/docs/features/003-read-only-exploration-commands.md` | one line |
| Feature 004 done | `grep -n "^\*\*Status:\*\* done" .opencode/docs/features/004-cross-references-and-coupling-analyses.md` | one line |
| Credo config exists | `test -f .credo.exs` | exit 0 |
| Help list exists (feature 003) | `grep -n "def commands" lib/gamio/api.ex && test -f test/golden/help.json` | one line, exit 0 |
| Evidence cap exists (feature 004) | `grep -n "evidence_total" lib/gamio/analysis/finding.ex` | at least one line |
| Extractor state of feature 004 (Steps 8–12 edit it) | `grep -n "def write(path, header, facts)" priv/extractors/elixir/facts.ex && grep -n '@default_phases \["source", "beam", "groups", "xref"\]' lib/gamio/extract/builtin_elixir.ex && grep -n '"xref.ex"' lib/gamio/extract/builtin_elixir.ex priv/extractors/elixir/extractor.exs && grep -n 'defp run_xref' priv/extractors/elixir/extractor.exs && grep -n '@phases \["source", "beam", "groups", "xref"\]' lib/gamio/commands/collect.ex` | every grep prints a line (`"xref.ex"` once in each file) |
| Base tests pass and record coverage | `mix test` then `mix test --cover` | `mix test` exits 0 with 0 failures; write down the `Total` line printed by `mix test --cover` (its exit status is ExUnit's threshold rule) |
| Lint gate exists in CI | `grep -n "mix credo --strict" .github/workflows/ci.yml` | one line in the Lint step |
| Toolchain present | `mix --version && git --version` | both exit 0 and print versions |

## 4. Steps

### Step 1 — Coverage and issue facts records

**Covers:** AC1, AC3, AC4, AC5, AC6, AC13 (facts parsing half)

**Files:**
- edit `lib/gamio/facts.ex`
- create `test/fixtures/facts/imports_v1.jsonl`
- create `test/fixtures/facts/imports_v2.jsonl`
- edit `test/gamio/facts_test.exs`
- edit `test/gamio/commands/ingest_test.exs`
- edit `test/support/exploration.ex`
- edit `test/support/exploration_test.exs`
- edit `test/gamio/commands/collect_test.exs`
- edit `.opencode/docs/facts-format.md`

**Do:**
0. The fixtures below use real Credo categories as `severity`
   (`readability`, `refactor`, `warning`) and declare `ecto_assoc` with
   `"dependency":false`; the `remote_call` kind omits `dependency`, which
   means `true`.
1. Create `test/fixtures/facts/imports_v1.jsonl` with exactly these lines
   (one JSON object per line, final newline):

```jsonl
{"record":"header","schema_version":1,"language":"elixir","extractor":"gamio-extract-elixir","extractor_version":"0.1.0","toolchain":{"elixir":"1.20.3","otp":"29"},"root":"/tmp/gamio-imports-root","created_at":"2026-12-21T10:00:00Z"}
{"record":"phase","name":"beam","status":"ok","message":null,"counts":{"unit":4}}
{"record":"phase","name":"coverage","status":"ok","message":null,"counts":{"coverage":7}}
{"record":"phase","name":"credo","status":"ok","message":null,"counts":{"issue":3}}
{"record":"phase","name":"ecto","status":"ok","message":null,"counts":{"edge_kind":1,"edge":1}}
{"record":"phase","name":"groups","status":"ok","message":null,"counts":{"group":1}}
{"record":"phase","name":"source","status":"ok","message":null,"counts":{"unit":4,"symbol":3}}
{"record":"phase","name":"xref","status":"ok","message":"recompiled the project","counts":{"edge_kind":1,"edge":2,"unresolved":1}}
{"record":"edge_kind","name":"ecto_assoc","compile_time":false,"meaning":"an Ecto association between two schema modules","dependency":false}
{"record":"edge_kind","name":"remote_call","compile_time":false,"meaning":"a call to another function"}
{"record":"group","name":"shop","kind":"otp_app","path":".","external":false}
{"record":"unit","name":"Shop.Accounts","kind":"module","group":"shop","file":"lib/shop/accounts.ex","line":1,"loc":20,"documented":true,"attributes":{}}
{"record":"unit","name":"Shop.Billing","kind":"module","group":"shop","file":"lib/shop/billing.ex","line":1,"loc":12,"documented":false,"attributes":{}}
{"record":"unit","name":"Shop.Comment","kind":"module","group":"shop","file":"lib/shop/comment.ex","line":1,"loc":6,"documented":true,"attributes":{}}
{"record":"unit","name":"Shop.Post","kind":"module","group":"shop","file":"lib/shop/post.ex","line":1,"loc":8,"documented":true,"attributes":{}}
{"record":"symbol","unit":"Shop.Accounts","name":"create_user","arity":1,"kind":"def","public":true,"file":"lib/shop/accounts.ex","line_start":4,"line_end":12,"loc":8,"complexity":8,"documented":true,"specced":true}
{"record":"symbol","unit":"Shop.Accounts","name":"find_user","arity":1,"kind":"def","public":true,"file":"lib/shop/accounts.ex","line_start":14,"line_end":16,"loc":3,"complexity":2,"documented":true,"specced":true}
{"record":"symbol","unit":"Shop.Billing","name":"charge","arity":2,"kind":"def","public":true,"file":"lib/shop/billing.ex","line_start":3,"line_end":10,"loc":7,"complexity":6,"documented":false,"specced":false}
{"record":"edge","kind":"remote_call","from_unit":"Shop.Accounts","from_symbol":{"name":"create_user","arity":1},"to_unit":"Shop.Billing","to_symbol":{"name":"charge","arity":2},"file":"lib/shop/accounts.ex","line":8}
{"record":"edge","kind":"remote_call","from_unit":"Shop.Billing","from_symbol":{"name":"charge","arity":2},"to_unit":"Shop.Accounts","to_symbol":{"name":"create_user","arity":1},"file":"lib/shop/billing.ex","line":5}
{"record":"edge","kind":"ecto_assoc","from_unit":"Shop.Post","from_symbol":null,"to_unit":"Shop.Comment","to_symbol":null,"file":"lib/shop/post.ex","line":6}
{"record":"unresolved","phase":"source","file":"lib/shop/accounts.ex","line":16,"ref":"Shop.Accounts.legacy/0","reason":"function not found"}
{"record":"coverage","unit":"Shop.Accounts","symbol":null,"covered_lines":3,"relevant_lines":10}
{"record":"coverage","unit":"Shop.Accounts","symbol":{"name":"create_user","arity":1,"kind":"def"},"covered_lines":2,"relevant_lines":8}
{"record":"coverage","unit":"Shop.Accounts","symbol":{"name":"find_user","arity":1,"kind":"def"},"covered_lines":2,"relevant_lines":2}
{"record":"coverage","unit":"Shop.Billing","symbol":null,"covered_lines":4,"relevant_lines":8}
{"record":"coverage","unit":"Shop.Billing","symbol":{"name":"charge","arity":2,"kind":"def"},"covered_lines":5,"relevant_lines":8}
{"record":"coverage","unit":"Shop.Comment","symbol":null,"covered_lines":3,"relevant_lines":3}
{"record":"coverage","unit":"Shop.Post","symbol":null,"covered_lines":1,"relevant_lines":5}
{"record":"issue","check":"Credo.Check.Readability.ModuleDoc","severity":"readability","module":"Shop.Billing","file":"lib/shop/billing.ex","line":1,"message":"Modules should have a @moduledoc tag."}
{"record":"issue","check":"Credo.Check.Refactor.CyclomaticComplexity","severity":"refactor","module":"Shop.Accounts","file":"lib/shop/accounts.ex","line":4,"message":"Function is too complex (complexity is 8, max is 7)."}
{"record":"issue","check":"Credo.Check.Warning.IgnoredResult","severity":"warning","module":null,"file":"lib/shop/accounts.ex","line":12,"message":"Expression result is ignored."}
```

2. Create `test/fixtures/facts/imports_v2.jsonl` with exactly these lines:

```jsonl
{"record":"header","schema_version":1,"language":"elixir","extractor":"gamio-extract-elixir","extractor_version":"0.1.0","toolchain":{"elixir":"1.20.3","otp":"29"},"root":"/tmp/gamio-imports-root","created_at":"2026-12-21T11:00:00Z"}
{"record":"phase","name":"beam","status":"ok","message":null,"counts":{"unit":4}}
{"record":"phase","name":"coverage","status":"ok","message":null,"counts":{"coverage":8}}
{"record":"phase","name":"credo","status":"ok","message":null,"counts":{"issue":2}}
{"record":"phase","name":"ecto","status":"ok","message":null,"counts":{"edge_kind":1}}
{"record":"phase","name":"groups","status":"ok","message":null,"counts":{"group":1}}
{"record":"phase","name":"source","status":"ok","message":null,"counts":{"unit":4,"symbol":4}}
{"record":"phase","name":"xref","status":"ok","message":"recompiled the project","counts":{"edge_kind":1,"edge":3}}
{"record":"edge_kind","name":"ecto_assoc","compile_time":false,"meaning":"an Ecto association between two schema modules","dependency":false}
{"record":"edge_kind","name":"remote_call","compile_time":false,"meaning":"a call to another function"}
{"record":"group","name":"shop","kind":"otp_app","path":".","external":false}
{"record":"unit","name":"Shop.Accounts","kind":"module","group":"shop","file":"lib/shop/accounts.ex","line":1,"loc":20,"documented":true,"attributes":{}}
{"record":"unit","name":"Shop.Billing","kind":"module","group":"shop","file":"lib/shop/billing.ex","line":1,"loc":12,"documented":false,"attributes":{}}
{"record":"unit","name":"Shop.Comment","kind":"module","group":"shop","file":"lib/shop/comment.ex","line":1,"loc":6,"documented":true,"attributes":{}}
{"record":"unit","name":"Shop.Inventory","kind":"module","group":"shop","file":"lib/shop/inventory.ex","line":1,"loc":5,"documented":true,"attributes":{}}
{"record":"symbol","unit":"Shop.Accounts","name":"create_user","arity":1,"kind":"def","public":true,"file":"lib/shop/accounts.ex","line_start":4,"line_end":12,"loc":8,"complexity":8,"documented":true,"specced":true}
{"record":"symbol","unit":"Shop.Accounts","name":"find_user","arity":1,"kind":"def","public":true,"file":"lib/shop/accounts.ex","line_start":14,"line_end":16,"loc":3,"complexity":2,"documented":true,"specced":true}
{"record":"symbol","unit":"Shop.Billing","name":"charge","arity":2,"kind":"def","public":true,"file":"lib/shop/billing.ex","line_start":3,"line_end":10,"loc":7,"complexity":6,"documented":false,"specced":false}
{"record":"symbol","unit":"Shop.Inventory","name":"restock","arity":2,"kind":"def","public":true,"file":"lib/shop/inventory.ex","line_start":3,"line_end":5,"loc":3,"complexity":2,"documented":true,"specced":false}
{"record":"edge","kind":"remote_call","from_unit":"Shop.Accounts","from_symbol":{"name":"create_user","arity":1},"to_unit":"Shop.Billing","to_symbol":{"name":"charge","arity":2},"file":"lib/shop/accounts.ex","line":8}
{"record":"edge","kind":"remote_call","from_unit":"Shop.Billing","from_symbol":{"name":"charge","arity":2},"to_unit":"Shop.Inventory","to_symbol":{"name":"restock","arity":2},"file":"lib/shop/billing.ex","line":6}
{"record":"edge","kind":"remote_call","from_unit":"Shop.Inventory","from_symbol":{"name":"restock","arity":2},"to_unit":"Shop.Billing","to_symbol":{"name":"charge","arity":2},"file":"lib/shop/inventory.ex","line":5}
{"record":"coverage","unit":"Shop.Accounts","symbol":null,"covered_lines":4,"relevant_lines":10}
{"record":"coverage","unit":"Shop.Accounts","symbol":{"name":"create_user","arity":1,"kind":"def"},"covered_lines":2,"relevant_lines":8}
{"record":"coverage","unit":"Shop.Accounts","symbol":{"name":"find_user","arity":1,"kind":"def"},"covered_lines":2,"relevant_lines":2}
{"record":"coverage","unit":"Shop.Billing","symbol":null,"covered_lines":4,"relevant_lines":8}
{"record":"coverage","unit":"Shop.Billing","symbol":{"name":"charge","arity":2,"kind":"def"},"covered_lines":5,"relevant_lines":8}
{"record":"coverage","unit":"Shop.Comment","symbol":null,"covered_lines":3,"relevant_lines":3}
{"record":"coverage","unit":"Shop.Inventory","symbol":null,"covered_lines":2,"relevant_lines":5}
{"record":"coverage","unit":"Shop.Inventory","symbol":{"name":"restock","arity":2,"kind":"def"},"covered_lines":2,"relevant_lines":3}
{"record":"issue","check":"Credo.Check.Refactor.CyclomaticComplexity","severity":"refactor","module":"Shop.Accounts","file":"lib/shop/accounts.ex","line":4,"message":"Function is too complex (complexity is 8, max is 7)."}
{"record":"issue","check":"Credo.Check.Warning.IgnoredResult","severity":"warning","module":null,"file":"lib/shop/accounts.ex","line":12,"message":"Expression result is ignored."}
```

3. Extend `Gamio.Facts` exactly as follows:
   1. Add `coverage: [map()], issues: [map()]` to the `file` type and add
      `"coverage"` and `"issue"` at the end of `@record_types` (after
      `"unresolved"`).
   2. Add these record specs to `@record_specs`:
      - `"coverage"`: `{"unit", :unit, :string}`, `{"symbol", :symbol,
        :coverage_symbol_or_null}`, `{"covered_lines", :covered_lines,
        :integer}`, `{"relevant_lines", :relevant_lines, :integer}`.
      - `"issue"`: `{"check", :check, :string}`, `{"severity", :severity,
        :string}`, `{"module", :module, :string_or_null}`, `{"file", :file,
        :string}`, `{"line", :line, :integer}`, `{"message", :message,
        :string}`.
   3. Add `coverage_symbol_or_null: "an object with a string name, an integer
      arity and a string kind, or null"` to `@type_names`. Validate the
      object in `check_value/6` with a new clause for
      `:coverage_symbol_or_null` mirroring `:symbol_object`: null passes; a
      map must have a string `"name"`, an integer `"arity"` and a string
      `"kind"` (each missing or wrong type produces the existing `r6/4`
      message for paths `coverage.symbol.name`, `coverage.symbol.arity` or
      `coverage.symbol.kind`); other keys inside `symbol` are ignored.
   4. In `check_record_references/4` add a `"coverage"` clause requiring
      `unit` to be a defined unit (using `require_reference/6` with type
      `"coverage"`, field `"unit"`, word `"unit"`). `issue` has no reference
      check.
   5. In `natural_key/2` add:
      - `"coverage"` -> `{record.unit, coverage_symbol_key(record.symbol)}`
        where `coverage_symbol_key(nil)` is `nil` and a map is
        `{symbol["name"], symbol["arity"], symbol["kind"]}`);
      - `"issue"` -> `{record.check, record.severity, record.module,
        record.file, record.line, record.message}`.
   6. In `build/5`, add the two new keys to the returned map:
      `coverage: lists["coverage"]` and `issues: lists["issue"]` (the atom
      key for the `"issue"` list is `issues`). Keep the existing explicit
      keys unchanged.
   7. Counts map gains `"coverage"` and `"issue"` entries automatically from
      `@record_types`.
   8. Optional `dependency` on `edge_kind` (facts-format §2 already documents
      it): append `{"dependency", :dependency, :boolean}` to the
      `"edge_kind"` spec, add the module attribute
      `@defaults %{"edge_kind" => %{"dependency" => true}}`, and change
      `validate_record/5` to fill defaults before checking, exactly:

```elixir
  defp validate_record(type, spec, map, number, fields) do
    map = Map.merge(Map.get(@defaults, type, %{}), map)
    check_fields(type, spec, map, number, count_unknown(type, map, spec, fields), %{})
  end
```

      A parsed edge kind is then `%{name: ..., compile_time: ...,
      meaning: ..., dependency: true | false}`.

4. Edit `.opencode/docs/facts-format.md`:
   0. Keep `schema_version` at 1 and the header row unchanged; new record
      types are additive.
   1. Replace the paragraph "Reserved for feature 005 (not part of version 1
      yet): coverage and issue records." with two record sections after the
      unresolved section:
      - heading `### coverage` — a line-coverage observation for one unit or
        one symbol. Natural key: unit and symbol. Table: unit (string),
        symbol (object `{"name": string, "arity": integer, "kind": string}`
        or null for the unit row), covered_lines (integer), relevant_lines
        (integer). The unit field must name a unit record in the same file.
      - heading `### issue` — one imported tool issue. Natural key: check,
        severity, module, file, line, message. Table: check (string),
        severity (string), module (string or null), file (string), line
        (integer), message (string).
   2. Under section 2 record order, state that the record order ends
      "..., unit, symbol, edge, unresolved, coverage, issue".
   3. In section 5 (built-in Elixir extractor), add one sentence:
      "Its optional importer phases are coverage (Erlang .coverdata read with
      OTP :cover), credo (JSON exported by mix credo --format json) and ecto
      (source AST); they declare and write the ecto_assoc edge kind."
   4. In section 6 Elixir edge kinds, append ecto_assoc to the line and add
      the entry `ecto_assoc` with compile_time false, dependency false and
      meaning "an Ecto association between two schema modules" to the
      Elixir mapping notes. Do not add the `dependency` field row to the
      `edge_kind` table: it is already there.
5. Add helper functions to `Gamio.Test.Exploration` (keep existing ones):
   - `@spec imports_facts() :: Gamio.Facts.file()` — read
     `test/fixtures/facts/imports_v1.jsonl`, split on `"\n"`, parse with
     `Gamio.Facts.parse/1`, return the parsed file.
   - `@spec imports_v2_facts() :: Gamio.Facts.file()` — the same for
     `imports_v2.jsonl`.
   - `@spec seed_imports(String.t()) :: :ok` — call
     `Gamio.Store.SQLite.Writer.write_run/3` with attrs `%{root:
     "/tmp/gamio-imports-root", git_sha: "abc123", started_at:
     "2026-12-21T10:00:00Z", finished_at: "2026-12-21T10:00:01Z"}` and
     `[imports_facts()]`; return `:ok` on `{:ok, %{run_id: _}}`.
   - `@spec seed_imports_v2(String.t()) :: :ok` — the same with
     `imports_v2_facts()` and `git_sha: "def456"`.

6. Update existing tests that assert facts counts maps:
   - `test/gamio/facts_test.exs`: every exact `counts` map in the file adds
     `"coverage" => 0, "issue" => 0` (the fixture `valid_v1.jsonl` has no
     new records).
   - `test/gamio/commands/ingest_test.exs`: the exact summary `counts` map
     adds `"coverage" => 0, "issue" => 0`.
   - `test/support/exploration_test.exs`: the exact `parsed.counts` map adds
     `"coverage" => 0, "issue" => 0`.
   - `test/gamio/commands/collect_test.exs`: every exact `counts` equality
     map adds `"coverage" => 0, "issue" => 0`; leave phase counts at their
     current values until Step 8.
7. Add to `test/gamio/facts_test.exs`:
   - `"parse/1 accepts coverage and issue records and counts them"` — parse
     `test/fixtures/facts/imports_v1.jsonl`; assert `length(file.coverage) ==
     7`, `length(file.issues) == 3`, `file.counts["coverage"] == 7`,
     `file.counts["issue"] == 3`; assert the first coverage record equals
     `%{unit: "Shop.Accounts", symbol: nil, covered_lines: 3,
     relevant_lines: 10}` (parsed records have atom keys and no `record`
     key); assert the second coverage record's `symbol` equals
     `%{"name" => "create_user", "arity" => 1, "kind" => "def"}`; assert
     the issue whose `check` is `"Credo.Check.Warning.IgnoredResult"` has
     `module: nil`; assert `Enum.map(file.edge_kinds, &{&1.name,
     &1.dependency}) == [{"ecto_assoc", false}, {"remote_call", true}]`.
   - `"parse/1 rejects duplicate coverage keys, bad coverage symbols and
     dangling coverage units"` — use the fixture header line as line 1 and
     add the bad line as line 2: two identical module rows for
     `Shop.Accounts` give `facts file line 3: duplicate coverage; the first
     is on line 2.`; a coverage row with `"symbol" => %{"name" => "f",
     "arity" => "1", "kind" => "def"}` gives `facts file line 2:
     coverage.symbol.arity must be an integer.`; a coverage row with unit
     `"Nope"` gives `facts file line 2: coverage.unit refers to unit "Nope"
     that the file does not define.`.
   - `"parse/1 rejects duplicate issue keys"` — header line 1 plus two
     identical issue lines give `facts file line 3: duplicate issue; the
     first is on line 2.`.
   - `"parse/1 rejects a non-boolean edge_kind dependency"` — header line 1
     plus `{"record":"edge_kind","name":"k","compile_time":false,"meaning":"m","dependency":"no"}`
     gives `facts file line 2: edge_kind.dependency must be a boolean.`.

**Red check:** before Do.3, the new tests in `facts_test.exs` fail because
coverage and issue records are ignored as unknown types.

**Validate:** `mix test test/gamio/facts_test.exs test/gamio/commands/ingest_test.exs test/support/exploration_test.exs test/gamio/commands/collect_test.exs && grep -n '### coverage' .opencode/docs/facts-format.md && grep -n 'ecto_assoc' .opencode/docs/facts-format.md && mix credo --strict`

**Expect:** exit 0, 0 failures; both greps print their matching lines. Credo's last line reads `found no issues.`

**If it fails:** a coverage symbol type error means `valid?/2` fell through to
the generic clause; add the `:coverage_symbol_or_null` branch. A missing
`"coverage"` or `"issue"` key in the built map means Do.3.6 skipped one of
the two new explicit keys. A warning `ignored ... edge_kind.dependency`
means Do.3.8's spec entry is missing.

### Step 2 — Store schema version 2 and the version 1 migration

**Covers:** AC4 (dependency column), AC18 (store half)

**Files:**
- edit `lib/gamio/store/sqlite/schema.ex`
- edit `lib/gamio/store/sqlite.ex`
- edit `test/gamio/store/sqlite/schema_test.exs`
- edit `test/gamio/store/sqlite/reader_test.exs`

**Do:**
1. In `Gamio.Store.SQLite.Schema`:
   - Set `@version 2`.
   - Append these two DDL statements to `@statements` before the `INSERT INTO
     meta` statement, and change that insert to
     `INSERT INTO meta (key, value) VALUES ('schema_version', '2');`:

```sql
CREATE TABLE coverage (
  run_id         INTEGER NOT NULL,
  language       TEXT NOT NULL,
  unit_name      TEXT NOT NULL,
  symbol_name    TEXT NOT NULL,
  symbol_arity   INTEGER NOT NULL,
  symbol_kind    TEXT NOT NULL,
  covered_lines  INTEGER NOT NULL,
  relevant_lines INTEGER NOT NULL,
  PRIMARY KEY (run_id, language, unit_name, symbol_name, symbol_arity, symbol_kind),
  FOREIGN KEY (run_id, language) REFERENCES run_sources(run_id, language),
  FOREIGN KEY (run_id, language, unit_name) REFERENCES units(run_id, language, name)
);
```

```sql
CREATE TABLE issues (
  run_id     INTEGER NOT NULL,
  language   TEXT NOT NULL,
  check_name TEXT NOT NULL,
  severity   TEXT NOT NULL,
  module     TEXT NOT NULL,
  file       TEXT NOT NULL,
  line       INTEGER NOT NULL,
  message    TEXT NOT NULL,
  PRIMARY KEY (run_id, language, check_name, severity, module, file, line, message),
  FOREIGN KEY (run_id, language) REFERENCES run_sources(run_id, language)
);
```

   - In the existing `CREATE TABLE edge_kinds` statement, add this column
     line directly after the `meaning` line (before `PRIMARY KEY`):
     `dependency   INTEGER NOT NULL DEFAULT 1 CHECK (dependency IN (0, 1)),`
   - Put the two DDL strings above in module attributes named
     `@coverage_ddl` and `@issues_ddl` (feature 006 reuses these names), use
     them inside `@statements`, and add exactly:

```elixir
  @dependency_ddl "ALTER TABLE edge_kinds ADD COLUMN dependency INTEGER NOT NULL DEFAULT 1 CHECK (dependency IN (0, 1));"

  @doc "Returns the statements that upgrade a store from `version` to the current version."
  @spec migration_statements(pos_integer()) :: [String.t()] | :error
  def migration_statements(1) do
    [@coverage_ddl, @issues_ddl, @dependency_ddl, "UPDATE meta SET value = '2' WHERE key = 'schema_version';"]
  end

  def migration_statements(_version), do: :error
```
2. In `Gamio.Store.SQLite`:
   - In `classify_version/2` accept only `{2, ""}` as `:ok`; for `{1, ""}`
     return `{:error, s6(db_path)}`; for `{version, ""}` with `version > 2`
     return the existing `s3(db_path, version)` with message `The store at
     #{path} uses schema version #{version}, newer than this Gamio supports
     (2).`; every other value stays `s2/1`.
   - Add private `s6(path)`: `"The store at #{path} uses schema version 1;
     this Gamio needs schema version 2. Run gamio collect to upgrade."`
   - In `ensure_schema/2`, replace the `classify_tables` call on an existing
     store with `upgrade_or_check/3`: when the stored schema version is `"1"`,
     open a write transaction with `BEGIN IMMEDIATE`, execute every statement
     from `Schema.migration_statements(1)` with
     `Exqlite.Sqlite3.execute/2`, `COMMIT` (on any error execute `ROLLBACK`
     and return `{:error, "Cannot upgrade the store at #{db_path}:
     #{format(reason)}."}`), then return `:ok`; when it is `"2"` return `:ok`;
     when it is another value use the same errors as `classify_tables`
     (`s2` for non-numeric or missing, `s3` for newer). `open_write` keeps
     returning the open connection; `Writer.write_run/3` then starts its own
     transaction for the new run.
3. Update `test/gamio/store/sqlite/schema_test.exs`:
   - `@tables` becomes the 16 names by appending `coverage issues`.
   - Rename the first test to `"open_write creates the schema and records
     schema_version 2"` and assert `meta_value == "2"`.
   - The newer-version test updates meta to `'3'` and expects `The store at
     #{db_path} uses schema version 3, newer than this Gamio supports (2).`.
   - Add `"open_write upgrades a version 1 store to version 2 keeping its
     rows"`: call `SQLite.open_write(db_path)`, then on that connection
     execute `DROP TABLE coverage`, `DROP TABLE issues`, `ALTER TABLE
     edge_kinds DROP COLUMN dependency`, `UPDATE meta SET value = '1' WHERE
     key = 'schema_version'` and `INSERT INTO runs (id, root, git_sha,
     started_at, finished_at) VALUES (1, '/r', 'abc', 't', 't')`, close it;
     call `SQLite.open_write(db_path)`, close it; assert `meta_value ==
     "2"`, `coverage` and `issues` are in `table_names`, `PRAGMA
     table_info(edge_kinds)` lists a column named `dependency`, and `SELECT
     COUNT(*) FROM runs` is `1` with root `'/r'`.
   - Add `"open_readonly rejects a version 1 store with the upgrade
     message"`: create a database with `CREATE TABLE meta (key TEXT NOT NULL
     PRIMARY KEY, value TEXT NOT NULL); INSERT INTO meta VALUES
     ('schema_version', '1');`, call `SQLite.open_readonly(db_path)` and
     expect `{:error, "The store at #{db_path} uses schema version 1; this
     Gamio needs schema version 2. Run gamio collect to upgrade."}`.
4. Update `test/gamio/store/sqlite/reader_test.exs`: the newer-version test
   updates meta to `'3'` and expects the `supports (2)` message; add
   `"analysis_data on a version 1 store returns the upgrade message"` with
   the same minimal meta table and expected message from Do.3.

**Red check:** before Do.1–Do.2, both test files fail on schema version 1 and
missing `coverage`/`issues` tables.

**Validate:** `mix test test/gamio/store/sqlite/schema_test.exs test/gamio/store/sqlite/reader_test.exs && mix credo --strict`

**Expect:** exit 0, 0 failures. Credo's last line reads `found no issues.`

**If it fails:** if `open_write` returns `not a Gamio store` on the v1
fixture, the test fixture missed the `meta` row; if it returns a SQL error
from `ROLLBACK`, run the migration statements inside `ensure_schema` only
when no transaction is open (the writer starts its transaction later).

### Step 3 — Store writer stores coverage and issues

**Covers:** AC1, AC3

**Files:**
- edit `lib/gamio/store/sqlite/writer.ex`
- edit `test/gamio/store/sqlite/writer_test.exs`

**Do:**
1. Add tests to `WriterTest` (reuse its `fresh_db`, `write_db` helpers and
   add the `Exploration` alias if absent):
   - `"write_run stores coverage rows with sentinels for module rows"`:
     write `Exploration.imports_facts()`; query `coverage` ordered by
     `unit_name, symbol_name, symbol_arity, symbol_kind`; expect 7 rows; the
     Shop.Accounts module row has `symbol_name == ""`, `symbol_arity == -1`,
     `symbol_kind == ""`, `covered_lines == 3`, `relevant_lines == 10`; the
     create_user row has `symbol_name == "create_user"`, `symbol_arity == 1`,
     `symbol_kind == "def"`, `covered_lines == 2`, `relevant_lines == 8`.
   - `"write_run stores issues with null modules as empty strings"`: query
     `issues` ordered by `file, line, check_name`; expect 3 rows; the
     `Credo.Check.Warning.IgnoredResult` row has `module == ""`,
     `line == 12`, `severity == "warning"`; the ModuleDoc row has `module ==
     "Shop.Billing"`.
   - `"write_run with coverage and issues leaves earlier runs unchanged"`:
     write `imports_v1`, then `imports_v2`; assert run 1 has 7 coverage and 3
     issue rows and run 2 has 8 coverage and 2 issue rows.
   - `"write_run stores the edge kind dependency flag"`: write
     `Exploration.imports_facts()`; `SELECT name, dependency FROM edge_kinds
     ORDER BY name` returns `[["ecto_assoc", 0], ["remote_call", 1]]`.
2. In `Gamio.Store.SQLite.Writer`:
   - Extend the insert pipeline in `insert_files/3` after `insert_unresolved`
     to call `insert_coverage` then `insert_issues`.
   - `insert_coverage`: SQL `INSERT INTO coverage (run_id, language,
     unit_name, symbol_name, symbol_arity, symbol_kind, covered_lines,
     relevant_lines) VALUES (?, ?, ?, ?, ?, ?, ?, ?)` over
     `file.coverage`: language from `file.header.language`; the unit field
     from `record.unit`; when `record.symbol` is `nil` write `""`, `-1`,
     `""`; otherwise write `record.symbol["name"]`,
     `record.symbol["arity"]`, `record.symbol["kind"]`; then
     `record.covered_lines` and `record.relevant_lines`.
   - `insert_issues`: SQL `INSERT INTO issues (run_id, language, check_name,
     severity, module, file, line, message) VALUES (?, ?, ?, ?, ?, ?, ?, ?)`
     over `file.issues`: language from header; `record.check` as
     `check_name`; `record.severity`; `record.module || ""`; `record.file`;
     `record.line`; `record.message`.
   - `edge_kind_rows/2`: the SQL becomes `INSERT INTO edge_kinds (run_id,
     language, name, compile_time, meaning, dependency) VALUES (?, ?, ?, ?,
     ?, ?)` and each row appends `bool(kind.dependency)`.

**Red check:** before Do.2, the new tests fail because the tables have no
rows (the writer ignores the new lists) and every `dependency` is 1.

**Validate:** `mix test test/gamio/store/sqlite/writer_test.exs && mix credo --strict`

**Expect:** exit 0, 0 failures. Credo's last line reads `found no issues.`

**If it fails:** if a foreign-key error names `coverage`, the unit name or
run source row was passed in the wrong argument order; the columns in Do.2
are exact.

### Step 4 — Store reader: run-scoped query views include coverage and issues

**Covers:** AC13, AC18

**Files:**
- edit `lib/gamio/store/sqlite/reader.ex`
- edit `test/gamio/store/sqlite/reader_test.exs`

**Do:**
1. Add `"coverage"` and `"issues"` to the list of run-scoped tables in
   `Reader.query/6` that receive
   `CREATE TEMP VIEW NAME AS SELECT * FROM main.NAME WHERE run_id = RUN_ID`.
2. Add to `ReaderTest`:
   - `"query reaches run-scoped coverage and issues views"`: seed
     `Exploration.seed_imports(db_path)`; query `SELECT COUNT(*) AS n FROM
     coverage` and expect 7; query `SELECT COUNT(*) AS n FROM issues` and
     expect 3; query `SELECT COUNT(*) AS n FROM main.coverage` and expect 7.
   - `"query on a version 1 store returns the upgrade message"`: minimal v1
     meta file as in Step 2; `Reader.query(db, 1, "SELECT 1", [], 100, 0)`
     returns the version 1 upgrade error before preparing the query.

**Red check:** before Do.1, the scoped queries fail with `no such table:
coverage` / `main.coverage` or the view creation omits the new tables.

**Validate:** `mix test test/gamio/store/sqlite/reader_test.exs && mix credo --strict`

**Expect:** exit 0, 0 failures. Credo's last line reads `found no issues.`

**If it fails:** a `no such table: coverage` inside the temp view statement
means the table list in `Reader.query/6` was edited but the old list remains
somewhere; search the function for the table-name list and update it once.

### Step 5 — Store reader: module dossier coverage and issues

**Covers:** AC13

**Files:**
- edit `lib/gamio/store/sqlite/reader.ex`
- edit `test/gamio/store/sqlite/reader_test.exs`
- edit `test/gamio/commands/module_test.exs`
- edit `test/golden/module.json`

**Do:**
1. In `lib/gamio/store/sqlite/reader.ex` (feature 003's
   `module_info/4`, which takes `%{depth: depth, language: language}` as
   its fourth argument; do not change that signature):
   1. In `read_module/5`, replace the `with` clause line
      `         {:ok, units} <- unit_summaries(conn, run_id) do` with:

```elixir
         {:ok, units} <- unit_summaries(conn, run_id),
         {:ok, coverage} <- unit_coverage(conn, run_id, lang, name),
         {:ok, issues} <- unit_issues(conn, run_id, name, unit["file"]) do
```

   2. In the map that `read_module/5` merges into `edge_lists(rows, name)`,
      add the two keys `"coverage" => coverage,` and `"issues" => issues,`
      directly after `"unit" => unit,`.
   3. Add these private functions directly after `read_module/5`.
      Coverage keys on the unit's language; issues key on the Credo module
      name or the unit's file (an issue with no module still matches its
      file). The coverage map is `nil` when the unit has no coverage row;
      the module row is the row whose `symbol_name` is `""`; when only
      symbol rows exist, the module totals are 0 and 0 (never an invented
      100%). An issue's `module` stored as `""` comes back as `nil`.

```elixir
  defp unit_coverage(conn, run_id, language, name) do
    sql =
      "SELECT symbol_name, symbol_arity, symbol_kind, covered_lines, relevant_lines FROM coverage WHERE run_id = ? AND language = ? AND unit_name = ? ORDER BY symbol_name, symbol_arity, symbol_kind"

    with {:ok, rows} <- read_rows(conn, sql, [run_id, language, name]) do
      {:ok, coverage_map(rows)}
    end
  end

  defp coverage_map([]), do: nil

  defp coverage_map(rows) do
    {module_rows, symbol_rows} = Enum.split_with(rows, fn [symbol | _rest] -> symbol == "" end)

    {covered, relevant} =
      case module_rows do
        [[_symbol, _arity, _kind, covered, relevant]] -> {covered, relevant}
        [] -> {0, 0}
      end

    %{
      "covered_lines" => covered,
      "relevant_lines" => relevant,
      "symbols" => Enum.map(symbol_rows, &coverage_symbol/1)
    }
  end

  defp coverage_symbol([name, arity, kind, covered, relevant]) do
    %{
      "name" => name,
      "arity" => arity,
      "kind" => kind,
      "covered_lines" => covered,
      "relevant_lines" => relevant
    }
  end

  defp unit_issues(conn, run_id, name, file) do
    sql =
      "SELECT language, check_name, severity, module, file, line, message FROM issues WHERE run_id = ? AND (module = ? OR file = ?) ORDER BY file, line, check_name, severity, module, message"

    with {:ok, rows} <- read_rows(conn, sql, [run_id, name, file || ""]) do
      {:ok, Enum.map(rows, &issue_map/1)}
    end
  end

  defp issue_map([language, check, severity, module, file, line, message]) do
    %{
      "language" => language,
      "check" => check,
      "severity" => severity,
      "module" => if(module == "", do: nil, else: module),
      "file" => file,
      "line" => line,
      "message" => message
    }
  end
```

2. Update `ReaderTest` and add tests:
   - Existing `module_info` tests now expect `"issues" == []` and
     `"coverage" == nil` for `Exploration.seed(db_path)` runs.
   - `"module_info adds coverage rows and matching issues from the imports
     fixture"`: seed imports, call `Reader.module_info(db_path, 1,
     "Shop.Accounts", %{depth: 1, language: nil})`; assert `dossier["coverage"] == %{"covered_lines"
     => 3, "relevant_lines" => 10, "symbols" => [%{"name" => "create_user",
     "arity" => 1, "kind" => "def", "covered_lines" => 2, "relevant_lines"
     => 8}, %{"name" => "find_user", "arity" => 1, "kind" => "def",
     "covered_lines" => 2, "relevant_lines" => 2}]}`; assert the issue
     checks equal `["Credo.Check.Refactor.CyclomaticComplexity",
     "Credo.Check.Warning.IgnoredResult"]`; assert the second has
     `"module" => nil`; call `"Shop.Post"` and assert `"issues" == []` and
     coverage module row `%{"covered_lines" => 1, "relevant_lines" => 5,
     "symbols" => []}`.
   - `"module_info returns coverage null for a unit with no coverage row"`:
     seed `Exploration.facts()` where no coverage exists and expect the
     Shop.Accounts dossier has `coverage == nil` and `issues == []`; seed
     `Exploration.seed_minimal(db_path)` and expect `"Solo.Mod"` has
     `coverage == nil` and `issues == []`.
3. Update `Gamio.Commands.ModuleTest`: every exact dossier assertion adds
   `"coverage" => nil` and `"issues" => []` where it asserts the whole data
   map; add test `"module includes coverage and issues from imported data"`:
   seed imports, call `["Shop.Accounts"]` with `{"run" => "1"}`, assert
   `data["coverage"]["covered_lines"] == 3`, `length(data["coverage"]
   ["symbols"]) == 2`, `length(data["issues"]) == 2`.
4. Update `test/golden/module.json`: add `"coverage": null,` and `"issues":
   [],` as keys of the top-level `"data"` object (the comparison is decoded,
   so placement in the object does not matter).

**Red check:** before Do.1, the new reader and command tests fail with
`KeyError` for `"coverage"`/`"issues"` or the map equality misses the keys.

**Validate:** `mix test test/gamio/store/sqlite/reader_test.exs test/gamio/commands/module_test.exs && mix compile --warnings-as-errors && mix format --check-formatted && mix credo --strict`

**Expect:** exit 0, 0 failures. Credo's last line reads `found no issues.`

**If it fails:** a `FunctionClauseError` on `module_info/4` means a test
passed an integer depth: the fourth argument is `%{depth: 1, language: nil}`.
The module column of `issues` is the Credo-derived module; the file
fallback is the unit's file. A coverage map with `None` values means empty-string
sentinels were not converted back.

### Step 6 — Store reader: analysis snapshot carries phases, coverage, issues and unresolved

**Covers:** AC2, AC5, AC6, AC7, AC13, AC14

**Files:**
- edit `lib/gamio/store/sqlite/reader.ex`
- edit `test/gamio/store/sqlite/reader_test.exs`

**Do:**
1. In `Reader.analysis_data/2`, change the edge-kinds query to
   `SELECT language, name, compile_time, meaning, dependency FROM edge_kinds
   WHERE run_id = ? ORDER BY language, name` and add `"dependency" =>
   dependency == 1` to each edge-kind map. Then add four queries to the
   snapshot map:
   - `"phases"`: `SELECT language, name, status FROM phase_results WHERE
     run_id = ? ORDER BY language, name` mapped to `%{"language" =>
     language, "name" => name, "status" => status}`.
   - `"coverage"`: `SELECT language, unit_name, symbol_name, symbol_arity,
     symbol_kind, covered_lines, relevant_lines FROM coverage WHERE run_id =
     ? ORDER BY language, unit_name, symbol_name, symbol_arity, symbol_kind`
     mapped to `%{"language" => ..., "unit" => unit_name, "symbol" =>
     nil_or_%{"name" => ..., "arity" => ..., "kind" => ...}, "covered_lines"
     => ..., "relevant_lines" => ...}` (symbol is nil when `symbol_name ==
     ""`).
   - `"issues"`: `SELECT language, check_name, severity, module, file, line,
     message FROM issues WHERE run_id = ? ORDER BY language, file, line,
     check_name, severity, module, message` mapped to `%{"language" => ...,
     "check" => check_name, "severity" => ..., "module" => nil_or_string,
     "file" => ..., "line" => ..., "message" => ...}` (module `""` maps to
     `nil`).
   - `"unresolved"`: `SELECT language, phase, file, line, ref, reason FROM
     unresolved WHERE run_id = ? ORDER BY language, phase, ref, file, line`
     mapped to the six string-key fields in the same names (`"file"` and
     `"line"` may be null).
   Return the map with all existing keys plus these four.
2. Update `ReaderTest` existing `analysis_data` test: assert every edge-kind
   map has `"dependency" => true`, and assert
   `data["phases"] |> Enum.map(&{&1["name"], &1["status"]}) == [{"beam",
   "skipped"}, {"source", "ok"}]`, `data["coverage"] == []`, `data["issues"]
   == []`, and `length(data["unresolved"]) == 2`.
3. Add tests:
   - `"analysis_data returns phases, coverage, issues and unresolved from
     imports"`: seed imports; call `analysis_data`; assert `length(data
     ["phases"]) == 7`, phase coverage status ok, `length(data["coverage"])
     == 7`, the first coverage map has symbol nil and unit
     `"Shop.Accounts"`, the create_user coverage map has `"symbol" =>
     %{"name" => "create_user", "arity" => 1, "kind" => "def"}`; `length(data
     ["issues"]) == 3`, the first issue sorted by file/line has module
     `"Shop.Accounts"` and check `Credo.Check.Refactor.CyclomaticComplexity`;
     `data["unresolved"] == [%{"language" => "elixir", "phase" =>
     "source", "file" => "lib/shop/accounts.ex", "line" => 16, "ref" =>
     "Shop.Accounts.legacy/0", "reason" => "function not found"}]`;
     `Enum.map(data["edge_kinds"], &{&1["name"], &1["dependency"]}) ==
     [{"ecto_assoc", false}, {"remote_call", true}]`.
   - `"analysis_data reports coverage absent without rows"`: seed
     exploration facts; assert `data["coverage"] == []` and there is no
     phase named `"coverage"` with status `"ok"`; assert `"phases"` holds the
     two fixture phases.

**Red check:** before Do.1, the new assertions fail with `KeyError` on
`"phases"` or `"coverage"`.

**Validate:** `mix test test/gamio/store/sqlite/reader_test.exs && mix credo --strict`

**Expect:** exit 0, 0 failures. Credo's last line reads `found no issues.`

**If it fails:** if `"phases"` lists `"beam"` before `"source"`, the order is
by `language, name` and both are Elixir, so `"beam"` comes first; keep it.
If coverage order places the module row after symbol rows, check the
`ORDER BY` uses `symbol_name` (empty string sorts before letters).

### Step 7 — Query schema metadata for the two new tables and the dependency column

**Covers:** AC13 (describe half)

**Files:**
- edit `lib/gamio/query/schema.ex`
- edit `test/gamio/query/schema_test.exs`
- edit `test/gamio/commands/describe_test.exs`
- edit `test/golden/describe.json`

**Do:**
1. In `Gamio.Query.Schema`, in the `edge_kinds` table tuple append this
   column after `meaning`: `{"dependency", "INTEGER", nil, false, "1 when
   the kind is a code dependency, 0 otherwise (for example an Ecto
   association); coupling analyses, report graphs and diff edge counts use
   only dependency kinds by default."}`. Then append these two table tuples
   after `unresolved` in the table attribute; where the `@moduledoc` says
   `fourteen` (or `14`) tables, change it to `sixteen` (or `16`):
   - `coverage`, meaning `Executable line coverage per unit and per symbol;
     module rows use empty symbol fields.`
     Columns: `{"run_id", "INTEGER", nil, false, "The run the coverage row
     belongs to."}`, `{"language", "TEXT", nil, false, "Language of the
     unit."}`, `{"unit_name", "TEXT", nil, false, "Name of the unit the
     coverage belongs to."}`, `{"symbol_name", "TEXT", nil, false, "Symbol
     name; empty string for the module-level row."}`, `{"symbol_arity",
     "INTEGER", nil, false, "Symbol arity; -1 for the module-level row."}`,
     `{"symbol_kind", "TEXT", nil, false, "Symbol kind; empty string for the
     module-level row."}`, `{"covered_lines", "INTEGER", "lines", false,
     "Number of executable lines with a non-zero call count."}`,
     `{"relevant_lines", "INTEGER", "lines", false, "Number of executable
     lines recorded by the coverage data."}`.
   - `issues`, meaning `Credo issues imported for a run.`
     Columns: `{"run_id", "INTEGER", nil, false, "The run the issue belongs
     to."}`, `{"language", "TEXT", nil, false, "Language of the file."}`,
     `{"check_name", "TEXT", nil, false, "Name of the Credo check."}`,
     `{"severity", "TEXT", nil, false, "Severity from the issue category."}`,
     `{"module", "TEXT", nil, false, "Module name; empty string when
     unknown."}`, `{"file", "TEXT", nil, false, "File where the issue was
     reported."}`, `{"line", "INTEGER", "line number", false, "Line where the
     issue was reported."}`, `{"message", "TEXT", nil, false, "Issue
     message."}`.
2. Update `test/gamio/query/schema_test.exs`: `@table_names` becomes 16 names
   in schema order, with `coverage` and `issues` appended after
   `unresolved`; `table_names/0` returns them sorted, so the sorted list is `coverage, edge_kinds, edges,
   group_edges, groups, issues, meta, phase_counts, phase_results,
   run_sources, runs, source_toolchains, symbols, unit_attributes, units,
   unresolved`); update the test name to `tables/0 returns sixteen tables in
   schema order with complete column metadata` and the flattened column count
   to `109` (92 before this step, plus 8 coverage, 8 issues and 1
   `dependency` column); add assertions `Schema.table("coverage")["columns"] |> length()
   == 8`, `Schema.table("issues")["meaning"] == "Credo issues imported for a
   run."`.
3. Update `test/gamio/commands/describe_test.exs`: `length(data["tables"]) ==
   16` in both places; add assertion the `coverage` table has a
   `covered_lines` column with unit `"lines"`; update the unknown topic
   message's table list to sorted 16 names; add a `topic: "table:issues"`
   case asserting `table["table"]["name"] == "issues"`.
4. Update `test/golden/describe.json`: in the `edge_kinds` table object
   append this column after the `meaning` column:

```json
          {"name": "dependency", "type": "INTEGER", "unit": null, "meaning": "1 when the kind is a code dependency, 0 otherwise (for example an Ecto association); coupling analyses, report graphs and diff edge counts use only dependency kinds by default.", "nullable": false}
```

   Then append these two objects to the `"tables"` array after
   `unresolved`:

```json
      {
        "name": "coverage",
        "meaning": "Executable line coverage per unit and per symbol; module rows use empty symbol fields.",
        "columns": [
          {"name": "run_id", "type": "INTEGER", "unit": null, "meaning": "The run the coverage row belongs to.", "nullable": false},
          {"name": "language", "type": "TEXT", "unit": null, "meaning": "Language of the unit.", "nullable": false},
          {"name": "unit_name", "type": "TEXT", "unit": null, "meaning": "Name of the unit the coverage belongs to.", "nullable": false},
          {"name": "symbol_name", "type": "TEXT", "unit": null, "meaning": "Symbol name; empty string for the module-level row.", "nullable": false},
          {"name": "symbol_arity", "type": "INTEGER", "unit": null, "meaning": "Symbol arity; -1 for the module-level row.", "nullable": false},
          {"name": "symbol_kind", "type": "TEXT", "unit": null, "meaning": "Symbol kind; empty string for the module-level row.", "nullable": false},
          {"name": "covered_lines", "type": "INTEGER", "unit": "lines", "meaning": "Number of executable lines with a non-zero call count.", "nullable": false},
          {"name": "relevant_lines", "type": "INTEGER", "unit": "lines", "meaning": "Number of executable lines recorded by the coverage data.", "nullable": false}
        ]
      },
      {
        "name": "issues",
        "meaning": "Credo issues imported for a run.",
        "columns": [
          {"name": "run_id", "type": "INTEGER", "unit": null, "meaning": "The run the issue belongs to.", "nullable": false},
          {"name": "language", "type": "TEXT", "unit": null, "meaning": "Language of the file.", "nullable": false},
          {"name": "check_name", "type": "TEXT", "unit": null, "meaning": "Name of the Credo check.", "nullable": false},
          {"name": "severity", "type": "TEXT", "unit": null, "meaning": "Severity from the issue category.", "nullable": false},
          {"name": "module", "type": "TEXT", "unit": null, "meaning": "Module name; empty string when unknown.", "nullable": false},
          {"name": "file", "type": "TEXT", "unit": null, "meaning": "File where the issue was reported.", "nullable": false},
          {"name": "line", "type": "INTEGER", "unit": "line number", "meaning": "Line where the issue was reported.", "nullable": false},
          {"name": "message", "type": "TEXT", "unit": null, "meaning": "Issue message.", "nullable": false}
        ]
      }
```

**Red check:** before Do.1, the updated schema tests and describe tests fail
on `length(tables) == 16` and the golden table list.

**Validate:** `mix test test/gamio/query/schema_test.exs test/gamio/commands/describe_test.exs && mix format --check-formatted && mix test && mix credo --strict`

**Expect:** exit 0, 0 failures. The full `mix test` run reports `0 failures`. Credo's last line reads `found no issues.`

**If it fails:** a decoded golden mismatch lists the first differing table or
column; copy the literal strings from Do.1 and Do.4 exactly, keeping
`"nullable"` false for every new column.

### Step 8 — Extractor writes coverage and issue lists and seven phase records

**Covers:** AC1, AC2, AC3, AC4, AC17

After this step every extractor run writes seven phase records. The three
new phases (`coverage`, `credo`, `ecto`) are stubs that always record
`"skipped"` / `"not requested"`; Steps 9, 10 and 11 each replace one stub
function. The file contents below start from the state 004 leaves (004
Step 1 `facts.ex`, 004 Step 2 `extractor.exs` and golden).

**Files:**
- edit `priv/extractors/elixir/facts.ex` — one line of `write/3` and two new private functions
- edit `priv/extractors/elixir/extractor.exs` — replace the whole file
- edit `test/gamio/extract/builtin_elixir_test.exs` — one helper, three assertion lines, one new test
- edit `test/golden/elixir_single.jsonl` — replace the whole file
- edit `test/gamio/commands/collect_test.exs` — three tests

**Do:**
1. Tests first. In `test/gamio/extract/builtin_elixir_test.exs`:
   1. Add this helper directly after the `phase_view/1` function:

```elixir
  defp core_phase_view(records) do
    Map.drop(phase_view(records), ["coverage", "credo", "ecto"])
  end
```

   2. Replace every `assert phase_view(records) ==` with
      `assert core_phase_view(records) ==`. Before the edit,
      `grep -c "assert phase_view(records) ==" test/gamio/extract/builtin_elixir_test.exs`
      prints `3` (the `run/3` header test, the groups test and the xref
      test); after it, `0`. If the count before is not 3, stop and report
      the matching lines. Change nothing else in those tests.
   3. Add this test at the end of the module (before its final `end`):

```elixir

  test "a run records the coverage, credo and ecto phases skipped when not requested" do
    root = project(:single_project, false)
    records = extract(root, "out.jsonl", phases: ["source"])
    skipped = %{"status" => "skipped", "message" => "not requested", "counts" => %{}}

    assert Map.take(phase_view(records), ["coverage", "credo", "ecto"]) == %{
             "coverage" => skipped,
             "credo" => skipped,
             "ecto" => skipped
           }

    assert records_named(records, "coverage") == []
    assert records_named(records, "issue") == []
  end
```

   4. Replace the whole content of `test/golden/elixir_single.jsonl` with
      exactly these 31 lines (the file ends with one newline). They are
      004's 28 lines plus three skipped phase records after the `beam`
      phase record: `Facts.write/3` sorts phase records by name, and
      `beam` < `coverage` < `credo` < `ecto` < `groups`. A skipped phase
      has `"counts":{}` because `Facts.counts/1` keeps only non-zero
      numbers.

```json
{"created_at":"2000-01-01T00:00:00Z","extractor":"gamio-extract-elixir","extractor_version":"0.1.0","language":"elixir","record":"header","root":"/fixture/root","schema_version":1,"toolchain":{"elixir":"0.0.0","otp":"0"}}
{"counts":{"unit":6},"message":null,"name":"beam","record":"phase","status":"ok"}
{"counts":{},"message":"not requested","name":"coverage","record":"phase","status":"skipped"}
{"counts":{},"message":"not requested","name":"credo","record":"phase","status":"skipped"}
{"counts":{},"message":"not requested","name":"ecto","record":"phase","status":"skipped"}
{"counts":{"group":1},"message":null,"name":"groups","record":"phase","status":"ok"}
{"counts":{"symbol":9,"unit":6},"message":null,"name":"source","record":"phase","status":"ok"}
{"counts":{"edge_kind":7},"message":"recompiled the project","name":"xref","record":"phase","status":"ok"}
{"compile_time":false,"meaning":"an alias of another module; an alias alone creates no dependency","name":"alias","record":"edge_kind"}
{"compile_time":true,"meaning":"a behaviour implemented by a module","name":"behaviour","record":"edge_kind"}
{"compile_time":true,"meaning":"an imported module","name":"import","record":"edge_kind"}
{"compile_time":true,"meaning":"a macro call from another module","name":"macro","record":"edge_kind"}
{"compile_time":false,"meaning":"a call to a function in another module","name":"remote_call","record":"edge_kind"}
{"compile_time":true,"meaning":"a required module","name":"require","record":"edge_kind"}
{"compile_time":true,"meaning":"a struct expansion of another module","name":"struct","record":"edge_kind"}
{"external":false,"kind":"otp_app","name":"sample_app","path":".","record":"group"}
{"attributes":{"behaviours":[],"exports":["__info__/1","module_info/0","module_info/1"],"struct":false},"documented":true,"file":"lib/sample_app.ex","group":"sample_app","kind":"module","line":1,"loc":3,"name":"SampleApp","record":"unit"}
{"attributes":{"behaviours":[],"exports":["__info__/1","create_user/1","module_info/0","module_info/1","validate/1"],"struct":false},"documented":true,"file":"lib/sample_app/accounts.ex","group":"sample_app","kind":"module","line":1,"loc":25,"name":"SampleApp.Accounts","record":"unit"}
{"attributes":{"behaviours":[],"exports":["__info__/1","greet/1","greet/2","module_info/0","module_info/1"],"struct":false},"documented":true,"file":"lib/sample_app/greeter.ex","group":"sample_app","kind":"module","line":1,"loc":7,"name":"SampleApp.Greeter","record":"unit"}
{"attributes":{"behaviours":[],"exports":["MACRO-twice/2","__info__/1","module_info/0","module_info/1"],"struct":false},"documented":true,"file":"lib/sample_app/macros.ex","group":"sample_app","kind":"module","line":1,"loc":8,"name":"SampleApp.Macros","record":"unit"}
{"attributes":{"behaviours":[],"exports":["__info__/1","__struct__/0","__struct__/1","insert/1","module_info/0","module_info/1"],"struct":true},"documented":true,"file":"lib/sample_app/repo.ex","group":"sample_app","kind":"module","line":1,"loc":8,"name":"SampleApp.Repo","record":"unit"}
{"attributes":{"behaviours":["GenServer"],"exports":["__info__/1","child_spec/1","code_change/3","handle_call/3","handle_cast/2","handle_info/2","init/1","module_info/0","module_info/1","terminate/2"],"struct":false},"documented":true,"file":"lib/sample_app/worker.ex","group":"sample_app","kind":"module","line":1,"loc":8,"name":"SampleApp.Worker","record":"unit"}
{"arity":1,"complexity":2,"documented":true,"file":"lib/sample_app/accounts.ex","kind":"def","line_end":12,"line_start":6,"loc":7,"name":"create_user","public":true,"record":"symbol","specced":true,"unit":"SampleApp.Accounts"}
{"arity":1,"complexity":1,"documented":false,"file":"lib/sample_app/accounts.ex","kind":"defp","line_end":25,"line_start":23,"loc":3,"name":"helper","public":false,"record":"symbol","specced":false,"unit":"SampleApp.Accounts"}
{"arity":1,"complexity":1,"documented":false,"file":"lib/sample_app/accounts.ex","kind":"defp","line_end":29,"line_start":27,"loc":3,"name":"normalize","public":false,"record":"symbol","specced":false,"unit":"SampleApp.Accounts"}
{"arity":1,"complexity":1,"documented":false,"file":"lib/sample_app/accounts.ex","kind":"def","line_end":20,"line_start":14,"loc":6,"name":"validate","public":true,"record":"symbol","specced":false,"unit":"SampleApp.Accounts"}
{"arity":1,"complexity":1,"documented":false,"file":"lib/sample_app/greeter.ex","kind":"def","line_end":7,"line_start":5,"loc":3,"name":"greet","public":true,"record":"symbol","specced":true,"unit":"SampleApp.Greeter"}
{"arity":2,"complexity":1,"documented":false,"file":"lib/sample_app/greeter.ex","kind":"def","line_end":7,"line_start":5,"loc":3,"name":"greet","public":true,"record":"symbol","specced":true,"unit":"SampleApp.Greeter"}
{"arity":1,"complexity":1,"documented":false,"file":"lib/sample_app/macros.ex","kind":"defmacro","line_end":8,"line_start":4,"loc":5,"name":"twice","public":true,"record":"symbol","specced":false,"unit":"SampleApp.Macros"}
{"arity":1,"complexity":1,"documented":true,"file":"lib/sample_app/repo.ex","kind":"def","line_end":9,"line_start":7,"loc":3,"name":"insert","public":true,"record":"symbol","specced":false,"unit":"SampleApp.Repo"}
{"arity":1,"complexity":1,"documented":false,"file":"lib/sample_app/worker.ex","kind":"def","line_end":9,"line_start":7,"loc":3,"name":"init","public":true,"record":"symbol","specced":false,"unit":"SampleApp.Worker"}
```

2. In `test/gamio/commands/collect_test.exs`:
   1. In the test
      `"collect runs the built-in elixir extractor on a generated project and stores the run"`,
      in the `assert data["counts"] == %{...}` map replace `"phase" => 4,`
      with `"phase" => 7,`, and replace the line
      `assert Enum.map(source["phases"], & &1["status"]) == ["ok", "ok", "ok", "ok"]`
      with (phase records arrive in name order: beam, coverage, credo,
      ecto, groups, source, xref):

```elixir
    assert Enum.map(source["phases"], & &1["status"]) ==
             ["ok", "skipped", "skipped", "skipped", "ok", "ok", "ok"]
```

   2. In the test `"phases source records the other phases skipped and stores the run"`
      and in the test
      `"phases xref implies source and groups and stores the umbrella's cross-app edges"`,
      in the `Map.new(source["phases"], ...)` assertion map, replace the
      line `"beam" => {"skipped", "not requested"}` with these four lines:

```elixir
             "beam" => {"skipped", "not requested"},
             "coverage" => {"skipped", "not requested"},
             "credo" => {"skipped", "not requested"},
             "ecto" => {"skipped", "not requested"}
```

   3. In the test
      `"phases xref implies source and groups and stores the umbrella's cross-app edges"`,
      in the `assert data["counts"] == %{...}` map replace `"phase" => 4,`
      with `"phase" => 7,`.
   4. Step 1 already added `"coverage" => 0, "issue" => 0` to these counts
      maps; do not add them again. Do not edit `lib/gamio/commands/collect.ex`
      in this step.
3. Run `mix test test/gamio/extract/builtin_elixir_test.exs test/gamio/commands/collect_test.exs`;
   the new extractor test, the golden test and the three edited collect
   tests fail (four phase records, not seven). That is the red check.
4. In `priv/extractors/elixir/facts.ex`:
   1. In `write/3`, replace the line
      `        unique(Map.get(facts, "unresolved", []), &unresolved_key/1)`
      (the last line of the `records =` expression) with exactly:

```elixir
        unique(Map.get(facts, "unresolved", []), &unresolved_key/1) ++
        unique(Map.get(facts, "coverage", []), &coverage_key/1) ++
        unique(Map.get(facts, "issues", []), &issue_key/1)
```

   2. Add these functions directly after `unresolved_key/1`. Coverage records sort by unit, then symbol
      (`nil` first); issue records by check, severity, module (`nil` as
      `""`), file, line and message. A later duplicate key is dropped.

```elixir

  defp coverage_key(%{"symbol" => nil} = record), do: {record["unit"], "", -1, ""}

  defp coverage_key(record) do
    symbol = record["symbol"]
    {record["unit"], symbol["name"], symbol["arity"] || -1, symbol["kind"]}
  end

  defp issue_key(record) do
    {record["check"], record["severity"], record["module"] || "", record["file"], record["line"],
     record["message"]}
  end
```

5. Replace the whole content of `priv/extractors/elixir/extractor.exs`
   with the block below. Compared with 004 Step 2 Do.5: the source phase
   also runs when `coverage` or `ecto` is requested (their importers need
   the recorded units and symbols); `run/1` calls three new stub functions
   after `Xref.keep_recorded/2`; the phase list, the edge-kind list, the
   edge list and the unresolved list gain the new phases' values; the map
   passed to `Facts.write/3` gains the keys `"coverage"` and `"issues"`.

```elixir
for file <- ["facts.ex", "groups.ex", "source.ex", "beam.ex", "tracer.ex", "xref.ex"] do
  Code.require_file(file, __DIR__)
end

defmodule FactsExtractor.Main do
  @moduledoc false

  alias FactsExtractor.{Beam, Facts, Groups, Source, Xref}

  def run(argv) do
    args = parse_args(argv, %{})
    cwd = File.cwd!()
    requested = String.split(args["phases"], ",")

    {groups_phase, internal, {groups, group_edges, groups_unresolved}} =
      run_groups(cwd, requested, args["include-deps"] == "true")

    {source_phase, source_units, symbols, source_unresolved} =
      run_source(cwd, requested, internal)

    {xref_phase, edge_kinds, traced} = run_xref(cwd, requested, internal, source_phase)
    {beam_phase, units, beam_unresolved} = run_beam(cwd, requested, internal, source_units)
    {edges, xref_unresolved} = Xref.keep_recorded(traced, units)

    {coverage_phase, coverage, coverage_unresolved} =
      run_coverage(args, requested, units, symbols)

    {credo_phase, issues} = run_credo(args, requested)

    {ecto_phase, ecto_kinds, ecto_edges, ecto_unresolved} =
      run_ecto(cwd, requested, internal, units)

    Facts.write(args["out"], Facts.header(args["root"], args["extractor-version"]), %{
      "phases" => [
        groups_phase,
        source_phase,
        xref_counts(xref_phase, edge_kinds, edges, xref_unresolved),
        beam_phase,
        coverage_phase,
        credo_phase,
        ecto_phase
      ],
      "edge_kinds" => edge_kinds ++ ecto_kinds,
      "groups" => groups,
      "group_edges" => group_edges,
      "units" => units,
      "symbols" => symbols,
      "edges" => edges ++ ecto_edges,
      "unresolved" =>
        groups_unresolved ++
          source_unresolved ++
          xref_unresolved ++ beam_unresolved ++ coverage_unresolved ++ ecto_unresolved,
      "coverage" => coverage,
      "issues" => issues
    })
  end

  defp parse_args(["--" <> key, value | rest], acc),
    do: parse_args(rest, Map.put(acc, key, value))

  defp parse_args([], acc), do: acc

  defp run_groups(cwd, requested, include_deps) do
    {internal, groups, edges, unresolved} = Groups.collect(cwd, include_deps)
    message = if "groups" in requested, do: nil, else: "recorded to support the requested phases"

    counts =
      Facts.counts([
        {"group", length(groups)},
        {"group_edge", length(edges)},
        {"unresolved", length(unresolved)}
      ])

    {Facts.phase("groups", "ok", message, counts), internal, {groups, edges, unresolved}}
  rescue
    error ->
      {Facts.phase("groups", "failed", Exception.message(error), %{}), nil, {[], [], []}}
  end

  defp run_source(_cwd, _requested, nil) do
    {Facts.phase("source", "skipped", "groups phase failed", %{}), [], [], []}
  end

  defp run_source(cwd, requested, internal) do
    if Enum.any?(["source", "xref", "coverage", "ecto"], &(&1 in requested)) do
      {units, symbols, unresolved} = Source.collect(cwd, internal)

      message =
        if "source" in requested, do: nil, else: "recorded to support the requested phases"

      counts =
        Facts.counts([
          {"unit", length(units)},
          {"symbol", length(symbols)},
          {"unresolved", length(unresolved)}
        ])

      {Facts.phase("source", "ok", message, counts), units, symbols, unresolved}
    else
      {Facts.phase("source", "skipped", "not requested", %{}), [], [], []}
    end
  rescue
    error -> {Facts.phase("source", "failed", Exception.message(error), %{}), [], [], []}
  end

  defp run_xref(_cwd, _requested, nil, _source_phase) do
    {Facts.phase("xref", "skipped", "groups phase failed", %{}), [], []}
  end

  defp run_xref(_cwd, _requested, _internal, %{"status" => "failed"}) do
    {Facts.phase("xref", "skipped", "source phase failed", %{}), [], []}
  end

  defp run_xref(cwd, requested, internal, _source_phase) do
    if "xref" in requested do
      case Xref.collect(cwd, internal) do
        {:ok, edges} ->
          {Facts.phase("xref", "ok", "recompiled the project", %{}), Xref.edge_kinds(), edges}

        {:error, message} ->
          {Facts.phase("xref", "failed", message, %{}), [], []}
      end
    else
      {Facts.phase("xref", "skipped", "not requested", %{}), [], []}
    end
  rescue
    error -> {Facts.phase("xref", "failed", Exception.message(error), %{}), [], []}
  end

  defp xref_counts(%{"status" => "ok"} = phase, edge_kinds, edges, unresolved) do
    counts =
      Facts.counts([
        {"edge_kind", length(edge_kinds)},
        {"edge", length(edges)},
        {"unresolved", length(unresolved)}
      ])

    %{phase | "counts" => counts}
  end

  defp xref_counts(phase, _edge_kinds, _edges, _unresolved), do: phase

  defp run_beam(_cwd, _requested, nil, source_units) do
    {Facts.phase("beam", "skipped", "groups phase failed", %{}), source_units, []}
  end

  defp run_beam(cwd, requested, internal, source_units) do
    files = Beam.beam_files(internal)

    cond do
      "beam" not in requested ->
        {Facts.phase("beam", "skipped", "not requested", %{}), source_units, []}

      files == [] ->
        {Facts.phase("beam", "skipped", "compiled files are missing", %{}), source_units, []}

      true ->
        {units, touched, unresolved} = Beam.collect(cwd, files, source_units)
        counts = Facts.counts([{"unit", touched}, {"unresolved", length(unresolved)}])
        {Facts.phase("beam", "ok", nil, counts), units, unresolved}
    end
  rescue
    error -> {Facts.phase("beam", "failed", Exception.message(error), %{}), source_units, []}
  end

  defp run_coverage(_args, _requested, _units, _symbols) do
    {Facts.phase("coverage", "skipped", "not requested", %{}), [], []}
  end

  defp run_credo(_args, _requested) do
    {Facts.phase("credo", "skipped", "not requested", %{}), []}
  end

  defp run_ecto(_cwd, _requested, _internal, _units) do
    {Facts.phase("ecto", "skipped", "not requested", %{}), [], [], []}
  end
end

FactsExtractor.Main.run(System.argv())
```

6. Both `priv/` blocks are already formatted (`priv/extractors/` is in the
   formatter inputs and in Credo's included files since 002 Step 1); copy
   them exactly.

**Red check:** Do.3 — before Do.4 and Do.5, one extractor test, the golden
test and three collect tests fail.

**Validate:** `mix test test/gamio/extract/builtin_elixir_test.exs test/gamio/commands/collect_test.exs && mix compile --warnings-as-errors && mix format --check-formatted && mix credo --strict`

**Expect:** exit 0. The extractor file reports `15 tests, 0 failures`; the
collect file reports `0 failures`. Credo's last line reads `found no issues.`

**If it fails:** a golden mismatch in the order of phase lines means
`Facts.write/3` was edited elsewhere: phase records sort by name. A
`KeyError` or a missing `"coverage"` key: compare `write/3` with Do.4.1.
A collect status list in another order: print `Enum.map(source["phases"], & &1["name"])`
in a scratch copy of the test, then stop and report it; do not reorder
phases in the extractor. `grep -c` not printing 3 in Do.1.2: stop and
report.

### Step 9 — Coverage importer in the Elixir extractor

**Covers:** AC1, AC2, AC12

**Files:**
- create `priv/extractors/elixir/coverage.ex`
- edit `priv/extractors/elixir/extractor.exs` — the require list, the alias line and the `run_coverage/4` stub
- edit `lib/gamio/extract/builtin_elixir.ex` — the `@files` list, `run/3`'s `run_mix` call, `run_mix/7`, one new function, one `@doc` sentence
- edit `test/support/elixir_project.ex` — one attribute and one function
- edit `test/gamio/extract/builtin_elixir_test.exs` — three new tests

**Do:**
1. In `test/support/elixir_project.ex`, add this public function and module
   attribute exactly. The export runs in a separate OS process inside the
   fixture project, so it never touches the `:cover` server of Gamio's own
   test VM (which `mix test --cover` uses). `Mix.ensure_application!(:tools)`
   is required because Mix prunes the code path and `:cover` belongs to the
   `tools` application.

```elixir
  @export_script ~S"""
  Mix.ensure_application!(:tools)
  {:ok, _pid} = :cover.start()

  for beam <- Enum.sort(Path.wildcard(Path.join([Mix.Project.app_path(), "ebin", "*.beam"]))) do
    {:ok, _module} = :cover.compile_beam(String.to_charlist(beam))
  end

  SampleApp.Accounts.create_user(%{id: 1})
  :ok = :cover.export(String.to_charlist(System.fetch_env!("GAMIO_COVER_OUT")))
  """

  @doc "Compiles the fixture and exports Erlang cover data for one call to `out_path`."
  @spec export_coverage(String.t(), String.t()) :: :ok
  def export_coverage(root, out_path) do
    :ok = compile_project(root)
    script = Path.join(Path.dirname(out_path), "gamio_export_coverage.exs")
    File.write!(script, @export_script)

    case System.cmd("mix", ["run", "--no-start", script],
           cd: root,
           env: [{"GAMIO_COVER_OUT", out_path}],
           stderr_to_stdout: true
         ) do
      {_output, 0} -> :ok
      {output, status} -> raise "coverage export failed with status #{status}: #{output}"
    end
  end
```

   `out_path` must be inside a sandbox temporary directory (not inside
   `root`), so the script file is removed with it.
2. Create `priv/extractors/elixir/coverage.ex` with exactly this content.
   It is the one place outside the phase `try/rescue` that catches
   (convention 12): `:cover.import/1` exits when the file is not cover data.
   Unit and symbol records in the extractor have no `"language"` key; do not
   filter on one.

```elixir
defmodule FactsExtractor.Coverage do
  @moduledoc false

  def collect(path, units, symbols) do
    Mix.ensure_application!(:tools)

    case start_cover() do
      :ok ->
        result = import_and_analyse(path, units, symbols)
        _ = :cover.stop()
        result

      {:error, message} ->
        {:error, message}
    end
  end

  defp start_cover do
    case :cover.start() do
      {:ok, _pid} -> :ok
      {:error, {:already_started, _pid}} -> :ok
      other -> {:error, "Cannot start :cover: #{inspect(other)}."}
    end
  end

  defp import_and_analyse(path, units, symbols) do
    with :ok <- import_file(path) do
      unit_names = MapSet.new(units, & &1["name"])

      :cover.imported_modules()
      |> Enum.map(&module_name/1)
      |> Enum.sort()
      |> Enum.reduce_while({:ok, {[], []}}, &add_module(&1, &2, unit_names, symbols))
      |> sort_result()
    end
  end

  defp add_module(name, {:ok, {coverage, unresolved}}, unit_names, symbols) do
    if MapSet.member?(unit_names, name) do
      name |> analyse(symbols) |> continue_with(coverage, unresolved)
    else
      {:cont, {:ok, {coverage, [missing_unit(name) | unresolved]}}}
    end
  end

  defp continue_with({:ok, rows}, coverage, unresolved),
    do: {:cont, {:ok, {rows ++ coverage, unresolved}}}

  defp continue_with({:error, message}, _coverage, _unresolved), do: {:halt, {:error, message}}

  defp import_file(path) do
    case :cover.import(String.to_charlist(path)) do
      :ok -> :ok
      {:error, reason} -> {:error, "Cannot read coverage file #{path}: #{inspect(reason)}."}
    end
  catch
    :exit, _reason -> {:error, "Cannot read coverage file #{path}: it is not Erlang cover data."}
  end

  defp module_name(module) do
    module |> Atom.to_string() |> String.replace_prefix("Elixir.", "")
  end

  defp analyse(name, symbols) do
    module = Enum.find(:cover.imported_modules(), &(module_name(&1) == name))

    case :cover.analyse(module, :calls, :line) do
      {:ok, entries} ->
        lines = line_counts(entries)
        unit_row = row(name, nil, Map.to_list(lines))
        {:ok, [unit_row | symbol_rows(name, symbols, lines)]}

      {:error, reason} ->
        {:error, "Cannot analyse coverage for #{name}: #{inspect(reason)}."}
    end
  end

  defp line_counts(entries) do
    Enum.reduce(entries, %{}, fn {{_module, line}, calls}, acc ->
      if is_integer(line) and line > 0 do
        Map.update(acc, line, calls, &max(&1, calls))
      else
        acc
      end
    end)
  end

  defp symbol_rows(name, symbols, lines) do
    for symbol <- symbols,
        symbol["unit"] == name,
        span =
          Enum.filter(lines, fn {line, _calls} ->
            line in symbol["line_start"]..symbol["line_end"]//1
          end),
        span != [] do
      row(
        name,
        %{"name" => symbol["name"], "arity" => symbol["arity"], "kind" => symbol["kind"]},
        span
      )
    end
  end

  defp row(name, symbol, line_calls) do
    %{
      "record" => "coverage",
      "unit" => name,
      "symbol" => symbol,
      "covered_lines" => Enum.count(line_calls, fn {_line, calls} -> calls > 0 end),
      "relevant_lines" => length(line_calls)
    }
  end

  defp missing_unit(name) do
    %{
      "record" => "unresolved",
      "phase" => "coverage",
      "file" => nil,
      "line" => nil,
      "ref" => name,
      "reason" => "module not found in the recorded units"
    }
  end

  defp sort_result({:ok, {coverage, unresolved}}) do
    {:ok, {Enum.sort_by(coverage, &coverage_key/1), Enum.sort_by(unresolved, & &1["ref"])}}
  end

  defp sort_result({:error, message}), do: {:error, message}

  defp coverage_key(%{"unit" => unit, "symbol" => nil}), do: {unit, "", -1, ""}

  defp coverage_key(%{"unit" => unit, "symbol" => s}),
    do: {unit, s["name"], s["arity"] || -1, s["kind"]}
end
```

3. In `priv/extractors/elixir/extractor.exs` (the file Step 8 wrote):
   1. Replace the first line
      `for file <- ["facts.ex", "groups.ex", "source.ex", "beam.ex", "tracer.ex", "xref.ex"] do`
      with:

```elixir
for file <- [
      "facts.ex",
      "groups.ex",
      "source.ex",
      "beam.ex",
      "tracer.ex",
      "xref.ex",
      "coverage.ex"
    ] do
```

   2. Replace `  alias FactsExtractor.{Beam, Facts, Groups, Source, Xref}` with
      `  alias FactsExtractor.{Beam, Coverage, Facts, Groups, Source, Xref}`.
   3. Replace the whole stub function `run_coverage/4` (the three lines
      from `  defp run_coverage(_args, _requested, _units, _symbols) do` to
      its `  end`) with the block below. `units` is the final unit list
      (beam units when beam ran, else source units) and `symbols` the
      source symbols; Step 8's `run/1` already passes both.

```elixir
  defp run_coverage(args, requested, units, symbols) do
    cond do
      "coverage" not in requested ->
        {Facts.phase("coverage", "skipped", "not requested", %{}), [], []}

      args["coverage"] == nil ->
        {Facts.phase("coverage", "failed", "missing --coverage path", %{}), [], []}

      true ->
        coverage_phase(Coverage.collect(args["coverage"], units, symbols))
    end
  rescue
    error -> {Facts.phase("coverage", "failed", Exception.message(error), %{}), [], []}
  end

  defp coverage_phase({:ok, {coverage, unresolved}}) do
    counts = Facts.counts([{"coverage", length(coverage)}, {"unresolved", length(unresolved)}])
    {Facts.phase("coverage", "ok", nil, counts), coverage, unresolved}
  end

  defp coverage_phase({:error, message}) do
    {Facts.phase("coverage", "failed", message, %{}), [], []}
  end
```

4. In `lib/gamio/extract/builtin_elixir.ex`:
   1. In the `@files` list, replace the line `    "xref.ex"` with the two
      lines `    "xref.ex",` and `    "coverage.ex"`.
   2. In `run/3`, replace
      `run_mix(mix, dir, root, out, phases, include_deps, timeout)` with
      `run_mix(mix, dir, root, out, phases, include_deps, timeout, importer_args(opts))`.
   3. Replace the head
      `  defp run_mix(mix, dir, root, out, phases, include_deps, timeout) do`
      with
      `  defp run_mix(mix, dir, root, out, phases, include_deps, timeout, extra) do`,
      and inside it replace
      `System.cmd(mix, args, cd: root, stderr_to_stdout: true)` with
      `System.cmd(mix, args ++ extra, cd: root, stderr_to_stdout: true)`.
   4. Add this function directly before `  defp x6, do:`. Step 10 needs
      the `--credo-json` flag too; it is added here so the launcher
      changes once.

```elixir
  defp importer_args(opts) do
    Enum.flat_map([coverage: "--coverage", credo_json: "--credo-json"], fn {key, flag} ->
      if opts[key], do: [flag, opts[key]], else: []
    end)
  end

```

   5. In the `@doc` of `run/3`, replace the line `  removed after the run.`
      with these four lines:

```text
  removed after the run. `:coverage` (an Erlang cover data file) and
  `:credo_json` (a `mix credo --format json` file) are paths passed to the
  extractor as `--coverage` and `--credo-json`; without them nothing is
  passed.
```

5. Tests. Add these three tests at the end of
   `test/gamio/extract/builtin_elixir_test.exs` (before the module's final
   `end`). The fixture project's six modules are all recorded units, so the
   coverage phase has no unresolved record and its counts hold only
   `"coverage"`.

```elixir

  test "coverage phase records module and symbol coverage from a cover data file" do
    root = project(:single_project, false)
    cov_dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(cov_dir) end)
    cov = Path.join(cov_dir, "sample.coverdata")
    :ok = ElixirProject.export_coverage(root, cov)

    records = extract(root, "out.jsonl", phases: ["coverage"], coverage: cov)
    second = extract(root, "out2.jsonl", phases: ["coverage"], coverage: cov)
    coverage = records_named(records, "coverage")
    view = phase_view(records)
    support = "recorded to support the requested phases"

    assert coverage != []
    assert records_named(second, "coverage") == coverage

    assert view["coverage"] == %{
             "status" => "ok",
             "message" => nil,
             "counts" => %{"coverage" => length(coverage)}
           }

    assert {view["groups"]["status"], view["groups"]["message"]} == {"ok", support}
    assert {view["source"]["status"], view["source"]["message"]} == {"ok", support}

    for name <- ["beam", "xref", "credo", "ecto"] do
      assert {view[name]["status"], view[name]["message"]} == {"skipped", "not requested"}
    end

    module = Enum.find(coverage, &(&1["unit"] == "SampleApp.Accounts" and &1["symbol"] == nil))
    assert module["relevant_lines"] > 0
    assert module["covered_lines"] in 0..module["relevant_lines"]

    create_user = %{"name" => "create_user", "arity" => 1, "kind" => "def"}
    symbol = Enum.find(coverage, &(&1["symbol"] == create_user))
    assert symbol["relevant_lines"] > 0
    assert symbol["covered_lines"] in 1..symbol["relevant_lines"]
  end

  test "coverage phase fails with a plain message on a missing or invalid file" do
    root = project(:single_project, false)
    missing = Path.join(root, "missing.coverdata")
    records = extract(root, "out.jsonl", phases: ["coverage"], coverage: missing)
    view = phase_view(records)

    assert view["coverage"]["status"] == "failed"
    assert String.starts_with?(view["coverage"]["message"], "Cannot read coverage file ")
    assert records_named(records, "coverage") == []

    invalid = Path.join(root, "invalid.coverdata")
    File.write!(invalid, "not cover data")
    records = extract(root, "out2.jsonl", phases: ["coverage"], coverage: invalid)
    view = phase_view(records)

    assert view["coverage"] == %{
             "status" => "failed",
             "message" => "Cannot read coverage file #{invalid}: it is not Erlang cover data.",
             "counts" => %{}
           }

    assert records_named(records, "coverage") == []
  end

  test "coverage phase without a coverage path fails naming the option" do
    root = project(:single_project, false)
    records = extract(root, "out.jsonl", phases: ["coverage"])

    assert phase_view(records)["coverage"] == %{
             "status" => "failed",
             "message" => "missing --coverage path",
             "counts" => %{}
           }
  end
```

**Red check:** write Do.5 first; before Do.1–Do.4 the three new tests fail
(`ElixirProject.export_coverage/2` is undefined, then the coverage phase
stays skipped).

**Validate:** `mix test test/gamio/extract/builtin_elixir_test.exs test/support/elixir_project_test.exs && mix compile --warnings-as-errors && mix format --check-formatted && mix credo --strict`

**Expect:** exit 0. The extractor file reports `18 tests, 0 failures`.
Credo's last line reads `found no issues.`

**If it fails:** `module :cover is not available` means the
`Mix.ensure_application!(:tools)` line is missing (in the helper script or
in `collect/3`). A `coverage export failed` error prints the fixture's
output: copy it into the report. If every coverage record is missing, check
that `line_counts/1` matches `{{_module, line}, calls}` (OTP returns
`{{Module, Line}, Calls}`). If symbol rows are missing, the unit list was
passed instead of the symbol list.

### Step 10 — Credo importer in the Elixir extractor

**Covers:** AC3, AC12

**Files:**
- create `priv/extractors/elixir/credo.ex`
- create `test/fixtures/credo_sample.json`
- edit `priv/extractors/elixir/extractor.exs` — the require list, the alias line and the `run_credo/2` stub
- edit `lib/gamio/extract/builtin_elixir.ex` — the `@files` list only
- edit `test/gamio/extract/builtin_elixir_test.exs` — two new tests

**Do:**
1. Create `test/fixtures/credo_sample.json` with exactly this content:

```json
{
  "issues": [
    {
      "check": "Credo.Check.Readability.ModuleDoc",
      "category": "readability",
      "filename": "lib/sample_app/accounts.ex",
      "line_no": 1,
      "column": 1,
      "column_end": 7,
      "trigger": "defmodule",
      "message": "Modules should have a @moduledoc tag.",
      "priority": 1,
      "scope": "SampleApp.Accounts"
    },
    {
      "check": "Credo.Check.Refactor.CyclomaticComplexity",
      "category": "refactor",
      "filename": "lib/sample_app/accounts.ex",
      "line_no": 6,
      "column": 3,
      "column_end": 14,
      "trigger": "def create_user",
      "message": "Function is too complex (complexity is 12, max is 7).",
      "priority": 21,
      "scope": "SampleApp.Accounts.create_user"
    }
  ]
}
```

2. Create `priv/extractors/elixir/credo.ex` defining `FactsExtractor.Credo`
   with `@moduledoc false` and one public function `collect(path)` (no
   `@doc` or `@spec`, convention 16) that returns `{:ok, issues}` or
   `{:error, message}`:
   1. `File.read(path)`; on `{:error, reason}` return `{:error, "Cannot read
      Credo JSON file #{path}: #{inspect(reason)}."}`.
   2. `JSON.decode(content)` (Elixir's built-in module; it returns
      `{:ok, term}` or `{:error, reason}`, so no decoder is written); on
      `{:error, reason}` return `{:error, "Invalid Credo JSON: #{inspect(reason)}.
      Export the file with mix credo --format json > FILE after mix compile,
      so no compiler output enters it."}` (one line, no line break inside the
      string). Mix output printed before the JSON makes `JSON.decode/1` fail
      on the first byte, and this message names that cause.
   3. The decoded value must be a map with `"issues"` list; otherwise return
      `{:error, "Invalid Credo JSON: expected an object with an \"issues\"
      array."}`.
   4. For each issue at 0-based index `index` validate: `"check"` binary,
      `"category"` binary, `"filename"` binary, `"line_no"` integer,
      `"message"` binary, `"scope"` binary or nil. On the first failure
      return `{:error, "Invalid Credo JSON: issue #{index} field
      \"#{field}\" must be #{kind}."}` with field names `check`, `category`,
      `filename`, `line_no`, `message`, `scope` and kind `"a string"` for the
      string fields, `"an integer"` for `line_no`, `"a string or null"` for
      `scope`.
   5. Map each valid issue to `%{"record" => "issue", "check" =>
      issue["check"], "severity" => issue["category"], "module" =>
      module_from_scope(issue["scope"]), "file" => issue["filename"], "line"
      => issue["line_no"], "message" => issue["message"]}`, where `check`,
      `severity`, `module`, `file` and `message` (when binaries) pass
      `String.replace_invalid/1`. `module_from_scope(nil)` is `nil`;
      otherwise split on `"."`, drop the last segment when it starts with
      a lowercase letter `a-z` or `_` (Credo's `Credo.Code.Scope.mod_name/1`
      rule), join with `"."`, and return `nil` when the result is `""`.
   6. Sort by `{check, severity, module_or_empty, file, line, message}` and
      drop later duplicates with the same key; return `{:ok, issues}`.
3. In `priv/extractors/elixir/extractor.exs`:
   1. In the require list at the top, replace the line `      "coverage.ex"`
      with the two lines `      "coverage.ex",` and `      "credo.ex"`.
   2. Replace `  alias FactsExtractor.{Beam, Coverage, Facts, Groups, Source, Xref}`
      with `  alias FactsExtractor.{Beam, Coverage, Credo, Facts, Groups, Source, Xref}`.
      Inside the extractor, `Credo` means `FactsExtractor.Credo`; the
      target's own Credo (if any) is never called.
   3. Replace the whole stub function `run_credo/2` (the three lines from
      `  defp run_credo(_args, _requested) do` to its `  end`) with:

```elixir
  defp run_credo(args, requested) do
    cond do
      "credo" not in requested ->
        {Facts.phase("credo", "skipped", "not requested", %{}), []}

      args["credo-json"] == nil ->
        {Facts.phase("credo", "failed", "missing --credo-json path", %{}), []}

      true ->
        credo_phase(Credo.collect(args["credo-json"]))
    end
  rescue
    error -> {Facts.phase("credo", "failed", Exception.message(error), %{}), []}
  end

  defp credo_phase({:ok, issues}) do
    {Facts.phase("credo", "ok", nil, Facts.counts([{"issue", length(issues)}])), issues}
  end

  defp credo_phase({:error, message}), do: {Facts.phase("credo", "failed", message, %{}), []}
```

4. In `lib/gamio/extract/builtin_elixir.ex`, in the `@files` list, replace
   the line `    "coverage.ex"` with the two lines `    "coverage.ex",` and
   `    "credo.ex"`. Step 9 already passes `:credo_json` as
   `--credo-json`; change nothing else in the launcher.
5. Tests. Add these two tests at the end of
   `test/gamio/extract/builtin_elixir_test.exs` (before the module's final
   `end`). The credo phase needs no source facts, so only `groups` runs
   to support it.

```elixir

  test "credo phase stores issues with check, severity, module, file, line and message" do
    root = project(:single_project, false)
    json = Path.expand("test/fixtures/credo_sample.json")
    records = extract(root, "out.jsonl", phases: ["credo"], credo_json: json)
    view = phase_view(records)

    assert records_named(records, "issue") == [
             %{
               "record" => "issue",
               "check" => "Credo.Check.Readability.ModuleDoc",
               "severity" => "readability",
               "module" => "SampleApp.Accounts",
               "file" => "lib/sample_app/accounts.ex",
               "line" => 1,
               "message" => "Modules should have a @moduledoc tag."
             },
             %{
               "record" => "issue",
               "check" => "Credo.Check.Refactor.CyclomaticComplexity",
               "severity" => "refactor",
               "module" => "SampleApp.Accounts",
               "file" => "lib/sample_app/accounts.ex",
               "line" => 6,
               "message" => "Function is too complex (complexity is 12, max is 7)."
             }
           ]

    assert view["credo"] == %{"status" => "ok", "message" => nil, "counts" => %{"issue" => 2}}

    assert {view["groups"]["status"], view["groups"]["message"]} ==
             {"ok", "recorded to support the requested phases"}

    for name <- ["source", "xref", "beam", "coverage", "ecto"] do
      assert {view[name]["status"], view[name]["message"]} == {"skipped", "not requested"}
    end
  end

  test "credo phase fails with plain messages on a missing path or invalid JSON" do
    root = project(:single_project, false)

    credo_view = fn name, opts ->
      phase_view(extract(root, name, [phases: ["credo"]] ++ opts))["credo"]
    end

    assert credo_view.("none.jsonl", [])["message"] == "missing --credo-json path"

    missing = credo_view.("missing.jsonl", credo_json: Path.join(root, "missing.json"))
    assert missing["status"] == "failed"
    assert String.starts_with?(missing["message"], "Cannot read Credo JSON file ")

    cases = [
      {"{bad", "Invalid Credo JSON: "},
      {~s({"nope":[]}), ~s(Invalid Credo JSON: expected an object with an "issues" array.)},
      {~s({"issues":[{"check":1}]}),
       ~s(Invalid Credo JSON: issue 0 field "check" must be a string.)}
    ]

    for {{content, prefix}, index} <- Enum.with_index(cases) do
      path = Path.join(root, "credo_#{index}.json")
      File.write!(path, content)
      view = credo_view.("credo_#{index}.jsonl", credo_json: path)
      assert view["status"] == "failed"
      assert String.starts_with?(view["message"], prefix)
    end
  end
```

**Red check:** write Do.1 and Do.5 first; before Do.2–Do.4 the two new
tests fail (the credo phase stays skipped).

**Validate:** `mix test test/gamio/extract/builtin_elixir_test.exs && mix compile --warnings-as-errors && mix format --check-formatted && mix test && mix credo --strict`

**Expect:** exit 0. The extractor file reports `20 tests, 0 failures`; the
full `mix test` run reports `0 failures`. Credo's last line reads `found no issues.`

**If it fails:** if the second fixture issue has module
`"SampleApp.Accounts.create_user"`, the module-from-scope rule did not trim
the lowercase last segment; if the first issue comes after the second, the
sort key is on `check` ascending (`Readability` before `Refactor`).

### Step 11 — Ecto importer in the Elixir extractor

**Covers:** AC4

**Files:**
- create `priv/extractors/elixir/ecto.ex`
- edit `priv/extractors/elixir/extractor.exs` — the require list, the alias line and the `run_ecto/4` stub
- edit `lib/gamio/extract/builtin_elixir.ex` — the `@files` list only
- edit `test/support/elixir_project.ex` — one attribute and one function
- edit `test/gamio/extract/builtin_elixir_test.exs` — three new tests

**Do:**
1. In `test/support/elixir_project.ex`, add this attribute and function
   directly after the `single_project/1` function. The three files are
   read as source only; Ecto is not a dependency and the project is never
   compiled in the Ecto tests. Line numbers that the tests rely on:
   `author.ex` line 9 is `has_many :posts`, line 10 the `through`
   association; `post.ex` line 8 is `belongs_to :author`, line 9
   `has_many :comments`; `comment.ex` line 6 is `belongs_to :post`.

```elixir
  @ecto_files %{
    "lib/sample_app/blog/author.ex" => ~S"""
    defmodule SampleApp.Blog.Author do
      @moduledoc "Sample author."
      use Ecto.Schema

      alias SampleApp.Blog.Post
      alias SampleApp.Blog.Comment

      schema "authors" do
        has_many :posts, Post
        has_many :comments, through: [:posts, :comments]
      end
    end
    """,
    "lib/sample_app/blog/post.ex" => ~S"""
    defmodule SampleApp.Blog.Post do
      @moduledoc "Sample post."
      use Ecto.Schema

      alias SampleApp.Blog.Comment

      schema "posts" do
        belongs_to :author, SampleApp.Blog.Author
        has_many :comments, Comment
      end
    end
    """,
    "lib/sample_app/blog/comment.ex" => ~S"""
    defmodule SampleApp.Blog.Comment do
      @moduledoc "Sample comment."
      use Ecto.Schema

      schema "comments" do
        belongs_to :post, SampleApp.Blog.Post
      end
    end
    """
  }

  @doc """
  Writes the single-app project plus three Ecto schema files. Ecto is not a
  dependency: the files are read as source and never compiled.
  """
  @spec ecto_project(String.t()) :: :ok
  def ecto_project(root) do
    files = Map.merge(@single_files, base_files(@single_mix))
    write_files(root, Map.merge(files, @ecto_files))
  end
```

2. Create `priv/extractors/elixir/ecto.ex` defining `FactsExtractor.Ecto`
   with `@moduledoc false` and one public function `collect/3` (no `@doc`
   or `@spec`, convention 16) returning `{edge_kinds,
   edges, unresolved}` taking `(cwd, internal, units)` where `cwd` is the
   project directory the entry runs in, `internal` is the groups-phase
   internal map (`"groups"` list) and `units` the final recorded unit
   records. Every `file` value is `Path.relative_to(path, cwd)`, as in
   `FactsExtractor.Source`:
   1. Walk the source files exactly like `FactsExtractor.Source` does
      (internal groups in name order, each group's `"elixirc_paths"` default
      `["lib"]`, expand against the group's `"dir"`, `**/*.ex` sorted) using
      `Code.string_to_quoted/2` with `static_atoms_encoder: fn token, _meta
      -> {:ok, token} end`, `token_metadata: true`. On a parse error add
      unresolved `%{"record" => "unresolved", "phase" => "ecto", "file" =>
      relative, "line" => meta[:line], "ref" => relative, "reason" =>
      "cannot parse: " <> first_line(message)}` and continue.
   2. Build module records by walking top-level module-forming statements as
      Source does (`defmodule`, `defprotocol`, `defimpl`); for each module
      name decide whether it is a schema module, keep the direct `alias`
      statements, and collect association calls. A module is a schema
      module when its body contains, as a direct statement, either a `use`
      call `{"use", _, [{:__aliases__, _, ["Ecto", "Schema"]} | _]}` or a
      `schema`/`embedded_schema` block: `{"schema", _, [_source, [{:do,
      _} | _]]}` or `{"embedded_schema", _, [[{:do, _} | _]]}`. The second
      rule catches projects that wrap Ecto in their own macro (`use
      MyApp.Schema`). (The parser keeps the `:do` key an atom; every other
      name is a string because of `static_atoms_encoder`.) Keep the direct
      `alias` statements (`{"alias", _, [alias_ast |
      opts]}`) mapping the alias key (the `as:` alias name when present else
      the last part of `alias_ast`) to the full alias string, and walk the
      whole module body (including inside a `schema "..." do ... end` block)
      to collect association calls.
   3. Collect association calls where the head is one of the strings
      `"has_many"`, `"has_one"`, `"belongs_to"`, `"many_to_many"`: first
      argument is a string association name; options are any keyword list
      argument (list of `{string_key, value}` tuples); if `"through"` is
      present its value must be a non-empty list of strings and the
      association is a through association with that chain; otherwise the
      target is the first `{:__aliases__, _, parts}` argument (joined with
      `"."`); when there is no such argument record unresolved `%{"record" =>
      "unresolved", "phase" => "ecto", "file" => relative, "line" =>
      line, "ref" => "#{module}.#{assoc_name}", "reason" => "association
      target is not a module alias"}`. Line is the call meta `:line` or 1.
      Only schema modules produce associations; ignore association calls in
      non-schema modules.
   4. Resolve an alias target string `raw` against the module's alias map:
      substitute the first segment when it is an alias key (keeping the
      remaining segments joined by `"."`); otherwise candidates in order are
      `raw`, `"#{module}.#{raw}"` when `raw` has no dot. Resolve to the first
      candidate present in the set of recorded unit names (unit records in
      the extractor have no `"language"` key; do not filter on one).
      If none resolves record unresolved with ref `raw_or_target` (`raw` when
      absent in unit set), reason `"association target module not found in
      the recorded units"`. If resolved but not in the schema module set
      record unresolved with ref target, reason `"association target is not
      an Ecto schema"`.
   5. Resolve through chains: start at the owning module and follow each
      association name in the chain on the current schema's association map;
      a missing name records unresolved with ref `"#{current}.#{assoc_name}"`
      and reason `"through association not found"`; revisiting a
      `{module, association_name}` pair records unresolved with the same ref
      and reason `"through association cycle"`. A step with an explicit
      target moves to that target; the final target of the chain is the edge
      target and the edge line/file are those of the original through
      association call. A through chain whose final resolved association is
      not a schema also records unresolved with reason `"association target
      is not an Ecto schema"`.
   6. Emit edge records `%{"record" => "edge", "kind" => "ecto_assoc",
      "from_unit" => module, "from_symbol" => nil, "to_unit" => target,
      "to_symbol" => nil, "file" => relative_file, "line" => line}` for each
      association whose target resolves to a schema. Emit the single
      edge-kind record `%{"record" => "edge_kind", "name" => "ecto_assoc",
      "compile_time" => false, "meaning" => "an Ecto association between two
      schema modules", "dependency" => false}` even when there are no
      edges. Deduplicate edges by `{from_unit, to_unit, file}` keeping the
      smallest line; deduplicate unresolved by `{phase, file, line, ref}`;
      sort edges by `{from_unit, to_unit, file, line}` and unresolved by
      `{phase, file_or_empty, line_or_zero, ref}`. Return `{edge_kinds,
      edges, unresolved}`.
3. In `priv/extractors/elixir/extractor.exs`:
   1. In the require list at the top, replace the line `      "credo.ex"`
      with the two lines `      "credo.ex",` and `      "ecto.ex"`.
   2. Replace `  alias FactsExtractor.{Beam, Coverage, Credo, Facts, Groups, Source, Xref}`
      with `  alias FactsExtractor.{Beam, Coverage, Credo, Ecto, Facts, Groups, Source, Xref}`.
   3. Replace the whole stub function `run_ecto/4` (the three lines from
      `  defp run_ecto(_cwd, _requested, _internal, _units) do` to its
      `  end`) with the block below. Step 8's `run/1` already adds the
      returned edge kinds, edges and unresolved records to the lists it
      writes, and runs the source phase when `ecto` is requested.

```elixir
  defp run_ecto(_cwd, _requested, nil, _units) do
    {Facts.phase("ecto", "skipped", "groups phase failed", %{}), [], [], []}
  end

  defp run_ecto(cwd, requested, internal, units) do
    if "ecto" in requested do
      {edge_kinds, edges, unresolved} = Ecto.collect(cwd, internal, units)

      counts =
        Facts.counts([
          {"edge_kind", length(edge_kinds)},
          {"edge", length(edges)},
          {"unresolved", length(unresolved)}
        ])

      {Facts.phase("ecto", "ok", nil, counts), edge_kinds, edges, unresolved}
    else
      {Facts.phase("ecto", "skipped", "not requested", %{}), [], [], []}
    end
  rescue
    error -> {Facts.phase("ecto", "failed", Exception.message(error), %{}), [], [], []}
  end
```

4. In `lib/gamio/extract/builtin_elixir.ex`, in the `@files` list, replace
   the line `    "credo.ex"` with the two lines `    "credo.ex",` and
   `    "ecto.ex"`. The launcher needs no new option for Ecto.
5. Tests. Add these three tests at the end of
   `test/gamio/extract/builtin_elixir_test.exs` (before the module's final
   `end`). Step 8's test already proves that a run without `ecto` records
   the phase skipped.

```elixir

  test "ecto phase records associations as ecto_assoc edges and resolves through chains" do
    root = project(:ecto_project, false)
    records = extract(root, "out.jsonl", phases: ["ecto"])
    view = phase_view(records)
    support = "recorded to support the requested phases"

    assert view["ecto"] == %{
             "status" => "ok",
             "message" => nil,
             "counts" => %{"edge" => 5, "edge_kind" => 1}
           }

    assert {view["groups"]["status"], view["groups"]["message"]} == {"ok", support}
    assert {view["source"]["status"], view["source"]["message"]} == {"ok", support}

    assert records_named(records, "edge_kind") == [
             %{
               "record" => "edge_kind",
               "name" => "ecto_assoc",
               "compile_time" => false,
               "meaning" => "an Ecto association between two schema modules",
               "dependency" => false
             }
           ]

    assert Enum.map(
             records_named(records, "edge"),
             &Map.take(&1, ["from_unit", "to_unit", "file", "line"])
           ) == [
             %{
               "from_unit" => "SampleApp.Blog.Author",
               "to_unit" => "SampleApp.Blog.Comment",
               "file" => "lib/sample_app/blog/author.ex",
               "line" => 10
             },
             %{
               "from_unit" => "SampleApp.Blog.Author",
               "to_unit" => "SampleApp.Blog.Post",
               "file" => "lib/sample_app/blog/author.ex",
               "line" => 9
             },
             %{
               "from_unit" => "SampleApp.Blog.Comment",
               "to_unit" => "SampleApp.Blog.Post",
               "file" => "lib/sample_app/blog/comment.ex",
               "line" => 6
             },
             %{
               "from_unit" => "SampleApp.Blog.Post",
               "to_unit" => "SampleApp.Blog.Author",
               "file" => "lib/sample_app/blog/post.ex",
               "line" => 8
             },
             %{
               "from_unit" => "SampleApp.Blog.Post",
               "to_unit" => "SampleApp.Blog.Comment",
               "file" => "lib/sample_app/blog/post.ex",
               "line" => 9
             }
           ]

    for edge <- records_named(records, "edge") do
      assert {edge["kind"], edge["from_symbol"], edge["to_symbol"]} == {"ecto_assoc", nil, nil}
    end

    assert records_named(records, "unresolved") == []
  end

  test "an unresolvable association is an unresolved reference" do
    root = project(:ecto_project, false)

    write_extra(root, "lib/sample_app/blog/broken.ex", """
    defmodule SampleApp.Blog.Broken do
      @moduledoc "Broken associations."
      use Ecto.Schema

      schema "broken" do
        has_many :things, Missing
        has_many :ghosts, through: [:nope, :x]
      end
    end
    """)

    records = extract(root, "out.jsonl", phases: ["ecto"])
    file = "lib/sample_app/blog/broken.ex"

    assert records_named(records, "unresolved") == [
             %{
               "record" => "unresolved",
               "phase" => "ecto",
               "file" => file,
               "line" => 6,
               "ref" => "Missing",
               "reason" => "association target module not found in the recorded units"
             },
             %{
               "record" => "unresolved",
               "phase" => "ecto",
               "file" => file,
               "line" => 7,
               "ref" => "SampleApp.Blog.Broken.nope",
               "reason" => "through association not found"
             }
           ]

    refute Enum.any?(
             records_named(records, "edge"),
             &(&1["from_unit"] == "SampleApp.Blog.Broken")
           )
  end

  test "a module with a schema block but a wrapper use is a schema" do
    root = project(:ecto_project, false)

    write_extra(root, "lib/sample_app/blog/tag.ex", """
    defmodule SampleApp.Blog.Tag do
      @moduledoc "Tag through a wrapper macro."
      use SampleApp.Schema

      schema "tags" do
        belongs_to :post, SampleApp.Blog.Post
      end
    end
    """)

    records = extract(root, "out.jsonl", phases: ["ecto"])

    assert phase_view(records)["ecto"]["counts"] == %{"edge" => 6, "edge_kind" => 1}

    assert %{
             "record" => "edge",
             "kind" => "ecto_assoc",
             "from_unit" => "SampleApp.Blog.Tag",
             "from_symbol" => nil,
             "to_unit" => "SampleApp.Blog.Post",
             "to_symbol" => nil,
             "file" => "lib/sample_app/blog/tag.ex",
             "line" => 6
           } in records_named(records, "edge")
  end
```

**Red check:** write Do.1 and Do.5 first; before Do.2–Do.4 the three new
tests fail (the ecto phase stays skipped).

**Validate:** `mix test test/gamio/extract/builtin_elixir_test.exs test/support/elixir_project_test.exs && mix compile --warnings-as-errors && mix format --check-formatted && mix credo --strict`

**Expect:** exit 0. The extractor file reports `23 tests, 0 failures`.
Credo's last line reads `found no issues.`

**If it fails:** if the through edge is missing, check the chain resolves
`"posts"` on Author to Post and `"comments"` on Post to Comment; if the
fixture line numbers differ, count the lines in Do.1 content (no leading
blank line). If `alias` resolution returns `SampleApp.Blog.Post` for Comment,
the alias map key is the last segment, not the whole string.

### Step 12 — Collect importers, phases and the coverage-absence warning

**Covers:** AC2, AC17

**Files:**
- edit `lib/gamio/commands/collect.ex` — replace the whole file
- edit `test/gamio/commands/collect_test.exs` — one alias, three messages, new tests

The `gamio help` entry for `collect` changes in Step 25, with the rest of
the help list.

**Do:**
1. Tests first. In `test/gamio/commands/collect_test.exs`:
   1. Add `alias Gamio.Store.SQLite.Reader` after the existing alias line.
   2. In the test `"an unknown or duplicate phase fails naming the valid phases"`,
      replace the expected message
      `~s(Option --phases needs a comma-separated subset of source, beam, groups, xref, got "#{value}".)`
      with
      `"Option --phases needs a comma-separated subset of " <> ~s(source, beam, groups, xref, coverage, credo, ecto, got "#{value}".)`.
   3. In the test `"phases on a mixed-language project fails naming the languages"`,
      replace the expected string
      `"Options --phases and --include-deps apply only to elixir, but the detected languages are elixir, go."`
      with
      `"Options --phases, --include-deps, --coverage and --credo-json apply only to elixir, but the detected languages are elixir, go."`.
   4. Replace the expected unknown-option message
      `~s(Unknown option --nope for command "collect". Valid options: db, include-deps, language, phases, root.)`
      with
      `~s(Unknown option --nope for command "collect". Valid options: coverage, credo-json, db, include-deps, language, phases, root.)`.
   5. No existing collect test asserts `warnings: []` on an Elixir
      collect: `grep -n "warnings: \[\]" test/gamio/commands/collect_test.exs`
      prints no line. If it prints a line, stop and report it.
   6. Add these tests at the end of the module (before its final `end`).
      `@absent` is a module attribute; put it on the first line of the
      added block.

```elixir

  @absent "No coverage data was collected; coverage is stored as absent for this run."

  test "collect without --coverage warns and records the coverage phase skipped" do
    root = generated(:single_project, false)

    assert {:ok, %{data: data, warnings: [@absent]}} = call(root, %{"phases" => "source"})
    [source] = data["sources"]
    phases = Map.new(source["phases"], &{&1["name"], {&1["status"], &1["message"]}})

    assert phases["coverage"] == {"skipped", "not requested"}
    assert {data["counts"]["coverage"], data["counts"]["issue"]} == {0, 0}
    assert {:ok, %{"coverage" => []}} = Reader.analysis_data(db_path(root), 1)
  end

  test "collect --coverage imports coverage and implies source and groups" do
    root = generated(:single_project, false)
    cov_dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(cov_dir) end)
    cov = Path.join(cov_dir, "sample.coverdata")
    :ok = ElixirProject.export_coverage(root, cov)

    assert {:ok, %{data: data, warnings: []}} =
             call(root, %{"phases" => "groups", "coverage" => cov})

    [source] = data["sources"]
    phases = Map.new(source["phases"], &{&1["name"], {&1["status"], &1["message"]}})

    assert phases["coverage"] == {"ok", nil}
    assert phases["source"] == {"ok", "recorded to support the requested phases"}
    assert phases["groups"] == {"ok", nil}
    assert data["counts"]["coverage"] > 0
    assert {:ok, snapshot} = Reader.analysis_data(db_path(root), 1)
    assert length(snapshot["coverage"]) == data["counts"]["coverage"]
  end

  test "collect --credo-json imports issues without running Credo" do
    root = generated(:single_project, false)
    json = Path.expand("test/fixtures/credo_sample.json")

    assert {:ok, %{data: data, warnings: [@absent]}} =
             call(root, %{"phases" => "groups", "credo-json" => json})

    [source] = data["sources"]
    phases = Map.new(source["phases"], &{&1["name"], {&1["status"], &1["message"]}})

    assert phases["credo"] == {"ok", nil}
    assert data["counts"]["issue"] == 2
    assert {:ok, snapshot} = Reader.analysis_data(db_path(root), 1)
    assert length(snapshot["issues"]) == 2
  end

  test "collect --phases ecto records associations and implies source and groups" do
    root = generated(:ecto_project, false)

    assert {:ok, %{data: data}} = call(root, %{"phases" => "ecto"})
    assert {data["counts"]["edge_kind"], data["counts"]["edge"]} == {1, 5}
    assert data["counts"]["unresolved"] == 0

    [source] = data["sources"]

    assert Map.new(source["phases"], &{&1["name"], {&1["status"], &1["message"]}}) == %{
             "groups" => {"ok", "recorded to support the requested phases"},
             "source" => {"ok", "recorded to support the requested phases"},
             "xref" => {"skipped", "not requested"},
             "beam" => {"skipped", "not requested"},
             "coverage" => {"skipped", "not requested"},
             "credo" => {"skipped", "not requested"},
             "ecto" => {"ok", nil}
           }
  end

  test "coverage and credo phases require their path options" do
    root = generated(:single_project, false)

    cases = [
      {%{"phases" => "coverage"},
       ~s(Option --phases includes "coverage" but --coverage is missing.)},
      {%{"phases" => "credo"}, ~s(Option --phases includes "credo" but --credo-json is missing.)},
      {%{"coverage" => ""}, "Option --coverage needs a file path."},
      {%{"credo-json" => ""}, "Option --credo-json needs a file path."}
    ]

    for {opts, message} <- cases do
      assert call(root, opts) == {:error, message}
    end

    refute File.exists?(db_path(root))
  end

  test "importer paths on a mixed-language project fail before running" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)
    File.write!(Path.join(root, "mix.exs"), "defmodule Sample do end\n")
    File.write!(Path.join(root, "go.mod"), "module sample\n")
    track(root)

    message =
      "Options --phases, --include-deps, --coverage and --credo-json apply only to elixir, " <>
        "but the detected languages are elixir, go."

    assert call(root, %{"coverage" => "x.coverdata"}) == {:error, message}
    assert call(root, %{"credo-json" => "x.json"}) == {:error, message}
    refute File.exists?(db_path(root))
  end

  test "a missing importer file fails the collect naming the phase and stores nothing" do
    root = generated(:single_project, false)

    missing = Path.join(root, "none.coverdata")

    assert {:error, coverage_message} =
             call(root, %{"phases" => "groups", "coverage" => missing})

    assert String.starts_with?(
             coverage_message,
             ~s(Cannot collect: phase "coverage" failed: Cannot read coverage file )
           )

    bad_dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(bad_dir) end)
    bad = Path.join(bad_dir, "bad.json")
    File.write!(bad, "{bad")
    assert {:error, credo_message} = call(root, %{"phases" => "groups", "credo-json" => bad})

    assert String.starts_with?(
             credo_message,
             ~s(Cannot collect: phase "credo" failed: Invalid Credo JSON: )
           )

    refute File.exists?(db_path(root))
  end
```

   7. Also add the test `"collect upgrades a version 1 store keeping its runs"`: make a
     database with the current schema, then execute `DROP TABLE coverage`,
     `DROP TABLE issues`, `ALTER TABLE edge_kinds DROP COLUMN dependency`, `UPDATE meta SET value = '1' WHERE key =
     'schema_version'` and insert a run row `(1, '/old', 'oldsha',
     '2026-12-20T10:00:00Z', '2026-12-20T10:00:01Z')` using
     `Exqlite.Sqlite3.execute/2`; track a single project; call collect on
     it; assert `{:ok, %{data: %{"run_id" => 2}}}`; open store read-only
     and assert `meta` schema_version is `"2"`, `coverage` and `issues`
     tables exist, and run 1 still has root `"/old"` and git SHA
     `"oldsha"`.
2. Run `mix format test/gamio/commands/collect_test.exs`, then
   `mix test test/gamio/commands/collect_test.exs`; the three edited tests
   and the new tests fail. That is the red check.
3. Replace the whole content of `lib/gamio/commands/collect.ex` with the
   block below. Compared with the file 004 leaves: `@phases` gains the
   three importer phases and `@default_phases` keeps the four default ones;
   `@options` adds `coverage` and `credo-json`; `parse_importers/2` checks
   the two path options before git is touched, adds `coverage`/`credo`
   to the phases when their path is given, and expands both paths against
   `cwd`; the launcher gets `coverage:` and `credo_json:`; any importer
   option counts as an elixir-only option; `coverage_warning/2` adds the
   absence warning (W1) when an elixir file was collected without
   `--coverage`; messages `o8`–`o11` and `w1`.

```elixir
defmodule Gamio.Commands.Collect do
  @moduledoc """
  The `collect` command: checks a clean repository, runs one extractor per
  language and stores one run of all the facts files.

  Elixir runs built in (`Gamio.Extract.BuiltinElixir`); the `phases`,
  `include-deps`, `coverage` and `credo-json` options apply to it only.
  """

  alias Gamio.Commands.Options
  alias Gamio.Extract.BuiltinElixir
  alias Gamio.Extract.Runner
  alias Gamio.Facts.Reader

  @phases ["source", "beam", "groups", "xref", "coverage", "credo", "ecto"]
  @default_phases ["source", "beam", "groups", "xref"]
  @options ["root", "language", "db", "phases", "include-deps", "coverage", "credo-json"]

  @doc """
  Detects the project's languages, runs their extractors and stores one run.

  The repository must be clean before anything runs; a missing extractor,
  a non-zero exit, a timeout or a failed phase fails the whole collect and
  stores nothing. The temporary directory of the extractors is removed on
  every path.
  """
  @spec run([String.t()], map(), keyword()) :: {:ok, map()} | {:error, String.t()}
  def run(args, opts, adapters) do
    with {:ok, opts} <- Options.validate(opts, "collect", @options),
         :ok <- require_no_args(args),
         {:ok, include_deps, include_deps_given?} <- parse_include_deps(opts),
         {:ok, phases, phases_given?} <- parse_phases(opts),
         {:ok, importers} <- parse_importers(opts, phases) do
      elixir_opts = [
        phases: importers.phases,
        include_deps: include_deps,
        coverage: importers.coverage,
        credo_json: importers.credo_json
      ]

      elixir_only? = phases_given? or include_deps_given? or importers.given?
      collect(opts, elixir_opts, elixir_only?, adapters)
    end
  end

  defp parse_include_deps(%{"include-deps" => "true"}), do: {:ok, true, true}
  defp parse_include_deps(%{"include-deps" => "false"}), do: {:ok, false, true}
  defp parse_include_deps(%{"include-deps" => value}), do: {:error, o7(value)}
  defp parse_include_deps(_opts), do: {:ok, false, false}

  defp parse_phases(%{"phases" => value}) do
    segments = value |> String.split(",") |> Enum.map(&String.trim/1)

    valid =
      segments != [] and Enum.all?(segments, &(&1 in @phases)) and
        Enum.uniq(segments) == segments

    if valid, do: {:ok, segments, true}, else: {:error, o8(value)}
  end

  defp parse_phases(_opts), do: {:ok, @default_phases, false}

  defp parse_importers(opts, phases) do
    coverage = opts["coverage"]
    credo_json = opts["credo-json"]

    with :ok <- require_path("coverage", "coverage", coverage, phases),
         :ok <- require_path("credo", "credo-json", credo_json, phases) do
      {:ok,
       %{
         phases: phases |> add_phase("coverage", coverage) |> add_phase("credo", credo_json),
         coverage: expand(coverage, opts["cwd"]),
         credo_json: expand(credo_json, opts["cwd"]),
         given?: coverage != nil or credo_json != nil
       }}
    end
  end

  defp require_path(_phase, option, "", _phases), do: {:error, o10(option)}

  defp require_path(phase, option, nil, phases) do
    if phase in phases, do: {:error, o11(phase, option)}, else: :ok
  end

  defp require_path(_phase, _option, _path, _phases), do: :ok

  defp add_phase(phases, _phase, nil), do: phases

  defp add_phase(phases, phase, _path) do
    if phase in phases, do: phases, else: phases ++ [phase]
  end

  defp expand(nil, _cwd), do: nil
  defp expand(path, cwd), do: Path.expand(path, cwd)

  defp require_no_args([]), do: :ok
  defp require_no_args(_args), do: {:error, o3a()}

  defp collect(opts, elixir_opts, elixir_only?, adapters) do
    cwd = opts["cwd"]
    root = Path.expand(Map.get(opts, "root", cwd), cwd)

    with {:ok, sha} <- adapters[:git].ensure_clean(root),
         {:ok, languages} <- Gamio.Extract.detect(root, opts["language"]),
         :ok <- require_elixir_only(languages, elixir_only?),
         {:ok, executables} <- resolve(Enum.reject(languages, &(&1 == "elixir"))),
         {:ok, %{paths: paths, dir: dir}} <- Runner.start(executables, root),
         {:ok, paths} <- run_builtin(languages, paths, dir, root, elixir_opts) do
      continue(paths, dir, root, sha, opts, adapters)
    end
  end

  defp require_elixir_only(["elixir"], _elixir_only?), do: :ok
  defp require_elixir_only(_languages, false), do: :ok
  defp require_elixir_only(languages, true), do: {:error, o9(languages)}

  defp run_builtin(languages, paths, dir, root, elixir_opts) do
    if "elixir" in languages do
      case BuiltinElixir.run(root, Path.join(dir, "elixir.jsonl"), elixir_opts) do
        {:ok, out} ->
          {:ok, Map.put(paths, "elixir", out)}

        {:error, message} ->
          Runner.cleanup(dir)
          {:error, message}
      end
    else
      {:ok, paths}
    end
  end

  defp resolve([]), do: {:ok, []}

  defp resolve([language | rest]) do
    with {:ok, exe} <- Gamio.Extract.executable(language),
         {:ok, others} <- resolve(rest) do
      {:ok, [{language, exe} | others]}
    end
  end

  defp continue(paths, dir, root, sha, opts, adapters) do
    result =
      with {:ok, files} <- read_files(paths),
           :ok <- reject_failed_phases(files) do
        store(files, root, sha, opts, adapters)
      end

    Runner.cleanup(dir)
    result
  end

  defp read_files(paths) do
    sorted = Enum.sort_by(Map.to_list(paths), fn {language, _path} -> language end)
    read_list(sorted, [])
  end

  defp read_list([], acc), do: {:ok, Enum.reverse(acc)}

  defp read_list([{_language, path} | rest], acc) do
    with {:ok, lines} <- Reader.read(path),
         {:ok, parsed} <- Gamio.Facts.parse(lines) do
      read_list(rest, [parsed | acc])
    end
  end

  defp reject_failed_phases(files) do
    failed =
      Enum.flat_map(files, fn file ->
        Enum.filter(file.phases, &(&1.status == "failed"))
      end)

    case failed do
      [] -> :ok
      phases -> {:error, p2(phases)}
    end
  end

  defp store(files, root, sha, opts, adapters) do
    db_path = Map.get(opts, "db") || Path.join(root, ".gamio/facts.db")
    ctx = Gamio.Context.new(db_path, adapters[:store], adapters[:git])

    attrs = %{root: root, git_sha: sha, started_at: now(), finished_at: now()}

    with {:ok, %{run_id: run_id}} <- adapters[:store].write_run(ctx, attrs, files) do
      warnings = Enum.flat_map(files, & &1.warnings) ++ coverage_warning(files, opts)
      {:ok, %{data: summary(run_id, root, sha, files), warnings: warnings}}
    end
  end

  defp coverage_warning(files, opts) do
    if opts["coverage"] == nil and Enum.any?(files, &(&1.header.language == "elixir")) do
      [w1()]
    else
      []
    end
  end

  defp summary(run_id, root, sha, files) do
    %{
      "run_id" => run_id,
      "root" => root,
      "git_sha" => sha,
      "sources" => Enum.map(files, &source/1),
      "counts" => sum_counts(files)
    }
  end

  defp sum_counts(files) do
    keys = ["phase", "edge_kind", "group", "group_edge", "unit", "symbol", "edge", "unresolved"]
    empty = Map.new(keys, fn key -> {key, 0} end)

    Enum.reduce(files, empty, fn file, total ->
      Enum.reduce(file.counts, total, fn {key, count}, sum ->
        Map.update(sum, key, count, &(&1 + count))
      end)
    end)
  end

  defp source(file) do
    phases =
      Enum.map(file.phases, fn phase ->
        %{
          "name" => phase.name,
          "status" => phase.status,
          "message" => phase.message,
          "counts" => phase.counts
        }
      end)

    %{
      "language" => file.header.language,
      "extractor" => file.header.extractor,
      "extractor_version" => file.header.extractor_version,
      "toolchain" => file.header.toolchain,
      "counts" => file.counts,
      "phases" => phases
    }
  end

  defp now do
    DateTime.utc_now() |> DateTime.to_iso8601()
  end

  defp p2(phases) do
    joined =
      Enum.map_join(phases, "; ", fn phase ->
        if phase.message do
          "phase \"#{phase.name}\" failed: #{phase.message}"
        else
          "phase \"#{phase.name}\" failed"
        end
      end)

    "Cannot collect: #{joined}"
  end

  defp o7(value), do: ~s(Option --include-deps needs "true" or "false", got "#{value}".)

  defp o8(value) do
    "Option --phases needs a comma-separated subset of " <>
      ~s(source, beam, groups, xref, coverage, credo, ecto, got "#{value}".)
  end

  defp o9(languages) do
    "Options --phases, --include-deps, --coverage and --credo-json apply only to elixir, " <>
      "but the detected languages are #{Enum.join(languages, ", ")}."
  end

  defp o10(option), do: "Option --#{option} needs a file path."

  defp o11(phase, option) do
    ~s(Option --phases includes "#{phase}" but --#{option} is missing.)
  end

  defp w1, do: "No coverage data was collected; coverage is stored as absent for this run."

  defp o3a, do: ~s(Command "collect" takes no arguments.)
end
```

**Red check:** Do.2 — before Do.3 the new options are rejected as unknown.

**Validate:** `mix test test/gamio/commands/collect_test.exs && mix compile --warnings-as-errors && mix format --check-formatted && mix test && mix credo --strict`

**Expect:** exit 0. The full `mix test` run reports `0 failures`. Credo's
last line reads `found no issues.` This is the last step of PR 3.

**If it fails:** `collect --coverage` leaving the coverage phase skipped
means `parse_importers/2` did not add `"coverage"` to the phases, or
`BuiltinElixir` does not pass `--coverage` (Step 9 Do.4). A fake
external-language collect that warns means `coverage_warning/2` lost its
`"elixir"` condition. A `Cannot collect` error on the `--coverage` test
naming the clean tree means a file was written inside the project root:
the cover data and the Credo JSON must live outside it.

### Step 13 — Analysis fixture with imported data

**Covers:** AC5, AC6, AC14 (test support)

**Files:**
- edit `test/support/analysis_data.ex`
- edit `test/support/analysis_data_test.exs`

**Do:**
1. Add `@doc`/`@spec sample_with_imports() :: map()` to
   `Gamio.Test.AnalysisData` returning `sample/0` merged with these overrides:
   `"phases"` = `[%{"language" => "elixir", "name" => "coverage", "status"
   => "ok"}, %{"language" => "elixir", "name" => "ecto", "status" =>
   "ok"}, %{"language" => "elixir", "name" => "source", "status" => "ok"}]`;
   `"coverage"` = `[%{"language" => "elixir", "unit" => "Shop.Accounts",
   "symbol" => nil, "covered_lines" => 3, "relevant_lines" => 10}, %{
   "language" => "elixir", "unit" => "Shop.Accounts", "symbol" => %{"name"
   => "create_user", "arity" => 1, "kind" => "def"}, "covered_lines" => 2,
   "relevant_lines" => 8}, %{"language" => "elixir", "unit" =>
   "Shop.Billing", "symbol" => %{"name" => "charge", "arity" => 2, "kind"
   => "def"}, "covered_lines" => 5, "relevant_lines" => 8}]`;
   `"issues"` = `[]`; `"unresolved"` = `[]`; `"edge_kinds"` = the existing
   two plus `%{"language" => "elixir", "name" => "ecto_assoc",
   "compile_time" => false, "meaning" => "an Ecto association between two
   schema modules", "dependency" => false}`; `"edges"` = the existing five plus `%{"language" =>
   "elixir", "kind" => "ecto_assoc", "from_unit" => "Shop.Accounts",
   "from_symbol" => nil, "to_unit" => "Shop.Billing", "to_symbol" => nil,
   "file" => "lib/shop/accounts.ex", "line" => 8}`.
2. Add test `"sample_with_imports adds phases, coverage, issues and an ecto
   edge"` to `AnalysisDataTest`: assert phases names include coverage and
   ecto with ok, `length(data["coverage"]) == 3`, `data["issues"] == []`,
   last edge kind name `"ecto_assoc"`, `length(data["edges"]) == 6`, and the
   original `sample()` has no `"phases"` key.

**Red check:** the new test fails before Do.1 with an undefined function.

**Validate:** `mix test test/support/analysis_data_test.exs && mix credo --strict`

**Expect:** exit 0, 0 failures. Credo's last line reads `found no issues.`

**If it fails:** if `Map.merge` removes a sample key, pass the base map as
the first argument to `Map.merge/2`; the override edges list must include the
five existing edges.

### Step 14 — Risk analysis `risk.untested_complexity`

**Covers:** AC5, AC14

**Files:**
- create `lib/gamio/analysis/risk_untested_complexity.ex`
- create `test/gamio/analysis/risk_untested_complexity_test.exs`

**Do:**
1. Write `Gamio.Analysis.RiskUntestedComplexityTest` (`use ExUnit.Case,
   async: true`, aliases `Gamio.Analysis.RiskUntestedComplexity` and
   `Gamio.Test.AnalysisData`) with these tests:
   - `"ranks complex poorly covered functions by risk score"`: run on
     `AnalysisData.sample_with_imports()`, `%{}`; expect two findings in
     order `["Shop.Accounts.create_user/1", "Shop.Billing.charge/2"]`
     (in `AnalysisData.sample/0` create_user has complexity 12 and charge
     has complexity 8; create_user: uncovered 6, score 72; charge: uncovered
     3, score 24); the first finding equals (`evidence_total` is added by
     feature 004's `Finding.new/7`):

```elixir
%{
  "id" => "risk.untested_complexity:Shop.Accounts.create_user/1",
  "severity" => "high",
  "title" => "Complex function with poor coverage",
  "subject" => "Shop.Accounts.create_user/1",
  "metrics" => %{"complexity" => 12, "covered_lines" => 2,
    "relevant_lines" => 8, "uncovered_lines" => 6, "risk_score" => 72,
    "evidence_total" => 1},
  "evidence" => [%{"file" => "lib/shop/accounts.ex", "line" => 4}],
  "rationale" => "Cyclomatic complexity 12; 2 of 8 lines covered (6 uncovered); risk score 72."
}
```

     second has metrics complexity 8, covered 5, relevant 8, uncovered 3,
     score 24, `evidence_total` 1, severity `"medium"`.
   - `"applies the complexity threshold and scope, and never the limit"`:
     with `%{"scope" => "Shop.Billing"}` returns only charge; with
     `%{"limit" => 1}` still returns both findings (feature 004: analyses
     return every finding; `gamio analyze` applies the limit); on a copy where
     create_user's complexity is 4 and the charge coverage row is removed,
     the result is `{:ok, []}`; symbol with coverage ratio
     exactly 0.8 (covered 8 relevant 10) does not qualify; missing coverage
     row for a complex symbol does not qualify.
   - `"refuses runs without coverage data with the missing-data message"`:
     `RiskUntestedComplexity.run(AnalysisData.sample(), %{}) == {:error,
     "This run has no coverage data. Run gamio collect with --coverage
     PATH."}`; run with phases present but no coverage phase ok returns the
     same error.
   - `"invalid parameters are refused with exact messages"`: unknown
     parameter `"nope"` gives the exact message `Params.validate_keys/3`
     returns for `%{"nope" => 1}`, `"risk.untested_complexity"` and
     `["scope", "limit"]` (assert equality with that call's error); scope
     `1` gives `Analysis
     "risk.untested_complexity" parameter "scope" needs a non-empty
     string.`.
   - `"catalog metadata declares the question, parameters and languages"`:
     `id == "risk.untested_complexity"`, `languages == ["elixir"]`, question
     `"Which code is complex and poorly covered?"`, parameter names
     `["scope", "limit"]`, limit metadata default 10.
2. Create `lib/gamio/analysis/risk_untested_complexity.ex` defining
   `Gamio.Analysis.RiskUntestedComplexity` with `@behaviour Gamio.Analysis`,
   `@moduledoc`, and `@impl true` callbacks:
   - `id/0` -> `"risk.untested_complexity"`; `languages/0` -> `["elixir"]`;
     `describe/0` -> `%{"question" => "Which code is complex and poorly
     covered?", "parameters" => [Params.scope_meta(),
     Params.limit_meta(10)]}`.
   - `run/2`: validate keys `["scope", "limit"]`; parse scope via
     `Params.scope/2`; do not parse or apply `limit` (feature 004: the
     `analyze` command applies it). Check coverage
     availability: `data["phases"]` is a list containing a map with `"name"
     == "coverage"` and `"status" == "ok"`; otherwise return `{:error, "This
     run has no coverage data. Run gamio collect with --coverage PATH."}`.
     Build a map `{unit, name, arity, kind}` -> coverage row from `data
     ["coverage"]` rows whose `"symbol"` is a map (skip nil module rows).
     For each symbol in `data["symbols"]`: keep when `"complexity"` is an
     integer `>= 5`, `Params.in_scope?(unit, scope)` is true, a coverage row
     exists for its `{unit, name, arity, kind}`, `relevant_lines > 0`, and
     `covered_lines * 5 < relevant_lines * 4`. `uncovered_lines = relevant -
     covered`, `risk_score = complexity * uncovered`. Sort by `{-risk_score,
     -complexity, unit, name, arity_or_minus_one, kind}`; keep every
     finding (no `Enum.take`). Label
     `"#{unit}.#{name}/#{arity}"` when arity integer else
     `"#{unit}.#{name}"`. Severity `"high"` when score >= 50, `"medium"`
     when score >= 20, else `"low"`. Finding:
     `Finding.new("risk.untested_complexity:" <> label, severity,
     "Complex function with poor coverage", label, %{"complexity" =>
     complexity, "covered_lines" => covered, "relevant_lines" => relevant,
     "uncovered_lines" => uncovered, "risk_score" => score},
     [%{"file" => symbol["file"], "line" => symbol["line_start"]}],
     "Cyclomatic complexity #{complexity}; #{covered} of #{relevant} lines
     covered (#{uncovered} uncovered); risk score #{score}.")`. Return
     `{:ok, findings}`.

**Red check:** before Do.2, the test file fails with an undefined module.

**Validate:** `mix test test/gamio/analysis/risk_untested_complexity_test.exs && mix credo --strict`

**Expect:** exit 0, 0 failures. Credo's last line reads `found no issues.`

**If it fails:** if charge appears before create_user, the score descending
sort sign is missing; a metrics map without `"evidence_total"` means
`Finding.new/7` was bypassed; if a 0.8 ratio symbol qualifies, the strict comparison
`covered * 5 < relevant * 4` was written `<=`.

### Step 15 — Ecto graph analysis `data.ecto_graph`

**Covers:** AC6, AC14

**Files:**
- create `lib/gamio/analysis/data_ecto_graph.ex`
- create `test/gamio/analysis/data_ecto_graph_test.exs`

**Do:**
1. Write `Gamio.Analysis.DataEctoGraphTest` with:
   - `"returns the association graph as data"`: run on
     `AnalysisData.sample_with_imports()`, `%{}`; expect `{:ok, [finding]}`
     equal to:

```elixir
%{
  "id" => "data.ecto_graph",
  "severity" => "low",
  "title" => "Ecto association graph",
  "subject" => "Ecto schema graph",
  "metrics" => %{
    "nodes" => ["Shop.Accounts", "Shop.Billing"],
    "edges" => [%{"from_unit" => "Shop.Accounts", "to_unit" => "Shop.Billing",
      "file" => "lib/shop/accounts.ex", "line" => 8}],
    "evidence_total" => 1
  },
  "evidence" => [%{"file" => "lib/shop/accounts.ex", "line" => 8}],
  "rationale" => "2 Ecto schema modules connected by 1 association edges of kind ecto_assoc."
}
```

   - `"scope keeps only the subgraph whose endpoints match the namespace"`:
     with `"scope" => "Shop.Accounts"` returns no finding (`{:ok, []}`)
     because Billing is outside; with `"scope" => "Shop"` returns the
     finding. On a copy whose `"edges"` also holds `%{"language" =>
     "elixir", "kind" => "ecto_assoc", "from_unit" => "Shop.Billing",
     "from_symbol" => nil, "to_unit" => "Shop.Ledger", "to_symbol" => nil,
     "file" => "lib/shop/billing.ex", "line" => 3}`, the finding's metrics
     `"nodes"` are `["Shop.Accounts", "Shop.Billing", "Shop.Ledger"]` and
     `"edges"` are the Accounts→Billing edge (accounts.ex line 8) followed
     by the Billing→Ledger edge (billing.ex line 3).
   - `"returns no findings when Ecto data exists but no edge matches"`:
     data with phases including ecto ok but all edges filtered kind
     `remote_call` returns `{:ok, []}`.
   - `"refuses runs without Ecto data with the missing-data message"`:
     `DataEctoGraph.run(AnalysisData.sample(), %{}) == {:error, "This run has
     no Ecto association data. Run gamio collect with --phases ecto."}`;
     phases without ecto ok gives the same error.
   - `"invalid parameters are refused"`: unknown parameter and scope index
     tests with exact messages from `Params`.
   - `"catalog metadata declares the question, parameters and languages"`:
     id, languages `["elixir"]`, question `"How are Ecto schemas
     associated?"`, parameter names `["scope"]`.
2. Create `lib/gamio/analysis/data_ecto_graph.ex` defining
   `Gamio.Analysis.DataEctoGraph` with `@behaviour Gamio.Analysis`,
   `@moduledoc`, and `@impl true` callbacks:
   - `id/0` -> `"data.ecto_graph"`; `languages/0` -> `["elixir"]`;
     `describe/0` -> `%{"question" => "How are Ecto schemas associated?",
     "parameters" => [Params.scope_meta()]}`.
   - `run/2`: validate keys `["scope"]`, parse scope. Require `data["phases"]`
     to contain a map `"name" == "ecto"` with `"status" == "ok"`; otherwise
     `{:error, "This run has no Ecto association data. Run gamio collect with
     --phases ecto."}`. Keep edges with `"kind" == "ecto_assoc"` whose
     `"from_unit"` and `"to_unit"` are both `Params.in_scope?(name, scope)`.
     When empty return `{:ok, []}`. Nodes are sorted unique unit names from
     endpoints; edge maps have keys `from_unit`, `to_unit`, `file`, `line`;
     sort by `{from_unit, to_unit, file, line || 0}`. Build finding with
     `Finding.new("data.ecto_graph", "low", "Ecto association graph", "Ecto
     schema graph", %{"nodes" => nodes, "edges" => edges}, evidence,
     "#{length(nodes)} Ecto schema modules connected by #{length(edges)}
     association edges of kind ecto_assoc.")` where evidence is the edge
     file/line pairs and `Finding.new/7` sorts and dedupes them.

**Red check:** before Do.2, the test file fails with an undefined module.

**Validate:** `mix test test/gamio/analysis/data_ecto_graph_test.exs && mix credo --strict`

**Expect:** exit 0, 0 failures. Credo's last line reads `found no issues.`

**If it fails:** if scope `"Shop"` excludes `Shop.Accounts`, the helper used
a plain prefix without the dot boundary; use `Params.in_scope?/2`.

### Step 16 — Analysis catalog and describe goldens add the two analyses

**Covers:** AC13

**Files:**
- edit `lib/gamio/analysis/catalog.ex`
- edit `test/gamio/analysis/catalog_test.exs`
- edit `test/gamio/commands/describe_test.exs`
- edit `test/golden/describe.json`
- edit `test/gamio/commands/analyze_test.exs`

**Do:**
1. In `Gamio.Analysis.Catalog`, alias `DataEctoGraph` and
   `RiskUntestedComplexity` and add them to `@analyses` in fixed sorted id
   order: after `CouplingHubs` add `DataEctoGraph`, and after
   `HygieneUndocumentedPublic` add `RiskUntestedComplexity`.
2. Update `test/gamio/analysis/catalog_test.exs`:
   - `@all_ids` becomes the 11 sorted ids:
     `boundaries.cross_app, boundaries.namespace_leaks,
     complexity.hotspots, coupling.compile_time_chains, coupling.cycles,
     coupling.hubs, data.ecto_graph, hygiene.dead_candidates,
     hygiene.undocumented_public, risk.untested_complexity,
     size.largest_modules`.
   - `@universal_ids` stays the 7 non-elixir ids.
   - In `"each analysis returns findings with the seven required fields on
     the sample"` and `"each analysis returns identical findings..."`, choose
     the input map with
     `data = if entry["id"] in ["data.ecto_graph", "risk.untested_complexity"], do: AnalysisData.sample_with_imports(), else: AnalysisData.sample()`;
     assert findings `!= []` for every entry.
   - Add test `"list/1 includes the two imported-data analyses for elixir
     only"` asserting both ids in `Catalog.list(["elixir"])`, neither in
     `Catalog.list(["go"])`, and `Catalog.fetch("data.ecto_graph")` and
     `Catalog.fetch("risk.untested_complexity")` return `{:ok, module}` with
     the expected ids.
3. Update `test/gamio/commands/describe_test.exs`: the analyses id list
   assertion becomes the same 11 sorted ids; `length(analyses["analyses"]) ==
   11`; keep other assertions.
4. Update `test/golden/describe.json`: replace the `"analyses"` array with 11
   entries sorted by id; keep the existing 9 entries unchanged and insert
   these two entries in sorted position:

```json
      {
        "id": "data.ecto_graph",
        "question": "How are Ecto schemas associated?",
        "languages": ["elixir"],
        "parameters": [
          {"name": "scope", "type": "string", "required": false, "default": null, "description": "Restrict the analysis to names equal to this value or starting with it followed by a dot."}
        ]
      },
```

```json
      {
        "id": "risk.untested_complexity",
        "question": "Which code is complex and poorly covered?",
        "languages": ["elixir"],
        "parameters": [
          {"name": "scope", "type": "string", "required": false, "default": null, "description": "Restrict the analysis to names equal to this value or starting with it followed by a dot."},
          {"name": "limit", "type": "integer", "required": false, "default": 10, "description": "Maximum number of findings to return (1 to 1000)."}
        ]
      },
```

   `data.ecto_graph` goes after `coupling.hubs`; `risk.untested_complexity`
   goes after `hygiene.undocumented_public`.
5. Update `test/gamio/commands/analyze_test.exs`:
   - `"an unknown analysis id names the id and the valid analyses"` expected
     valid list becomes the 11 sorted ids in Do.2.
   - Add `"the imported-data analyses fail with missing-data messages on the
     exploration run"`: seed existing `seed()` fixture (no coverage/ecto
     phases); call `["risk.untested_complexity"]` expecting `{:error, "This
     run has no coverage data. Run gamio collect with --coverage PATH."}`;
     call `["data.ecto_graph"]` expecting `{:error, "This run has no Ecto
     association data. Run gamio collect with --phases ecto."}`.
   - Add `"risk.untested_complexity runs on the imports fixture"`: create a
     tmp dir with `Sandbox.tmp_dir()`, seed it with
     `Exploration.seed_imports(db_path)`, call `["risk.untested_complexity"]`
     with `%{"run" => "1"}`; assert `{:ok, %{data: data, warnings: []}}`,
     `data["run_id"] == 1`, `data["analysis"] == "risk.untested_complexity"`,
     and `Enum.map(data["findings"], & &1["subject"]) ==
     ["Shop.Accounts.create_user/1", "Shop.Billing.charge/2"]`.
   - Add `"data.ecto_graph returns the association graph"`: with the same
     imports seed, call `["data.ecto_graph"]` with `%{"run" => "1"}`; assert
     `{:ok, %{data: data, warnings: []}}` and `data["findings"] == [%{
     "id" => "data.ecto_graph", "severity" => "low", "title" => "Ecto
     association graph", "subject" => "Ecto schema graph", "metrics" =>
     %{"nodes" => ["Shop.Comment", "Shop.Post"], "edges" => [%{"from_unit"
     => "Shop.Post", "to_unit" => "Shop.Comment", "file" =>
     "lib/shop/post.ex", "line" => 6}], "evidence_total" => 1}, "evidence" => [%{"file" =>
     "lib/shop/post.ex", "line" => 6}], "rationale" => "2 Ecto schema
     modules connected by 1 association edges of kind ecto_assoc."}]`.

**Red check:** before Do.1, the catalog tests fail with 9 ids and undefined
modules; the describe golden decoded comparison fails on missing ids.

**Validate:** `mix test test/gamio/analysis/catalog_test.exs test/gamio/commands/describe_test.exs test/gamio/commands/analyze_test.exs && mix credo --strict`

**Expect:** exit 0, 0 failures. Credo's last line reads `found no issues.`

**If it fails:** an analysis entry order mismatch means `@analyses` order must
match sorted id; if the describe golden fails on a parameter default, the
limit default is 10 not 100.

### Step 17 — Analyses default to dependency edge kinds

**Covers:** AC4 (associations stay separate from cross-references), AC7

**Files:**
- edit `lib/gamio/analysis/params.ex`
- edit `lib/gamio/analysis/coupling_hubs.ex`
- edit `lib/gamio/analysis/coupling_cycles.ex`
- edit `lib/gamio/analysis/boundaries_namespace_leaks.ex`
- edit `lib/gamio/analysis/hygiene_dead_candidates.ex`
- edit `test/gamio/analysis/params_test.exs`
- edit `test/gamio/analysis/coupling_cycles_test.exs`
- edit `test/golden/describe.json`

**Do:**
1. Run `grep -rln "default: every kind the run declares." lib test`. Every
   file it prints must be in the **Files** list above; if one is not, stop
   and report.
2. Add to `Gamio.Analysis.Params`, exactly:

```elixir
  @doc """
  Parses `edge_kinds` like `edge_kinds/3`, but when the key is absent it
  selects only the kinds whose `"dependency"` is not `false`.
  """
  @spec dependency_kinds(map(), String.t(), [map()]) ::
          {:ok, [String.t()]} | {:error, String.t()}
  def dependency_kinds(params, analysis_id, edge_kind_records) do
    if Map.has_key?(params, "edge_kinds") do
      edge_kinds(params, analysis_id, Enum.map(edge_kind_records, & &1["name"]))
    else
      {:ok,
       edge_kind_records
       |> Enum.reject(&(&1["dependency"] == false))
       |> Enum.map(& &1["name"])
       |> Enum.uniq()
       |> Enum.sort()}
    end
  end
```

3. In `coupling_hubs.ex`, `coupling_cycles.ex`,
   `boundaries_namespace_leaks.ex` and `hygiene_dead_candidates.ex`: in
   `run/2`, replace the call `Params.edge_kinds(params, ID, NAMES)` with
   `Params.dependency_kinds(params, ID, data["edge_kinds"])`, keeping the
   same `ID` argument. In `describe/0`, replace the description text
   `Edge kinds to include; default: every kind the run declares.` with
   `Edge kinds to include; default: every kind the run declares as a
   dependency.` (one line). Do not change `coupling_compile_time_chains.ex`:
   it already selects compile-time kinds only.
4. In `test/golden/describe.json`, replace every
   `"Edge kinds to include; default: every kind the run declares."` with
   `"Edge kinds to include; default: every kind the run declares as a dependency."`
   (four occurrences).
5. Add to `test/gamio/analysis/params_test.exs`:

```elixir
  test "dependency_kinds/3 selects dependency kinds by default and any declared kind by name" do
    kinds = [
      %{"name" => "remote_call"},
      %{"name" => "ecto_assoc", "dependency" => false},
      %{"name" => "macro", "dependency" => true}
    ]

    assert Params.dependency_kinds(%{}, "a.id", kinds) == {:ok, ["macro", "remote_call"]}

    assert Params.dependency_kinds(%{"edge_kinds" => ["ecto_assoc"]}, "a.id", kinds) ==
             {:ok, ["ecto_assoc"]}

    assert Params.dependency_kinds(%{"edge_kinds" => ["bogus"]}, "a.id", kinds) ==
             Params.edge_kinds(%{"edge_kinds" => ["bogus"]}, "a.id", ["ecto_assoc", "macro", "remote_call"])
  end
```

6. Add to `test/gamio/analysis/coupling_cycles_test.exs` (alias
   `Gamio.Test.AnalysisData` is already present):

```elixir
  test "non-dependency edge kinds form no cycle unless named" do
    base = AnalysisData.sample()

    data = %{
      base
      | "edge_kinds" =>
          base["edge_kinds"] ++
            [%{"language" => "elixir", "name" => "ecto_assoc", "compile_time" => false, "meaning" => "assoc", "dependency" => false}],
        "edges" =>
          base["edges"] ++
            [%{"language" => "elixir", "kind" => "ecto_assoc", "from_unit" => "Shop.Ledger", "from_symbol" => nil, "to_unit" => "Shop.Accounts", "to_symbol" => nil, "file" => "lib/shop/ledger.ex", "line" => 5}]
    }

    {:ok, default} = CouplingCycles.run(data, %{})
    assert Enum.map(default, & &1["metrics"]["members"]) == [["Shop.Accounts", "Shop.Billing"]]

    {:ok, named} = CouplingCycles.run(data, %{"edge_kinds" => ["ecto_assoc", "macro"]})
    assert Enum.map(named, & &1["metrics"]["members"]) == [["Shop.Accounts", "Shop.Ledger"]]
  end
```

   Run `mix format` on the test file after pasting.

**Red check:** before Do.2–Do.3, the params test fails with an undefined
function and the cycles test's default run lists the members
`["Shop.Accounts", "Shop.Billing", "Shop.Ledger"]`.

**Validate:** `mix test test/gamio/analysis test/gamio/commands/describe_test.exs && mix format --check-formatted && mix test && mix credo --strict`

**Expect:** exit 0, 0 failures in both test runs. Credo's last line reads `found no issues.`

**If it fails:** a describe golden mismatch on an `edge_kinds` description
means one of the four replacements in Do.3 or Do.4 is missing. If the
default cycle still holds `Shop.Ledger`, an analysis still calls
`Params.edge_kinds/3` in `run/2`.

### Step 18 — Renderer behaviour and Mermaid implementation

**Covers:** AC8, AC11, AC16

**Files:**
- create `lib/gamio/ports/renderer.ex`
- edit `lib/gamio/render/mermaid.ex`
- edit `test/gamio/render/mermaid_test.exs`

**Do:**
1. Create `lib/gamio/ports/renderer.ex` defining `Gamio.Renderer` with
   `@moduledoc` and `@callback render(map()) :: String.t()`.
2. In `Gamio.Render.Mermaid`: add `@behaviour Gamio.Renderer` and
   `@impl true @spec render(map()) :: String.t()` with
   `def render(data), do: graph(data)`. Keep `graph/1` unchanged.
3. Add to `test/gamio/render/mermaid_test.exs`:
   - `"implements the renderer behaviour by delegating to graph/1"` — build
     the same data map as the first test; assert `Mermaid.render(data) ==
     Mermaid.graph(data)` and `Gamio.Renderer in [Mermaid]` is true by checking
     `Mermaid.module_info(:attributes)[:behaviour]` includes
     `Gamio.Renderer`; assert `Gamio.Renderer.behaviour_info(:callbacks) ==
     [render: 1]`.

**Red check:** before Do.1–Do.2, the new test fails with an undefined
behaviour.

**Validate:** `mix test test/gamio/render/mermaid_test.exs && mix credo --strict`

**Expect:** exit 0, 0 failures. Credo's last line reads `found no issues.`

**If it fails:** if `behaviour_info/1` returns a different key, the callback
is `render/1`; keep that arity.

### Step 19 — Markdown renderer

**Covers:** AC8, AC11, AC16

**Files:**
- create `lib/gamio/render/markdown.ex`
- create `test/gamio/render/markdown_test.exs`

**Do:**
1. Write `Gamio.Render.MarkdownTest` with:
   - `"render/1 renders a report document with header, graph, ecto graph and
     sections"`: construct this document map in the test:

```elixir
document = %{
  "profile" => "overview",
  "scope" => nil,
  "run" => %{"id" => 1, "root" => "/tmp/r", "git_sha" => "abc123"},
  "graph" => %{
    "nodes" => [%{"language" => "elixir", "name" => "Shop.Accounts"},
      %{"language" => "elixir", "name" => "Shop.Billing"}],
    "edges" => [%{"language" => "elixir", "kind" => "remote_call",
      "from_unit" => "Shop.Accounts", "to_unit" => "Shop.Billing",
      "count" => 1, "file" => "lib/a.ex", "line" => 2}],
    "total_nodes" => 2
  },
  "ecto_graph" => %{
    "nodes" => [%{"language" => "elixir", "name" => "Shop.Post"}],
    "edges" => [],
    "total_nodes" => 1
  },
  "sections" => [
    %{"id" => "size.largest_modules", "question" => "Where is the bulk of the code?",
      "status" => "ok", "message" => nil,
      "findings" => [%{
        "id" => "size.largest_modules:Shop.Accounts", "severity" => "high",
        "title" => "Large module", "subject" => "Shop.Accounts",
        "metrics" => %{"loc" => 20, "symbols" => 2},
        "evidence" => [%{"file" => "lib/a.ex", "line" => 1}],
        "rationale" => "Ranked by lines of code; 20 lines across 2 symbols."
      }]},
    %{"id" => "data.ecto_graph", "question" => "How are Ecto schemas associated?",
      "status" => "missing", "message" => "This run has no Ecto association data. Run gamio collect with --phases ecto.",
      "findings" => []}
  ]
}
```

     Assert `Markdown.render(document)` equals the exact string:

````markdown
# Gamio report: overview

- Run: 1
- Root: /tmp/r
- Git SHA: abc123
- Scope: all

## Dependency graph

```mermaid
flowchart LR
  n0["Shop.Accounts"]
  n1["Shop.Billing"]
  n0 -->|remote_call| n1
```

## Ecto association graph

```mermaid
flowchart LR
  n0["Shop.Post"]
```

## size.largest_modules

Question: Where is the bulk of the code?

### Large module: Shop.Accounts

- Severity: high
- ID: size.largest_modules:Shop.Accounts
- Metrics: loc=20, symbols=2
- Evidence: lib/a.ex:1
- Rationale: Ranked by lines of code; 20 lines across 2 symbols.

## data.ecto_graph

Question: How are Ecto schemas associated?

Not collected: This run has no Ecto association data. Run gamio collect with --phases ecto.
````

     This string has no trailing newline.
   - `"render/1 prints the truncation line under a cut graph"`: the same
     document with `"graph"` holding only the `Shop.Accounts` node, no
     edges and `"total_nodes" => 3`; assert the text contains
     `"flowchart LR\n  n0[\"Shop.Accounts\"]\n```\n\nGraph truncated: showing 1 of 3 units.\n\n## Ecto association graph"`.
   - `"render/1 renders a scoped header and no findings"`: document with
     scope `"Shop"`, `ecto_graph` nil, one section status ok findings []; assert
     it contains `- Scope: Shop`, contains
     `## size.largest_modules\n\nQuestion: Where is the bulk of the code?\n\nNo findings.`
     and does not contain `Ecto association graph`.
   - `"render/1 formats list, map and nil metric values deterministically"`:
     finding metrics `%{"members" => ["A", "B"], "meta" => %{"b" => 1, "a"
     => nil}, "size" => 2}` expects `- Metrics: members=[A, B], meta={a=null,
     b=1}, size=2`.
   - `"findings/1 renders an analysis result as a Markdown document"`: feed
     `%{"run_id" => 1, "analysis" => "size.largest_modules", "findings" =>
     [finding]}` (same finding map) and assert exact:

```markdown
# Analysis: size.largest_modules

- Run: 1

## Large module: Shop.Accounts

- Severity: high
- ID: size.largest_modules:Shop.Accounts
- Metrics: loc=20, symbols=2
- Evidence: lib/a.ex:1
- Rationale: Ranked by lines of code; 20 lines across 2 symbols.
```

     and for empty findings assert body ends `\n\nNo findings.`.
   - `"implements the renderer behaviour"`: `render/1` arity 1 and behaviour
     includes `Gamio.Renderer`.
2. Create `lib/gamio/render/markdown.ex` defining `Gamio.Render.Markdown`
   with `@behaviour Gamio.Renderer`, `@moduledoc`, and public functions with
   `@doc`/`@spec`:
   - `render(map()) :: String.t()` renders a report document map:
     header lines from `"profile"`, `"run"["id"]`, `"root"`, `"git_sha"`,
     scope (`"all"` when nil else value); blank line; `## Dependency graph`
     blank line; fenced Mermaid block ` ```mermaid\n` + `Mermaid.graph(graph)`
     + `\n````; when `length(graph["nodes"]) < graph["total_nodes"]` add a
     blank line and `Graph truncated: showing N of M units.` (N is the node
     count, M is `total_nodes`); when `document["ecto_graph"]` is a map add
     blank line, `## Ecto association graph`, blank line, fenced Mermaid
     block with `Mermaid.graph(ecto_graph)` and the same truncation rule;
     for each section in `"sections"` order add
     blank line, `## <id>`, blank line, `Question: <question>`, blank line,
     then body:
     - status `"missing"` -> `Not collected: <message>`;
     - findings `[]` -> `No findings.`;
     - otherwise for each finding emit block with blank line separation:
       `### <title>: <subject>`, blank, `- Severity: <severity>`, `- ID:
       <id>`, `- Metrics: <formatted>`, `- Evidence: <formatted>`, `-
       Rationale: <rationale>`.
     Join lines with `"\n"` and return no trailing newline. `format_value`:
     binary as is; integer `Integer.to_string/1`; boolean `"true"`/`"false"`;
     nil `"null"`; list `"[" <> Enum.join(map(&format_value/1, list), ", ")
     <> "]"`; map `"{" <> sorted key=value pairs with `format_value` joined
     `", "` <> "}"`; other `inspect/1`. Metrics `"key=value"` over sorted
     string keys joined `", "`. Evidence entries `file` when `line` is nil
     else `file <> ":" <> Integer.to_string(line)`, joined `", "`, empty
     `"none"`.
   - `findings(map()) :: String.t()` renders an analysis result map: same
     finding block formatting; header `# Analysis: <analysis>`, blank, `-
     Run: <run_id>`; when findings [] add blank line and `No findings.`;
     otherwise one block per finding.

**Red check:** before Do.2, the test file fails with an undefined module.

**Validate:** `mix test test/gamio/render/markdown_test.exs && mix credo --strict`

**Expect:** exit 0, 0 failures. Credo's last line reads `found no issues.`

**If it fails:** a missing blank line in the exact string means `Enum.join`
of list blocks without `""`; build sections as lists of lines joined with
`"\n"` and join blocks with `"\n\n"`. If only the `n0 -->|...| n1` lines differ,
feature 003 changed `Mermaid.graph/1`'s edge format: stop and report.

### Step 20 — Table renderer

**Covers:** AC16

**Files:**
- create `lib/gamio/render/table.ex`
- create `test/gamio/render/table_test.exs`

**Do:**
1. Write `Gamio.Render.TableTest` with:
   - `"render/1 renders findings as a pipe-separated plain-text table"`:
     result map with analysis `"coupling.cycles"`, run_id 1, findings
     containing one finding with severity `"low"`, id `"coupling.cycles:A,B"`,
     subject `"A, B"`, title `"Dependency cycle"`, rationale `"Then\nthis"`;
     assert exact output equals:

```
SEVERITY | ID | SUBJECT | TITLE | RATIONALE
--- | --- | --- | --- | ---
low | coupling.cycles:A,B | A, B | Dependency cycle | Then this
```

   - `"render/1 renders only the header and separator for empty findings"`:
     result with `"findings" => []`; assert exact output equals
     `"SEVERITY | ID | SUBJECT | TITLE | RATIONALE\n--- | --- | --- | --- | ---"`.
   - `"render/1 replaces carriage returns and newlines in cells with
     spaces"`: rationale `"a\r\nb"` renders `"a  b"` (two spaces, one for
     each replaced character).
   - `"implements the renderer behaviour"`: `Table.module_info(:attributes)
     [:behaviour]` includes `Gamio.Renderer` and `render/1` exists.
2. Create `lib/gamio/render/table.ex` defining `Gamio.Render.Table` with
   `@behaviour Gamio.Renderer`, `@moduledoc`, `@doc`, `@spec render(map()) ::
   String.t()` and `@impl true` on `render/1`:
   output lines are the literal header line `SEVERITY | ID | SUBJECT | TITLE
   | RATIONALE`, the literal separator line `--- | --- | --- | --- | ---`,
   then one line per finding in order: cells `severity`, `id`, `subject`,
   `title`, `rationale` each converted with `to_string/1` when not nil (nil
   becomes `""`) and with `"\r"` replaced by `" "` then `"\n"` replaced by
   `" "`; join cells with `" | "`. Join all lines with `"\n"` and return no
   trailing newline. The finding keys are the same seven-field finding maps
   as JSON.

**Red check:** before Do.2, the test file fails with an undefined module.

**Validate:** `mix test test/gamio/render/table_test.exs && mix format --check-formatted && mix test && mix credo --strict`

**Expect:** exit 0, 0 failures. The full `mix test` run reports `0 failures`. Credo's last line reads `found no issues.`

**If it fails:** if a rationale cell keeps a newline, replace `"\r"` and
`"\n"` separately as specified; if the separator row differs, copy the exact
literal from Do.2.

### Step 21 — Pure report builder

**Covers:** AC8, AC11, AC14

**Files:**
- create `lib/gamio/domain/report.ex`
- create `test/gamio/domain/report_test.exs`

**Do:**
1. `Gamio.Report` composes a document from data only. It does not call
   analyses (the `report` command does, Step 22), so `lib/gamio/domain/`
   keeps depending on nothing outward. Write `Gamio.ReportTest` (`use
   ExUnit.Case, async: true`, aliases `Gamio.Report`,
   `Gamio.Test.AnalysisData`) with these tests:
   - `"build/5 composes the document with a collapsed dependency graph"`:
     `run = %{"id" => 1, "root" => "/tmp/r", "git_sha" => "abc123"}`;
     `doc = Report.build("overview", nil, run,
     AnalysisData.sample_with_imports(), [])`; assert `doc["profile"] ==
     "overview"`, `doc["scope"] == nil`, `doc["run"] == run`,
     `doc["sections"] == []`, `doc["ecto_graph"] == nil`,
     `doc["graph"]["total_nodes"] == 4`, node names
     `["Shop.Accounts", "Shop.Accounts.Internal.Cache", "Shop.Billing",
     "Shop.Ledger"]`, and `doc["graph"]["edges"]` equals exactly:

```elixir
[
  %{"language" => "elixir", "kind" => "remote_call", "from_unit" => "Shop.Accounts", "to_unit" => "Shop.Billing", "count" => 1, "file" => "lib/shop/accounts.ex", "line" => 8},
  %{"language" => "elixir", "kind" => "macro", "from_unit" => "Shop.Accounts", "to_unit" => "Shop.Ledger", "count" => 1, "file" => "lib/shop/accounts.ex", "line" => 9},
  %{"language" => "elixir", "kind" => "macro", "from_unit" => "Shop.Billing", "to_unit" => "Shop.Accounts", "count" => 1, "file" => "lib/shop/billing.ex", "line" => 7},
  %{"language" => "elixir", "kind" => "remote_call", "from_unit" => "Shop.Billing", "to_unit" => "Shop.Accounts", "count" => 1, "file" => "lib/shop/billing.ex", "line" => 6},
  %{"language" => "elixir", "kind" => "remote_call", "from_unit" => "Shop.Billing", "to_unit" => "Shop.Accounts.Internal.Cache", "count" => 1, "file" => "lib/shop/billing.ex", "line" => 10}
]
```

     (the `ecto_assoc` edge is absent because its kind has `"dependency"
     => false`).
   - `"build/5 collapses repeated references into one edge with a count"`:
     on a copy of `AnalysisData.sample()` whose `"edges"` also hold a
     second `remote_call` from `Shop.Accounts` to `Shop.Billing` at
     `lib/shop/accounts.ex` line 3, the Accounts→Billing `remote_call`
     edge has `"count" => 2`, `"file" => "lib/shop/accounts.ex"`,
     `"line" => 3`.
   - `"build/5 keeps at most 100 nodes, ranked by edge count"`: snapshot
     `%{"edge_kinds" => [%{"language" => "elixir", "name" =>
     "remote_call"}], "units" => units, "edges" => [edge]}` where `units`
     are 101 maps `%{"language" => "elixir", "name" => name}` for names
     `"U000"` … `"U100"` (`String.pad_leading(Integer.to_string(i), 3,
     "0")`) and `edge` is a `remote_call` from `"U050"` to `"U100"` at
     `"lib/u.ex"` line 1; assert `length(doc["graph"]["nodes"]) == 100`,
     `doc["graph"]["total_nodes"] == 101`, `"U100"` is kept, `"U099"` is
     dropped, and the one edge is kept.
   - `"build/5 draws the Ecto graph from an ok data.ecto_graph section"`:
     `section = %{"id" => "data.ecto_graph", "question" => "How are Ecto
     schemas associated?", "status" => "ok", "message" => nil, "total" =>
     1, "findings" => [finding]}` where `finding` is the finding map
     written out in Step 15's first test; `doc = Report.build("overview",
     nil, run, AnalysisData.sample_with_imports(), [section])`; assert
     `doc["ecto_graph"] == %{"nodes" => [%{"language" => "elixir", "name"
     => "Shop.Accounts"}, %{"language" => "elixir", "name" =>
     "Shop.Billing"}], "edges" => [%{"language" => "elixir", "kind" =>
     "association", "from_unit" => "Shop.Accounts", "to_unit" =>
     "Shop.Billing", "count" => 1, "file" => "lib/shop/accounts.ex", "line"
     => 8}], "total_nodes" => 2}`; with profile `"risk"` the same call
     gives `doc["ecto_graph"] == nil`; with the section's status
     `"missing"` it gives `nil`.
   - `"build/5 filters graph nodes by namespace scope"`: scope
     `"Shop.Accounts"` keeps nodes `Shop.Accounts` and
     `Shop.Accounts.Internal.Cache` only, and no edge (no dependency edge
     joins those two).
2. Create `lib/gamio/domain/report.ex` defining `Gamio.Report` with
   `@moduledoc` and one public function with `@doc` and
   `@spec build(String.t(), String.t() | nil, map(), map(), [map()]) ::
   map()`. Numbered behaviour:
   1. Scope test (private, same dot-boundary rule as feature 004):
      `in_scope?(_name, nil)` is true; otherwise `name == scope or
      String.starts_with?(name, scope <> ".")`.
   2. Dependency kinds: the set of `{language, name}` of
      `snapshot["edge_kinds"]` whose `"dependency"` is not `false`.
   3. Graph nodes: units in scope, as `%{"language" => ..., "name" =>
      ...}`, uniq. Graph edges: snapshot edges whose `{language, kind}` is
      a dependency kind and whose `{language, from_unit}` and `{language,
      to_unit}` are both nodes; group them by `{language, from_unit,
      to_unit, kind}`; each group becomes `%{"language", "kind",
      "from_unit", "to_unit", "count" => group size, "file", "line"}` with
      `file`/`line` of the group's first edge sorted by `{file, line ||
      0}`.
   4. Cap (private `cap/1`, also used in 5): when there are more than 100
      nodes, rank them by the number of collapsed edges that touch them
      (descending), then by `{language, name}`; keep the first 100; keep
      only edges whose two endpoints are kept. Return `%{"nodes" => kept
      nodes sorted by {language, name}, "edges" => kept edges sorted by
      {language, from_unit, to_unit, kind}, "total_nodes" => node count
      before the cap}`.
   5. Ecto graph: only when `profile == "overview"` and `sections` holds a
      section with `"id" == "data.ecto_graph"`, `"status" == "ok"` and a
      non-empty `"findings"` list. Take the first finding's
      `metrics["nodes"]` and `metrics["edges"]`. Each node name becomes
      `%{"language" => language, "name" => name}` where `language` is the
      `"language"` of the snapshot unit with that name (`nil` when none).
      Each edge becomes `%{"language" => language of its from_unit,
      "kind" => "association", "from_unit", "to_unit", "count" => 1,
      "file", "line"}`. Pass both lists through `cap/1`. Otherwise `nil`.
   6. Return `%{"profile" => profile, "scope" => scope, "run" => run,
      "graph" => graph, "ecto_graph" => ecto_graph, "sections" =>
      sections}`. No file, process, shell or evaluation call; no call into
      `Gamio.Analysis.*`.

**Red check:** before Do.2, the test fails with an undefined module.

**Validate:** `mix test test/gamio/domain/report_test.exs && mix credo --strict`

**Expect:** exit 0, 0 failures. Credo's last line reads `found no issues.`

**If it fails:** if the `ecto_assoc` edge appears in the graph, step Do.2.2
ignored `"dependency" => false`; if `"U100"` is dropped, the cap sorted by
name before degree.

### Step 22 — Report command, API dispatch and CLI text output

**Covers:** AC8, AC11, AC14, AC15

**Files:**
- create `lib/gamio/commands/report.ex`
- edit `lib/gamio/api.ex`
- edit `lib/gamio/interface/cli.ex`
- create `test/gamio/commands/report_test.exs`
- edit `test/gamio/interface/cli_test.exs`
- edit `lib/gamio/render/markdown.ex`
- edit `test/gamio/render/markdown_test.exs`
- create `test/golden/report_boundaries.md`

**Do:**
1. Create `test/golden/report_boundaries.md` with exactly this content and
   one final newline. It is written by hand from the imports fixture
   (Step 1): one group and no group edges (no `boundaries.cross_app`
   finding), no `Internal` segment (no namespace leak), and one cycle
   `Shop.Accounts`/`Shop.Billing` built from the two `remote_call` edges;
   the `ecto_assoc` edge is not a dependency, so it is neither drawn nor
   part of a cycle.

````markdown
# Gamio report: boundaries

- Run: 1
- Root: /tmp/gamio-imports-root
- Git SHA: abc123
- Scope: all

## Dependency graph

```mermaid
flowchart LR
  n0["Shop.Accounts"]
  n1["Shop.Billing"]
  n2["Shop.Comment"]
  n3["Shop.Post"]
  n0 -->|remote_call| n1
  n1 -->|remote_call| n0
```

## boundaries.cross_app

Question: Which group edges break the allowed layering?

No findings.

## boundaries.namespace_leaks

Question: Where does outside code call into Foo.Internal.*?

No findings.

## coupling.cycles

Question: Which modules form cycles, and what layering avoids them?

### Dependency cycle: Shop.Accounts, Shop.Billing

- Severity: low
- ID: coupling.cycles:Shop.Accounts,Shop.Billing
- Metrics: break_edges=[{file=lib/shop/accounts.ex, from=Shop.Accounts, kind=remote_call, line=8, to=Shop.Billing}], break_edges_total=1, evidence_total=2, layering=[Shop.Accounts, Shop.Billing], members=[Shop.Accounts, Shop.Billing], size=2
- Evidence: lib/shop/accounts.ex:8, lib/shop/billing.ex:5
- Rationale: These 2 modules form a cycle. Suggested layering (dependencies first): Shop.Accounts, Shop.Billing. Removing the 1 reference(s) in break_edges, each from an earlier module to a later one, breaks the cycle.
````

2. Write `Gamio.Commands.ReportTest` (`use ExUnit.Case`, aliases
   `Gamio.Interface.CLI`, `Gamio.Test.{AnalysisData, Exploration,
   Sandbox}`) with helpers `seed` (fresh dir + db +
   `Exploration.seed_imports(db)`), `call(db, dir, args, extra \\ %{})`
   (calls `Gamio.API.run("report", args, Map.merge(%{"cwd" => dir, "db" =>
   db, "run" => "1"}, extra))`) and `snapshot` (the db file bytes). Tests:
   - `"report answers JSON by default with the whole Markdown document"`:
     `CLI.run(["report", "--profile", "boundaries", "--db", db, "--run",
     "1"])` returns `{json, 0}`; `Jason.decode!(json)` equals `%{"ok" =>
     true, "data" => %{"run_id" => 1, "profile" => "boundaries",
     "markdown" => String.trim_trailing(File.read!("test/golden/report_boundaries.md"), "\n")}}`.
   - `"report --format md prints the raw Markdown"`: `CLI.run(["report",
     "--profile", "boundaries", "--format", "md", "--db", db, "--run",
     "1"])` returns `{text, 0}` with `text <> "\n" ==
     File.read!("test/golden/report_boundaries.md")`; `Jason.decode(text)`
     returns `{:error, _}`.
   - `"report risk renders the untested-complexity section"`: `call(db,
     dir, [], %{"profile" => "risk", "format" => "md"})` returns `{:ok,
     %{text: text}}`; section headings appear in the order
     `## risk.untested_complexity`, `## complexity.hotspots`,
     `## coupling.hubs`, `## hygiene.undocumented_public`,
     `## hygiene.dead_candidates`; `text` contains exactly:

```markdown
## risk.untested_complexity

Question: Which code is complex and poorly covered?

### Complex function with poor coverage: Shop.Accounts.create_user/1

- Severity: medium
- ID: risk.untested_complexity:Shop.Accounts.create_user/1
- Metrics: complexity=8, covered_lines=2, evidence_total=1, relevant_lines=8, risk_score=48, uncovered_lines=6
- Evidence: lib/shop/accounts.ex:4
- Rationale: Cyclomatic complexity 8; 2 of 8 lines covered (6 uncovered); risk score 48.

### Complex function with poor coverage: Shop.Billing.charge/2

- Severity: low
- ID: risk.untested_complexity:Shop.Billing.charge/2
- Metrics: complexity=6, covered_lines=5, evidence_total=1, relevant_lines=8, risk_score=18, uncovered_lines=3
- Evidence: lib/shop/billing.ex:3
- Rationale: Cyclomatic complexity 6; 5 of 8 lines covered (3 uncovered); risk score 18.

## complexity.hotspots
```

   - `"report overview draws the Ecto graph and ends with its section"`:
     `call(db, dir, [], %{"profile" => "overview", "format" => "md"})`;
     the text contains

````markdown
## Ecto association graph

```mermaid
flowchart LR
  n0["Shop.Comment"]
  n1["Shop.Post"]
  n1 -->|association| n0
```
````

     and ends with exactly:

```markdown
## data.ecto_graph

Question: How are Ecto schemas associated?

### Ecto association graph: Ecto schema graph

- Severity: low
- ID: data.ecto_graph
- Metrics: edges=[{file=lib/shop/post.ex, from_unit=Shop.Post, line=6, to_unit=Shop.Comment}], evidence_total=1, nodes=[Shop.Comment, Shop.Post]
- Evidence: lib/shop/post.ex:6
- Rationale: 2 Ecto schema modules connected by 1 association edges of kind ecto_assoc.
```

   - `"sections/3 runs the profile analyses in fixed order and caps each
     at its default limit"`: `Gamio.Commands.Report.sections("overview",
     nil, AnalysisData.sample_with_imports())` returns six maps whose
     `"id"`s are `["size.largest_modules", "complexity.hotspots",
     "coupling.hubs", "coupling.cycles", "coupling.compile_time_chains",
     "data.ecto_graph"]`, every `"status"` is `"ok"`, and every section has
     `length(findings) <= 100` and `"total" >= length(findings)`;
     `sections("boundaries", nil, data)` ids are
     `["boundaries.cross_app", "boundaries.namespace_leaks",
     "coupling.cycles"]`; `sections("risk", nil, data)` ids are
     `["risk.untested_complexity", "complexity.hotspots",
     "coupling.hubs", "hygiene.undocumented_public",
     "hygiene.dead_candidates"]`.
   - `"report applies scope and repeating it is deterministic"`: scope
     `"Shop.Accounts"` with `--format md` returns text containing `- Scope:
     Shop.Accounts` and not containing `Shop.Billing"]`; two calls return
     equal text.
   - `"missing imported data renders a not-collected note"`: a second db
     seeded with `Exploration.seed(db)` (no coverage or Ecto phases); risk
     with `--format md` exits 0 and contains `Not collected: This run has
     no coverage data. Run gamio collect with --coverage PATH.\n\n##
     complexity.hotspots`; overview contains `Not collected: This run has
     no Ecto association data. Run gamio collect with --phases ecto.` and
     does not contain `## Ecto association graph`.
   - `"invalid input returns the standard errors"`: with the seeded db,
     missing profile returns `{:error, "Option --profile is required;
     choose overview, boundaries or risk."}`; profile `"nope"` returns
     `{:error, ~s{Option --profile must be overview, boundaries or risk,
     got "nope".}}`; format `"html"` returns `{:error, "Option --format
     expects json or md."}`; extra positional arg returns `Command
     "report" takes no arguments.`; `--scope ""` returns `Option --scope
     needs a non-empty string.`; unknown option `bogus` returns the message
     `Options.validate/3` gives for it (assert equality with that call);
     run `"9"` returns `The store at #{db} has no run 9. Run gamio runs to
     list them.`; a missing store path returns `No store at #{missing}.
     Run gamio collect first.`; after each error the db snapshot is
     unchanged.
   - `"report leaves the store unchanged and writes nothing"`: snapshot
     and directory listing before and after two calls are equal.
3. Create `lib/gamio/commands/report.ex` defining `Gamio.Commands.Report`
   with `@moduledoc`, and these public functions with `@doc` and `@spec`:
   - `sections(String.t(), String.t() | nil, map()) :: [map()]`: the
     profile table is a module attribute, exactly:

```elixir
  @profiles %{
    "overview" => [SizeLargestModules, ComplexityHotspots, CouplingHubs, CouplingCycles, CouplingCompileTimeChains, DataEctoGraph],
    "boundaries" => [BoundariesCrossApp, BoundariesNamespaceLeaks, CouplingCycles],
    "risk" => [RiskUntestedComplexity, ComplexityHotspots, CouplingHubs, HygieneUndocumentedPublic, HygieneDeadCandidates]
  }
```

     (aliases under `Gamio.Analysis`). For each module in order call
     `module.run(snapshot, params)` with `params = %{}` when scope is nil,
     else `%{"scope" => scope}`. `limit` is the `"default"` of the
     parameter named `"limit"` in `module.describe()["parameters"]`, or
     `100` when there is none (the rule feature 004's `analyze` uses).
     `{:ok, findings}` becomes `%{"id" => module.id(), "question" =>
     module.describe()["question"], "status" => "ok", "message" => nil,
     "total" => length(findings), "findings" => Enum.take(findings,
     limit)}`; `{:error, message}` becomes the same keys with status
     `"missing"`, the message, total `0` and findings `[]`.
   - `run([String.t()], map(), keyword()) :: {:ok, map()} | {:error,
     String.t()}`:
     1. `Options.validate(opts, "report", ["profile", "scope", "format",
        "run", "db"])`; `Read.no_args(args, "report")`.
     2. Profile: absent → `Option --profile is required; choose overview,
        boundaries or risk.`; in `["overview", "boundaries", "risk"]` → ok;
        other → `Option --profile must be overview, boundaries or risk, got
        "#{value}".`.
     3. Format: absent or `"json"` → `"json"`; `"md"` → `"md"`; other →
        `Option --format expects json or md.`.
     4. Scope: absent → `nil`; `""` → `Option --scope needs a non-empty
        string.`; other string → itself.
     5. `Read.context(opts, adapters)`, `Read.resolve_run(opts, adapters,
        ctx)`, `adapters[:store].analysis_data(ctx, run["id"])`.
     6. `markdown = Gamio.Render.Markdown.render(Gamio.Report.build(profile,
        scope, run, snapshot, sections(profile, scope, snapshot)))`.
     7. Format `"json"` → `{:ok, %{data: %{"run_id" => run["id"],
        "profile" => profile, "markdown" => markdown}, warnings: []}}`;
        `"md"` → `{:ok, %{text: markdown, warnings: []}}`.
4. In `Gamio.Render.Markdown.render/1` (Step 19), after a section's
   `Question:` line and before its findings, when `section["total"]` is
   an integer greater than `length(section["findings"])`, add a blank
   line and `Showing N of M findings.`. Add this case to
   `test/gamio/render/markdown_test.exs`: a section with `"total" => 3`
   and one finding renders `Showing 1 of 3 findings.`.
5. In `lib/gamio/api.ex`: alias `Report` and add a `"report"` clause calling
   `Report.run(args, opts, @adapters)` with the same `"cwd"` check as the
   other commands; update `@moduledoc` to name `report`.
6. In `lib/gamio/interface/cli.ex`: in `run/1`, add a clause before the
   `%{data: data, warnings: warnings}` branch:
   `{:ok, %{text: text, warnings: _}} -> {text, 0}`. Update `@doc` to state
   that a text result (`%{text: ...}`, only from an explicit text
   `--format`) is returned verbatim without JSON encoding. `main/1` keeps
   `IO.puts/1`, which adds the final newline.
7. Add to `test/gamio/interface/cli_test.exs`:
   - `"report errors stay JSON with status 1"`: `CLI.run(["report",
     "--profile", "nope"])` returns `{json, 1}` where `Jason.decode!(json)`
     equals `%{"ok" => false, "error" => ~s{Option --profile must be
     overview, boundaries or risk, got "nope".}}`.

**Red check:** before Do.3–Do.6, `Gamio.API.run("report", ...)` returns the
unknown-command error and the CLI text branch is absent.

**Validate:** `mix test test/gamio/commands/report_test.exs test/gamio/interface/cli_test.exs test/gamio/render/markdown_test.exs && mix credo --strict`

**Expect:** exit 0, 0 failures. Credo's last line reads `found no issues.`

**If it fails:** if `CLI.run` returns JSON around Markdown for `--format
md`, the `%{text: text}` clause sits after the `%{data: ...}` clause. If
the boundaries golden differs only in the `coupling.cycles` block, compare
it with feature 004's `coupling.cycles` test expectation and stop and
report. If the risk section shows one finding, `sections/3` used a limit
of 1; the default comes from `describe/0`.

### Step 23 — Analyze formats `md` and `table`

**Covers:** AC16

**Files:**
- edit `lib/gamio/commands/analyze.ex`
- edit `test/gamio/commands/analyze_test.exs`

**Do:**
1. In `Gamio.Commands.Analyze`:
   - Format validation accepts absent, `"json"`, `"md"` and `"table"`; any
     other value returns `{:error, "Option --format expects json, md or
     table."}`.
   - Keep the existing JSON success result (with `"findings"`, `"total"`
     and `"truncated"`, feature 004) when format is absent or `"json"`. JSON
     stays the default; text is printed only on request.
   - Let `kept = Enum.take(findings, limit)` (the same limited list the JSON
     answer holds). When format is `"md"` return `{:ok, %{text:
     Gamio.Render.Markdown.findings(%{"run_id" => run["id"], "analysis" =>
     id, "findings" => kept}), warnings: []}}`; when `"table"` return `{:ok,
     %{text: Gamio.Render.Table.render(%{"run_id" => run["id"], "analysis"
     => id, "findings" => kept}), warnings: []}}`.
2. Update `test/gamio/commands/analyze_test.exs`:
   - In the existing test that asserts `{:error, "Option --format expects
     json."}` for `%{"format" => "md"}`, change the input to `%{"format" =>
     "xml"}` and the expected message to `Option --format expects json, md
     or table.`.
   - Add `"analyze --format md prints a Markdown findings document"`: seed
     exploration; `CLI.run(["analyze", "coupling.cycles", "--format", "md",
     "--db", db, "--run", "1"])`; status 0; text starts
     `# Analysis: coupling.cycles\n\n- Run: 1\n\n## Dependency cycle:
     Shop.Accounts, Shop.Billing, Shop.Inventory`; contains `- Severity:
     medium`, `- Evidence: lib/shop/accounts.ex:7`, and is not JSON.
   - Add `"analyze --format table prints the pipe table"`: same call with
     `--format table`; status 0; first line equals `SEVERITY | ID | SUBJECT |
     TITLE | RATIONALE`; second line equals `--- | --- | --- | --- | ---`;
     third line starts `medium | coupling.cycles:Shop.Accounts,Shop.Billing,
     Shop.Inventory | Shop.Accounts, Shop.Billing, Shop.Inventory |
     Dependency cycle | These 3 modules form a cycle.`; JSON decode fails.
   - Add `"analyze md and table keep errors JSON"`: unknown id with
     `--format md` returns API error unchanged; `CLI.run` returns JSON
     `ok:false` status 1.

**Red check:** before Do.1, the existing test with `--format md` fails
because `md` now succeeds and the new output tests fail on JSON encoding.

**Validate:** `mix test test/gamio/commands/analyze_test.exs && mix format --check-formatted && mix test && mix credo --strict`

**Expect:** exit 0, 0 failures. The full `mix test` run reports `0 failures`. Credo's last line reads `found no issues.`

**If it fails:** if `CLI.run` wraps Markdown in JSON, Step 22's CLI text
branch is missing; if table rows include extra spaces, `Table.render/1`
joins raw cells with `" | "` without padding.

### Step 24 — Pure diff comparator

**Covers:** AC7

**Files:**
- create `lib/gamio/domain/diff.ex`
- create `test/gamio/domain/diff_test.exs`

**Do:**
1. Write `Gamio.DiffTest` (`use ExUnit.Case, async: true`, aliases
   `Gamio.Diff`, `Gamio.Test.Exploration`, `Gamio.Store.SQLite.Reader`) with:
   - `"compare/4 reports added and removed units, cycles and metric deltas"`:
     the signature is `compare(from_data, to_data, from_cycles,
     to_cycles)`. Build `from_data` by seeding a temp db with
     `Exploration.seed_imports(db_a)` and taking `{:ok, from_data} =
     Reader.analysis_data(db_a, 1)`; build `to_data` the same way from
     `Exploration.seed_imports_v2(db_b)`. A private test helper
     `cycles(data)` calls `{:ok, findings} = CouplingCycles.run(data, %{})`
     (alias `Gamio.Analysis.CouplingCycles`) and maps each finding to
     `%{"members" => f["metrics"]["members"], "layering" =>
     f["metrics"]["layering"]}`. Call `Diff.compare(from_data, to_data,
     cycles(from_data), cycles(to_data))` and assert the result equals
     (`edges` counts only dependency kinds, so run 1's `ecto_assoc` edge is
     not counted):

```elixir
%{
  "modules" => %{
    "added" => [%{"language" => "elixir", "name" => "Shop.Inventory"}],
    "removed" => [%{"language" => "elixir", "name" => "Shop.Post"}]
  },
  "cycles" => %{
    "appeared" => [%{"members" => ["Shop.Billing", "Shop.Inventory"],
      "layering" => ["Shop.Billing", "Shop.Inventory"]}],
    "disappeared" => [%{"members" => ["Shop.Accounts", "Shop.Billing"],
      "layering" => ["Shop.Accounts", "Shop.Billing"]}]
  },
  "metrics" => %{
    "units" => %{"from" => 4, "to" => 4, "delta" => 0},
    "symbols" => %{"from" => 3, "to" => 4, "delta" => 1},
    "edges" => %{"from" => 2, "to" => 3, "delta" => 1},
    "unresolved" => %{"from" => 1, "to" => 0, "delta" => -1},
    "lines_of_code" => %{"from" => 46, "to" => 43, "delta" => -3},
    "complexity" => %{"from" => 16, "to" => 18, "delta" => 2},
    "coverage" => %{
      "covered_lines" => %{"from" => 11, "to" => 13, "delta" => 2},
      "relevant_lines" => %{"from" => 26, "to" => 26, "delta" => 0}
    },
    "issues" => %{
      "total" => %{"from" => 3, "to" => 2, "delta" => -1},
      "by_severity" => %{
        "readability" => %{"from" => 1, "to" => 0, "delta" => -1},
        "refactor" => %{"from" => 1, "to" => 1, "delta" => 0},
        "warning" => %{"from" => 1, "to" => 1, "delta" => 0}
      }
    }
  }
}
```

   - `"compare/4 returns null coverage and issues when either run lacks
     them"`: compare `imports_v1` snapshot with `exploration` snapshot (no
     coverage/issues phases) and with a snapshot whose phases omit coverage;
     assert `metrics["coverage"] == nil` and `metrics["issues"] == nil`.
     Compare exploration with itself: modules/cycles empty, all deltas 0,
     coverage/issues nil.
   - `"compare/4 compares cycles by member set, not layering"`: same cycles
     with different layering order produce empty appeared/disappeared;
     appeared/disappeared sorted by members.
2. Create `lib/gamio/domain/diff.ex` defining `Gamio.Diff` with `@moduledoc`
   and `@doc`/`@spec compare(map(), map(), [map()], [map()]) :: map()`:
   1. `units` key sets `{language, name}` for each snapshot; added = in `to`
      not `from`, removed = in `from` not `to`, each sorted by `{language,
      name}` mapped to `%{"language" => language, "name" => name}`.
   2. Cycle lists canonicalised: each entry has `"members"` and `"layering"`
      lists; compare by `"members"`; appeared = to cycles whose members list
      not in from members set, disappeared = from not in to; output entries
      keep the entry map (`%{"members" => ..., "layering" => ...}`), sorted
      by `Enum.join(members, ",")`; dedupe by members key.
   3. Metrics triples with helper `triple(from, to) = %{"from" => from, "to"
      => to, "delta" => to - from}`:
      - `"units"` length of `data["units"]`
      - `"symbols"` length of `data["symbols"]`
      - `"edges"` the number of `data["edges"]` whose `{language, kind}`
        names an edge kind in `data["edge_kinds"]` with `"dependency"` not
        `false`
      - `"unresolved"` length of `data["unresolved"]` (treat missing key as
        `[]`)
      - `"lines_of_code"` sum of unit `"loc"`
      - `"complexity"` sum of symbol `"complexity"` treating nil as 0
      - `"coverage"` when both snapshots have a phase map with `"name" ==
        "coverage"` and `"status" == "ok"`: sum `covered_lines` and
        `relevant_lines` over coverage rows where `"symbol"` is nil (module
        rows); map keys `"covered_lines"` and `"relevant_lines"` to triples;
        otherwise nil
      - `"issues"` when both snapshots have a phase map with `"name" ==
        "credo"` and `"status" == "ok"`: `"total"` = triple(length(issues));
        `"by_severity"` map over sorted union of severity strings in either
        snapshot to triple(count in from, count in to); otherwise nil.
   4. Return `%{"modules" => %{"added" => added, "removed" => removed},
      "cycles" => %{"appeared" => appeared, "disappeared" =>
      disappeared}, "metrics" => metrics}`.

**Red check:** before Do.2, the test file fails with an undefined module.

**Validate:** `mix test test/gamio/domain/diff_test.exs && mix credo --strict`

**Expect:** exit 0, 0 failures. Credo's last line reads `found no issues.`

**If it fails:** a coverage delta counting symbol rows too means the module
row filter `"symbol" == nil` is missing; a cycles appeared list containing a
cycle with only layering changed means comparison used the whole entry
instead of members.

### Step 25 — Diff command and the `gamio help` entries

**Covers:** AC7, AC15, AC16, AC17 (help list)

**Files:**
- create `lib/gamio/commands/diff.ex`
- edit `lib/gamio/api.ex`
- create `test/gamio/commands/diff_test.exs`
- edit `test/golden/help.json` — replace the whole file
- edit `test/gamio/api_test.exs` — the expected command-name list

**Do:**
1. Write `Gamio.Commands.DiffTest` with helpers `seed` (tmp dir, db, seed
   `imports_v1` as run 1 then `imports_v2` as run 2 via
   `Exploration.seed_imports`/`seed_imports_v2`), `call`, `snapshot`:
   - `"diff compares two runs and leaves the store unchanged"`: call
     `Gamio.API.run("diff", [], %{"cwd" => dir, "db" => db, "from" => "1",
     "to" => "2"})`; assert `{:ok, %{data: data, warnings: []}}`; assert
     `data` equals the result map from Step 24 plus `"from" => 1, "to" =>
     2`; assert snapshot unchanged.
   - `"diff reads the same run with zero deltas"`: from 2 to 2; modules and
     cycles empty, metrics all from == to delta 0, coverage/issues present
     because both have data; no store change.
   - `"diff errors name the missing or invalid run options and store"`:
     missing from -> `Option --from is required.`; from `"0"`/`"-1"`/`"abc"`
     -> `Option --from needs a positive integer.`; missing to -> `Option
     --to is required.`; invalid to -> `Option --to needs a positive
     integer.`; unknown option -> existing Options message; extra arg ->
     `Command "diff" takes no arguments.`; run id 9 -> existing Reader no
     run 9 message; missing store -> existing no store message.
   - `"diff CLI prints the standard JSON document"`: `CLI.run(["diff",
     "--from", "1", "--to", "2", "--db", db])` status 0 and decoded
     `data["from"] == 1`, `data["to"] == 2`.
2. Create `lib/gamio/commands/diff.ex` defining `Gamio.Commands.Diff` with
   `@moduledoc` and `run([String.t()], map(), keyword()) :: {:ok, map()} |
   {:error, String.t()}`:
   1. `Options.validate(opts, "diff", ["from", "to", "db"])` and
      `Read.no_args(args, "diff")`.
   2. Parse required positive integers with private `required_id/3`:
      absent -> `Option --#{name} is required.`; value parsed by
      `Integer.parse/1` requiring rest `""` and value > 0 -> integer;
      otherwise -> `Option --#{name} needs a positive integer.` for `"from"`
      and `"to"`.
   3. Build context with `Read.context/2`; resolve both runs with
      `adapters[:store].resolve_run(ctx, from_id)` and `resolve_run(ctx,
      to_id)` (in that order; first error wins).
   4. Load snapshots with `adapters[:store].analysis_data(ctx, run_id)` for
      each run.
   5. Compute cycles for each snapshot with
      `Gamio.Analysis.CouplingCycles.run(snapshot, %{})`; map each finding to
      `%{"members" => finding["metrics"]["members"], "layering" =>
      finding["metrics"]["layering"]}`; an analysis error returns that
      error.
   6. Build result `data = result |> Map.put("from", from_id) |> Map.put("to",
      to_id)` where `result = Gamio.Diff.compare(from_data, to_data,
      from_cycles, to_cycles)`; return `{:ok, %{data: data, warnings: []}}`.
3. In `lib/gamio/api.ex`: alias `Diff` and add a `"diff"` clause calling
   `Diff.run(args, opts, @adapters)` with the same `"cwd"` check as the
   `"describe"` clause; in `@moduledoc` replace
   `All commands are registered: analyze, collect, describe, find, graph, help, ingest, module, query, report and runs;`
   with
   `All commands are registered: analyze, collect, describe, diff, find, graph, help, ingest, module, query, report and runs;`.
4. The help list. `gamio help` must list every command and every option
   that `Options.validate/3` accepts (feature 003). This step brings the
   list up to date for the whole feature: the `collect` options of Step 12,
   the `analyze` formats of Step 23, and the `report` (Step 22) and `diff`
   commands. Options are in name order, as in feature 003.
   1. In `lib/gamio/api.ex`, replace the whole `commands/0` function (from
      `  def commands do` to its closing `  end`; keep its `@doc` and
      `@spec` and the private helpers `command/4`, `option/4`,
      `db_option/0` and `run_option/0`) with:

```elixir
  def commands do
    [
      command(
        "analyze",
        "Run one analysis from the catalog and return its findings with file and line evidence.",
        "gamio analyze ID [--params JSON] [--format json|md|table] [--run ID] [--db PATH]",
        [
          db_option(),
          option(
            "format",
            "json|md|table",
            "json",
            "json prints the JSON document; md and table print Markdown or a text table."
          ),
          option(
            "params",
            "JSON",
            "{}",
            "Analysis parameters as a JSON object; gamio describe lists each analysis's parameters."
          ),
          run_option()
        ]
      ),
      command(
        "collect",
        "Run the language extractors on a clean git repository and store one run.",
        "gamio collect [--root PATH] [--language LANG] [--phases LIST] [--include-deps true|false] [--coverage PATH] [--credo-json PATH] [--db PATH]",
        [
          option(
            "coverage",
            "PATH",
            nil,
            "Erlang cover data file (mix test --cover --export-coverage NAME writes cover/NAME.coverdata); adds the coverage phase (elixir only)."
          ),
          option(
            "credo-json",
            "PATH",
            nil,
            "File written by mix credo --format json; adds the credo phase (elixir only)."
          ),
          db_option(),
          option(
            "include-deps",
            "true|false",
            "false",
            "Also record the facts of dependencies (elixir only)."
          ),
          option(
            "language",
            "LANG",
            nil,
            "Collect only this language; default: every language detected under the root."
          ),
          option(
            "phases",
            "LIST",
            "source,beam,groups,xref",
            "Comma-separated subset of source, beam, groups, xref, coverage, credo, ecto (elixir only). coverage and credo also need their path option; coverage and ecto also record source and groups."
          ),
          option("root", "PATH", "<cwd>", "The project root to collect.")
        ]
      ),
      command(
        "describe",
        "Describe the store tables and columns, the run's edge kinds and the analyses for its languages.",
        "gamio describe [--topic TOPIC] [--run ID] [--db PATH]",
        [
          db_option(),
          run_option(),
          option(
            "topic",
            "TOPIC",
            nil,
            "One of tables, edge_kinds, analyses or table:NAME; default: everything."
          )
        ]
      ),
      command(
        "diff",
        "Compare two runs: units added and removed, cycles that appeared or disappeared, and metric deltas.",
        "gamio diff --from ID --to ID [--db PATH]",
        [
          db_option(),
          option("from", "ID", nil, "Required: the older run id; gamio runs lists them."),
          option("to", "ID", nil, "Required: the newer run id.")
        ]
      ),
      command(
        "find",
        "Find units, symbols, edges or groups of one run with a structured filter, without SQL.",
        "gamio find --entity NAME [--where JSON] [--fields JSON] [--order JSON] [--limit N] [--cursor N] [--run ID] [--db PATH]",
        [
          option(
            "cursor",
            "N",
            "0",
            "Offset of the first row; pass the next value of the previous answer."
          ),
          db_option(),
          option("entity", "NAME", nil, "Required: edges, groups, symbols or units."),
          option(
            "fields",
            "JSON",
            nil,
            "JSON array of field names; default: every field of the entity."
          ),
          option("limit", "N", "100", "Rows per page, 1 to 1000."),
          option(
            "order",
            "JSON",
            nil,
            "JSON array like [\"field\", \"field desc\"]; default: the entity's natural order."
          ),
          run_option(),
          option(
            "where",
            "JSON",
            nil,
            "JSON object mapping a field to a value, or to {\"op\": value} with op eq, ne, lt, lte, gt, gte, like or in."
          )
        ]
      ),
      command(
        "graph",
        "Part of the run's dependency graph as unit nodes and collapsed edges, optionally with Mermaid text.",
        "gamio graph [--scope all|unit:NAME|group:NAME] [--direction out|in|both] [--depth N] [--edge-kinds LIST] [--language LANG] [--limit N] [--mermaid] [--run ID] [--db PATH]",
        [
          db_option(),
          option("depth", "N", "1", "Hops from a unit or group scope, 1 to 5."),
          option(
            "direction",
            "out|in|both",
            "both",
            "Which edges to follow from a unit or group scope."
          ),
          option(
            "edge-kinds",
            "LIST",
            nil,
            "Comma-separated edge kinds; default: every kind the run declares."
          ),
          option(
            "language",
            "LANG",
            nil,
            "Only units of this language; also chooses between units that share a name."
          ),
          option(
            "limit",
            "N",
            "500",
            "Maximum collapsed edges, 1 to 5000; the answer gives total and truncated."
          ),
          option(
            "mermaid",
            nil,
            nil,
            "Flag without a value: add the graph as Mermaid text under the mermaid key."
          ),
          run_option(),
          option("scope", "all|unit:NAME|group:NAME", "all", "The part of the graph to return.")
        ]
      ),
      command(
        "help",
        "List every command with its options. --help after any command prints the same list.",
        "gamio help",
        []
      ),
      command(
        "ingest",
        "Validate one facts file and store it as a new run.",
        "gamio ingest FILE [--root PATH] [--db PATH]",
        [
          db_option(),
          option(
            "root",
            "PATH",
            nil,
            "The project root; default: the root named in the facts file."
          )
        ]
      ),
      command(
        "module",
        "Everything known about one unit: facts, attributes, symbols, collapsed edges, unresolved references and neighbours.",
        "gamio module NAME [--depth N] [--language LANG] [--run ID] [--db PATH]",
        [
          db_option(),
          option("depth", "N", "1", "Neighbour hops, 1 to 3."),
          option(
            "language",
            "LANG",
            nil,
            "Choose units of this language when several languages share a name."
          ),
          run_option()
        ]
      ),
      command(
        "query",
        "Run one read-only SELECT or WITH statement with ? parameters against one run. Start the SQL with SELECT or WITH, not a -- comment; add ORDER BY for stable pages.",
        "gamio query SQL [--params JSON] [--limit N] [--cursor N] [--run ID] [--db PATH]",
        [
          option(
            "cursor",
            "N",
            "0",
            "Offset of the first row; pass the next value of the previous answer."
          ),
          db_option(),
          option("limit", "N", "100", "Rows per page, 1 to 1000."),
          option("params", "JSON", nil, "JSON array of values for the ? placeholders, in order."),
          run_option()
        ]
      ),
      command(
        "report",
        "Compose a profile of analyses and dependency diagrams into one Markdown document.",
        "gamio report --profile overview|boundaries|risk [--scope NAME] [--format json|md] [--run ID] [--db PATH]",
        [
          db_option(),
          option(
            "format",
            "json|md",
            "json",
            "json prints the JSON document with the Markdown under data.markdown; md prints the raw Markdown."
          ),
          option(
            "profile",
            "overview|boundaries|risk",
            nil,
            "Required: the set of analyses to include."
          ),
          run_option(),
          option(
            "scope",
            "NAME",
            nil,
            "Keep units equal to NAME or under NAME followed by a dot."
          )
        ]
      ),
      command(
        "runs",
        "List runs newest first with a stale flag against the current git HEAD.",
        "gamio runs [--limit N] [--db PATH]",
        [db_option(), option("limit", "N", "20", "Maximum runs to list.")]
      )
    ]
  end
```

   2. Replace the whole content of `test/golden/help.json` with exactly
      (one final newline):

```json
{
  "ok": true,
  "data": {
    "commands": [
      {
        "name": "analyze",
        "summary": "Run one analysis from the catalog and return its findings with file and line evidence.",
        "usage": "gamio analyze ID [--params JSON] [--format json|md|table] [--run ID] [--db PATH]",
        "options": [
          {"name": "db", "value": "PATH", "default": "<cwd>/.gamio/facts.db", "description": "The store file."},
          {"name": "format", "value": "json|md|table", "default": "json", "description": "json prints the JSON document; md and table print Markdown or a text table."},
          {"name": "params", "value": "JSON", "default": "{}", "description": "Analysis parameters as a JSON object; gamio describe lists each analysis's parameters."},
          {"name": "run", "value": "ID", "default": "newest", "description": "The run to read; gamio runs lists them."}
        ]
      },
      {
        "name": "collect",
        "summary": "Run the language extractors on a clean git repository and store one run.",
        "usage": "gamio collect [--root PATH] [--language LANG] [--phases LIST] [--include-deps true|false] [--coverage PATH] [--credo-json PATH] [--db PATH]",
        "options": [
          {"name": "coverage", "value": "PATH", "default": null, "description": "Erlang cover data file (mix test --cover --export-coverage NAME writes cover/NAME.coverdata); adds the coverage phase (elixir only)."},
          {"name": "credo-json", "value": "PATH", "default": null, "description": "File written by mix credo --format json; adds the credo phase (elixir only)."},
          {"name": "db", "value": "PATH", "default": "<cwd>/.gamio/facts.db", "description": "The store file."},
          {"name": "include-deps", "value": "true|false", "default": "false", "description": "Also record the facts of dependencies (elixir only)."},
          {"name": "language", "value": "LANG", "default": null, "description": "Collect only this language; default: every language detected under the root."},
          {"name": "phases", "value": "LIST", "default": "source,beam,groups,xref", "description": "Comma-separated subset of source, beam, groups, xref, coverage, credo, ecto (elixir only). coverage and credo also need their path option; coverage and ecto also record source and groups."},
          {"name": "root", "value": "PATH", "default": "<cwd>", "description": "The project root to collect."}
        ]
      },
      {
        "name": "describe",
        "summary": "Describe the store tables and columns, the run's edge kinds and the analyses for its languages.",
        "usage": "gamio describe [--topic TOPIC] [--run ID] [--db PATH]",
        "options": [
          {"name": "db", "value": "PATH", "default": "<cwd>/.gamio/facts.db", "description": "The store file."},
          {"name": "run", "value": "ID", "default": "newest", "description": "The run to read; gamio runs lists them."},
          {"name": "topic", "value": "TOPIC", "default": null, "description": "One of tables, edge_kinds, analyses or table:NAME; default: everything."}
        ]
      },
      {
        "name": "diff",
        "summary": "Compare two runs: units added and removed, cycles that appeared or disappeared, and metric deltas.",
        "usage": "gamio diff --from ID --to ID [--db PATH]",
        "options": [
          {"name": "db", "value": "PATH", "default": "<cwd>/.gamio/facts.db", "description": "The store file."},
          {"name": "from", "value": "ID", "default": null, "description": "Required: the older run id; gamio runs lists them."},
          {"name": "to", "value": "ID", "default": null, "description": "Required: the newer run id."}
        ]
      },
      {
        "name": "find",
        "summary": "Find units, symbols, edges or groups of one run with a structured filter, without SQL.",
        "usage": "gamio find --entity NAME [--where JSON] [--fields JSON] [--order JSON] [--limit N] [--cursor N] [--run ID] [--db PATH]",
        "options": [
          {"name": "cursor", "value": "N", "default": "0", "description": "Offset of the first row; pass the next value of the previous answer."},
          {"name": "db", "value": "PATH", "default": "<cwd>/.gamio/facts.db", "description": "The store file."},
          {"name": "entity", "value": "NAME", "default": null, "description": "Required: edges, groups, symbols or units."},
          {"name": "fields", "value": "JSON", "default": null, "description": "JSON array of field names; default: every field of the entity."},
          {"name": "limit", "value": "N", "default": "100", "description": "Rows per page, 1 to 1000."},
          {"name": "order", "value": "JSON", "default": null, "description": "JSON array like [\"field\", \"field desc\"]; default: the entity's natural order."},
          {"name": "run", "value": "ID", "default": "newest", "description": "The run to read; gamio runs lists them."},
          {"name": "where", "value": "JSON", "default": null, "description": "JSON object mapping a field to a value, or to {\"op\": value} with op eq, ne, lt, lte, gt, gte, like or in."}
        ]
      },
      {
        "name": "graph",
        "summary": "Part of the run's dependency graph as unit nodes and collapsed edges, optionally with Mermaid text.",
        "usage": "gamio graph [--scope all|unit:NAME|group:NAME] [--direction out|in|both] [--depth N] [--edge-kinds LIST] [--language LANG] [--limit N] [--mermaid] [--run ID] [--db PATH]",
        "options": [
          {"name": "db", "value": "PATH", "default": "<cwd>/.gamio/facts.db", "description": "The store file."},
          {"name": "depth", "value": "N", "default": "1", "description": "Hops from a unit or group scope, 1 to 5."},
          {"name": "direction", "value": "out|in|both", "default": "both", "description": "Which edges to follow from a unit or group scope."},
          {"name": "edge-kinds", "value": "LIST", "default": null, "description": "Comma-separated edge kinds; default: every kind the run declares."},
          {"name": "language", "value": "LANG", "default": null, "description": "Only units of this language; also chooses between units that share a name."},
          {"name": "limit", "value": "N", "default": "500", "description": "Maximum collapsed edges, 1 to 5000; the answer gives total and truncated."},
          {"name": "mermaid", "value": null, "default": null, "description": "Flag without a value: add the graph as Mermaid text under the mermaid key."},
          {"name": "run", "value": "ID", "default": "newest", "description": "The run to read; gamio runs lists them."},
          {"name": "scope", "value": "all|unit:NAME|group:NAME", "default": "all", "description": "The part of the graph to return."}
        ]
      },
      {
        "name": "help",
        "summary": "List every command with its options. --help after any command prints the same list.",
        "usage": "gamio help",
        "options": []
      },
      {
        "name": "ingest",
        "summary": "Validate one facts file and store it as a new run.",
        "usage": "gamio ingest FILE [--root PATH] [--db PATH]",
        "options": [
          {"name": "db", "value": "PATH", "default": "<cwd>/.gamio/facts.db", "description": "The store file."},
          {"name": "root", "value": "PATH", "default": null, "description": "The project root; default: the root named in the facts file."}
        ]
      },
      {
        "name": "module",
        "summary": "Everything known about one unit: facts, attributes, symbols, collapsed edges, unresolved references and neighbours.",
        "usage": "gamio module NAME [--depth N] [--language LANG] [--run ID] [--db PATH]",
        "options": [
          {"name": "db", "value": "PATH", "default": "<cwd>/.gamio/facts.db", "description": "The store file."},
          {"name": "depth", "value": "N", "default": "1", "description": "Neighbour hops, 1 to 3."},
          {"name": "language", "value": "LANG", "default": null, "description": "Choose units of this language when several languages share a name."},
          {"name": "run", "value": "ID", "default": "newest", "description": "The run to read; gamio runs lists them."}
        ]
      },
      {
        "name": "query",
        "summary": "Run one read-only SELECT or WITH statement with ? parameters against one run. Start the SQL with SELECT or WITH, not a -- comment; add ORDER BY for stable pages.",
        "usage": "gamio query SQL [--params JSON] [--limit N] [--cursor N] [--run ID] [--db PATH]",
        "options": [
          {"name": "cursor", "value": "N", "default": "0", "description": "Offset of the first row; pass the next value of the previous answer."},
          {"name": "db", "value": "PATH", "default": "<cwd>/.gamio/facts.db", "description": "The store file."},
          {"name": "limit", "value": "N", "default": "100", "description": "Rows per page, 1 to 1000."},
          {"name": "params", "value": "JSON", "default": null, "description": "JSON array of values for the ? placeholders, in order."},
          {"name": "run", "value": "ID", "default": "newest", "description": "The run to read; gamio runs lists them."}
        ]
      },
      {
        "name": "report",
        "summary": "Compose a profile of analyses and dependency diagrams into one Markdown document.",
        "usage": "gamio report --profile overview|boundaries|risk [--scope NAME] [--format json|md] [--run ID] [--db PATH]",
        "options": [
          {"name": "db", "value": "PATH", "default": "<cwd>/.gamio/facts.db", "description": "The store file."},
          {"name": "format", "value": "json|md", "default": "json", "description": "json prints the JSON document with the Markdown under data.markdown; md prints the raw Markdown."},
          {"name": "profile", "value": "overview|boundaries|risk", "default": null, "description": "Required: the set of analyses to include."},
          {"name": "run", "value": "ID", "default": "newest", "description": "The run to read; gamio runs lists them."},
          {"name": "scope", "value": "NAME", "default": null, "description": "Keep units equal to NAME or under NAME followed by a dot."}
        ]
      },
      {
        "name": "runs",
        "summary": "List runs newest first with a stale flag against the current git HEAD.",
        "usage": "gamio runs [--limit N] [--db PATH]",
        "options": [
          {"name": "db", "value": "PATH", "default": "<cwd>/.gamio/facts.db", "description": "The store file."},
          {"name": "limit", "value": "N", "default": "20", "description": "Maximum runs to list."}
        ]
      }
    ]
  }
}
```

   3. In `test/gamio/api_test.exs`, in the test
      `"help lists every command sorted by name"`, replace the expected list
      `["analyze", "collect", "describe", "find", "graph", "help", "ingest", "module", "query", "runs"]`
      with:

```elixir
             [
               "analyze",
               "collect",
               "describe",
               "diff",
               "find",
               "graph",
               "help",
               "ingest",
               "module",
               "query",
               "report",
               "runs"
             ]
```

      then run `mix format test/gamio/api_test.exs lib/gamio/api.ex`.

**Red check:** before Do.2–Do.3, the tests fail with unknown command
`"diff"`.

**Validate:** `mix test test/gamio/commands/diff_test.exs test/gamio/api_test.exs test/gamio/interface/cli_test.exs && mix compile --warnings-as-errors && mix format --check-formatted && mix credo --strict`

**Expect:** exit 0, 0 failures. Credo's last line reads `found no issues.`
The help golden test passes (the golden equals `commands/0` after
decoding).

**If it fails:** if `diff --from 1 --to 2` returns unknown run 2, the test
seeded both fixtures into one db in the wrong order; run 1 is v1 and run 2 is
v2. A help golden mismatch: decode both sides and compare command by
command; the golden in Do.4.2 and the function in Do.4.1 hold the same
data, so a difference is a copy error in one of them.

### Step 26 — Custom Credo check for purity and domain references

**Covers:** AC9, AC10, AC11

**Files:**
- edit `.credo.exs`
- edit `.formatter.exs`
- create `credo/checks/layer_rules.ex`
- create `test/credo/layer_rules_test.exs`

**Do:**
1. The check lives in `credo/checks/`, outside `lib/`: Credo is an
   `only: [:dev, :test]` dependency, so a module that calls `use
   Credo.Check` under `lib/` would break `MIX_ENV=prod` compilation (the
   hex escript install). Mix never compiles `credo/`; `.credo.exs` loads the
   file with `requires`, and the test loads it with `Code.require_file/1`.
2. Replace the whole content of `.credo.exs` (feature 002 Step 1 created
   it) with exactly the block below. `checks: %{extra: [...]}` adds the
   custom check to Credo's default checks; `enabled:` would replace them.

```elixir
%{
  configs: [
    %{
      name: "default",
      files: %{
        included: ["lib/", "test/", "priv/extractors/", "credo/"],
        excluded: [~r"/_build/", ~r"/deps/"]
      },
      requires: ["credo/checks/layer_rules.ex"],
      checks: %{extra: [{Gamio.Credo.LayerRules, []}]}
    }
  ]
}
```

3. Replace the whole content of `.formatter.exs` with exactly:

```elixir
# Used by "mix format"
[
  inputs: [
    "{mix,.formatter}.exs",
    "{config,credo,lib,test}/**/*.{ex,exs}",
    "priv/extractors/**/*.{ex,exs}"
  ]
]
```

4. Write `test/credo/layer_rules_test.exs` exactly:

```elixir
Code.require_file("../../credo/checks/layer_rules.ex", __DIR__)

defmodule Gamio.Credo.LayerRulesTest do
  use Credo.Test.Case, async: false

  alias Gamio.Credo.LayerRules

  @pure [
    "lib/gamio/domain/foo.ex",
    "lib/gamio/query/foo.ex",
    "lib/gamio/analysis/foo.ex",
    "lib/gamio/render/foo.ex"
  ]
  @calls """
  defmodule Foo do
    def run do
      Code.eval_string("1")
      System.cmd("ls", [])
      Mix.Shell.cmd("ls", [], [])
    end
  end
  """
  @references """
  defmodule Foo do
    alias Mix.Project
    def a, do: Exqlite.Sqlite3.open("x")
    def b, do: File.read!("x")
  end
  """

  setup_all do
    {:ok, _apps} = Application.ensure_all_started(:credo)
    :ok
  end

  defp found(code, filename) do
    code
    |> to_source_file(filename)
    |> run_check(LayerRules)
    |> Enum.map(&{&1.line_no, &1.trigger, &1.message})
  end

  defp call_message(trigger) do
    "Modules in lib/gamio/domain/, lib/gamio/query/, lib/gamio/analysis/ and lib/gamio/render/ must not call #{trigger}."
  end

  test "allows ordinary pure modules in the four directories" do
    for path <- @pure do
      assert found("defmodule Foo do\n  def run(data), do: Enum.map(data, & &1)\nend\n", path) ==
               []
    end
  end

  test "reports Code.eval_string, System.cmd and Mix.Shell.cmd in the four pure directories" do
    expected = [
      {3, "Code.eval_string", call_message("Code.eval_string")},
      {4, "System.cmd", call_message("System.cmd")},
      {5, "Mix.Shell.cmd", call_message("Mix.Shell.cmd")}
    ]

    for path <- ["lib/gamio/query/foo.ex", "lib/gamio/analysis/foo.ex", "lib/gamio/render/foo.ex"] do
      assert found(@calls, path) == expected
    end

    mix_shell =
      {5, "Mix.Shell",
       "Modules in lib/gamio/domain/ must not reference Mix, Exqlite or File (found Mix)."}

    assert found(@calls, "lib/gamio/domain/foo.ex") == Enum.sort([mix_shell | expected])
  end

  test "does not report those calls outside the four directories or inside comments and strings" do
    assert found(@calls, "lib/gamio/commands/foo.ex") == []
    assert found(@calls, "lib/gamio/foo.ex") == []
    code = "defmodule Foo do\n  # Code.eval_string(\"x\")\n  def a, do: \"System.cmd\"\nend\n"
    assert found(code, "lib/gamio/render/foo.ex") == []
  end

  test "reports Mix, Exqlite and File references in lib/gamio/domain" do
    assert found(@references, "lib/gamio/domain/foo.ex") == [
             {2, "Mix.Project",
              "Modules in lib/gamio/domain/ must not reference Mix, Exqlite or File (found Mix)."},
             {3, "Exqlite.Sqlite3",
              "Modules in lib/gamio/domain/ must not reference Mix, Exqlite or File (found Exqlite)."},
             {4, "File",
              "Modules in lib/gamio/domain/ must not reference Mix, Exqlite or File (found File)."}
           ]

    assert found(@references, "lib/gamio/analysis/foo.ex") == []
  end
end
```

5. Create `credo/checks/layer_rules.ex` with exactly this content (it is
   already formatted and passes `mix credo --strict`):

```elixir
defmodule Gamio.Credo.LayerRules do
  @moduledoc false

  use Credo.Check,
    id: "GAM001",
    base_priority: :high,
    category: :warning,
    explanations: [
      check: """
      Modules in lib/gamio/domain/, lib/gamio/query/, lib/gamio/analysis/ and
      lib/gamio/render/ must not call Code.eval_string, System.cmd or
      Mix.Shell.cmd. Modules in lib/gamio/domain/ must not reference Mix,
      Exqlite or File.
      """
    ]

  @pure_dirs ["lib/gamio/domain/", "lib/gamio/query/", "lib/gamio/analysis/", "lib/gamio/render/"]
  @domain_dir "lib/gamio/domain/"
  @banned_calls [{"Code", :eval_string}, {"System", :cmd}, {"Mix.Shell", :cmd}]
  @banned_roots ["Mix", "Exqlite", "File"]
  @call_prefix "Modules in lib/gamio/domain/, lib/gamio/query/, lib/gamio/analysis/ and " <>
                 "lib/gamio/render/ must not call "
  @reference_prefix "Modules in lib/gamio/domain/ must not reference Mix, Exqlite or File (found "

  @impl true
  def run(%SourceFile{} = source_file, params) do
    filename = String.replace_prefix(source_file.filename, "./", "")
    issue_meta = IssueMeta.for(source_file, params)
    pure? = Enum.any?(@pure_dirs, &String.starts_with?(filename, &1))
    domain? = String.starts_with?(filename, @domain_dir)

    if pure? do
      source_file
      |> SourceFile.ast()
      |> Macro.prewalk([], fn node, acc -> {node, detect(node, domain?) ++ acc} end)
      |> elem(1)
      |> Enum.uniq()
      |> Enum.sort()
      |> Enum.map(fn {line, trigger, message} ->
        format_issue(issue_meta, line_no: line, trigger: trigger, message: message)
      end)
    else
      []
    end
  end

  defp detect({{:., meta, [{:__aliases__, _, parts}, fun]}, _, _}, _domain?) when is_atom(fun) do
    module = Enum.map_join(parts, ".", &to_string/1)

    if {module, fun} in @banned_calls do
      trigger = module <> "." <> Atom.to_string(fun)
      [{meta[:line] || 1, trigger, @call_prefix <> trigger <> "."}]
    else
      []
    end
  end

  defp detect({:__aliases__, meta, [root | _] = parts}, true) when is_atom(root) do
    root_name = Atom.to_string(root)

    if root_name in @banned_roots do
      trigger = Enum.map_join(parts, ".", &to_string/1)
      [{meta[:line] || 1, trigger, @reference_prefix <> root_name <> ")."}]
    else
      []
    end
  end

  defp detect(_node, _domain?), do: []
end
```

6. Run `mix format` on both new files.

**Red check:** run the test file before creating
`credo/checks/layer_rules.ex`: it fails because `Code.require_file/1`
cannot find the file.

**Validate:** `mix test test/credo/layer_rules_test.exs && MIX_ENV=prod mix compile --warnings-as-errors && mix credo --strict`

**Expect:** exit 0; `4 tests, 0 failures`; Credo reports no issues on the
whole project (the new check passes on the existing code); the prod
compile succeeds, proving no `lib/` module needs Credo. Credo's last line reads `found no issues.`

**If it fails:** `module Credo.Test.Case is not available` means the test
ran in an env without Credo; run it with `mix test`. A Credo error about
`requires` means the path in `.credo.exs` is not
`"credo/checks/layer_rules.ex"`. If the check reports an issue on existing
code under `lib/gamio/domain/`, stop and report the file and line: it is a
real layering violation, not a check bug.

### Step 27 — Update architecture.md

**Covers:** docs

**Files:**
- edit `.opencode/docs/architecture.md`

**Do:**
Each edit below names the text to find by its first words, as features
002, 003 and 004 and the 2026-12-22 revision (decisions D-15 and D-16,
design rule 16, section 6) left it. If one of them is not in the file,
stop and report the nearest lines; do not reword anything else.
1. Run `mix test` and note the number `NNN` of tests in the summary line;
   run `mix test --cover` and note the `Total` percentage `NN.NN` and
   today's date `YYYY-MM-DD` for the substitutions below.
2. In §1's current-state table replace the row
   ``| Importers, `report` and `diff` | not started |`` with
   ``| Importers, `report` and `diff` | built |``.
3. In §1, replace the whole bullet that starts with `- Last reconciled:`
   (all its lines) with one line:
   `- Last reconciled: YYYY-MM-DD, after feature 005 (importers, report and diff).`
4. In §2, replace the number after `Today the suite has ` with `NNN`.
   Then replace the two lines

```
  configuration. The only custom Credo check allowed is the one acceptance
  criterion AC-5 asks for (feature 005).
```

   with these five lines:

```
  configuration plus one custom check: `Gamio.Credo.LayerRules` in
  `credo/checks/layer_rules.ex`, outside `lib/` because Credo is a dev/test
  dependency, loaded through `requires` in `.credo.exs`. It enforces the
  purity rules of design rule 6 and the domain-layer ban on `Mix`,
  `Exqlite` and `File` (feature 005).
```

5. In §3 "Domain", after the bullet that starts with
   ``- `Gamio.Centrality` — degree centrality`` (it ends
   `(feature 004).`), add:

```
- `Gamio.Report` — composes a report document from data: a collapsed
  dependency graph of dependency edge kinds capped at 100 nodes, the
  optional association graph and the sections the `report` command
  computed. `Gamio.Diff` — compares two run snapshots and their cycle
  groups. Neither calls an analysis. Files: `lib/gamio/domain/report.ex`
  and `lib/gamio/domain/diff.ex` (feature 005).
```

6. In §3 "Ports", replace the whole `Gamio.Renderer` bullet (it starts
   ``- `Gamio.Renderer` — implemented by each text renderer (feature 005).``
   and ends `directly (decision D-9).`) with:

```
- `Gamio.Renderer` — implemented by `Gamio.Render.Mermaid`,
  `Gamio.Render.Markdown` and `Gamio.Render.Table`, each returning text
  from data. File: `lib/gamio/ports/renderer.ex` (feature 005). The JSON
  output is not a renderer: the command line encodes with `Jason`
  directly (decision D-9).
```

7. In §3 "Facts store", replace the text
   ``; `coverage` and `issues` with feature 005.`` with
   ``; `coverage` and `issues` (feature 005).``
8. In §3 "Extractors", at the end of the bullet that starts with
   ``- `priv/extractors/elixir/` — the Elixir extractor itself`` (it ends
   `importers (feature 005).`), add on the same paragraph:
   ``The importers are `coverage.ex`, `credo.ex` and `ecto.ex`, required by `extractor.exs` and listed in the `@files` list of `Gamio.Extract.BuiltinElixir`.``
9. In §3 "Renderers", replace the bullet that starts with
   ``- `Gamio.Render.Mermaid` (`lib/gamio/render/mermaid.ex`) — Mermaid text``
   (all its lines; feature 003 wrote it) with:

```
- `Gamio.Render.Mermaid` (`lib/gamio/render/mermaid.ex`, feature 003),
  `Gamio.Render.Markdown` (`lib/gamio/render/markdown.ex`) and
  `Gamio.Render.Table` (`lib/gamio/render/table.ex`) (feature 005) — text
  encoders only: `Mermaid.graph/1` and `render/1`, `Markdown.render/1`
  and `findings/1`, `Table.render/1`.
```

10. In §4's table, directly after the row that starts with
    `| Renderers |`, add the row:
    ``| Credo check | `credo/checks/layer_rules.ex` | The one custom Credo check, loaded by `.credo.exs`; never compiled into the package; enforces purity and domain references |``
11. In §6's command-surface table:
    - in the `collect` row, at the end of its parameter cell (the third
      cell), append
      ``; `coverage` and `credo-json` (file paths) add the coverage and credo phases, and `phases` also accepts `coverage`, `credo` and `ecto` (feature 005)``;
    - replace the whole row that starts with ``| `analyze` |`` with:
      ``| `analyze` | Run one analysis from the catalog | `id`, `params` (JSON object; `limit` among them), `format` (json default; md or table on request), `run` | Findings with evidence (at most 20 per finding, with `metrics.evidence_total`), plus `total` and `truncated`; `md` and `table` print text |``
    - replace the whole row that starts with ``| `diff` |`` with:
      ``| `diff` | Compare two runs | `from`, `to`, `db` | Units added and removed, cycles that appeared or disappeared, and metric deltas |``
12. In §7, replace the coverage figure in the sentence that contains
    `mix test --cover`, ` on ` and a date (written by feature 004 as
    `NN.NN% on YYYY-MM-DD`) with the `Total` percentage and date read in
    Do.1. Replace the sentence that starts with `Today's suite:` up to the
    end of its golden-file list with:

```
Today's suite: NNN tests under `test/gamio/`, `test/support/` and `test/credo/`, plus the
golden files `test/golden/cli_unknown_command.json`, `test/golden/help.json`, `test/golden/describe.json`, `test/golden/find.json`, `test/golden/graph.json`, `test/golden/module.json`, `test/golden/query.json`, `test/golden/elixir_single.jsonl`, `test/golden/analyze_coupling_cycles.json` and `test/golden/report_boundaries.md`, compared after decoding (the Markdown golden byte for byte);
```

    Keep the rest of that paragraph after the golden-file list unchanged.
13. In §8, at the end of the bullet that starts with
    `- **Ownership and the write boundary:**`, add one sentence:
    `A version 1 store is upgraded to version 2 only by collect's write transaction; read-only commands reject version 1 until then.`

**Validate:** `grep -n 'Importers, .report. and .diff. | built' .opencode/docs/architecture.md && grep -n 'after feature 005' .opencode/docs/architecture.md && grep -n 'Gamio.Credo.LayerRules' .opencode/docs/architecture.md && grep -n 'lib/gamio/domain/report.ex' .opencode/docs/architecture.md && grep -n 'lib/gamio/ports/renderer.ex' .opencode/docs/architecture.md && grep -n 'lib/gamio/render/table.ex' .opencode/docs/architecture.md && grep -n '| Credo check |' .opencode/docs/architecture.md && grep -n 'BuiltinElixir`' .opencode/docs/architecture.md && grep -n 'report_boundaries.md' .opencode/docs/architecture.md && grep -n 'upgraded to version 2' .opencode/docs/architecture.md && mix format --check-formatted && mix compile --warnings-as-errors && mix test && mix credo --strict`

**Expect:** each grep prints at least one line; format exits 0; `mix test`
reports `0 failures`; Credo's last line reads `found no issues.` This is
the last step of PR 7.

**If it fails:** stop and report the missing grep text and the nearby
lines of `architecture.md`; do not reword anything beyond the edits above.

## 5. Final validation

Run every check in order after the last step. All must pass. Paste the
summary line of each.

| # | Command | Expect |
| --- | --- | --- |
| 1 | `mix deps.get` | exit 0 |
| 2 | `mix compile --warnings-as-errors` | exit 0 |
| 3 | `mix format --check-formatted` | exit 0 |
| 4 | `mix credo --strict` | Credo's last line reads `found no issues.` |
| 5 | `mix test` | exit 0, 0 failures |
| 6 | `mix test --cover` | `Total` line at least the baseline recorded in §3 |
| 7 | `mix escript.build` | exit 0, `./gamio` exists |
| 8 | `./gamio __no_such_command__` | exit 1, one JSON document with `"ok":false` |
| 9 | `mix docs` | exit 0 |
| 10 | `grep -rn "to_atom" lib priv test/support` | no lines |
| 11 | `grep -n "mix test\|Mix.Task" priv/extractors/elixir/coverage.ex priv/extractors/elixir/credo.ex` | no lines |
| 12 | `grep -n "mix credo --strict" .github/workflows/ci.yml` | one line in the Lint step |
| 13 | `MIX_ENV=prod mix compile --warnings-as-errors` | exit 0 (no `lib/` module needs Credo) |
| 14 | `./gamio help` | exit 0; one JSON document whose `data.commands` names include `diff` and `report` |
| 15 | `grep -rln "Jason" lib/gamio --include='*.ex' \| sort` | exactly the seven files of convention 18 |

Acceptance criteria. Each one must be proven by a check that passed. Same
mapping as the product doc §3, with the exact commands.

| AC | Proven by | Command | Expect |
| --- | --- | --- | --- |
| AC1 | `Gamio.Extract.BuiltinElixirTest` "coverage phase records module and symbol coverage from a cover data file" | `mix test test/gamio/extract/builtin_elixir_test.exs` | exit 0 |
| AC2 | `Gamio.Commands.CollectTest` "collect without --coverage warns and records the coverage phase skipped"; `Gamio.Store.SQLite.ReaderTest` "analysis_data reports coverage absent without rows" | `mix test test/gamio/commands/collect_test.exs test/gamio/store/sqlite/reader_test.exs` | exit 0 |
| AC3 | `Gamio.Extract.BuiltinElixirTest` "credo phase stores issues with check, severity, module, file, line and message" | `mix test test/gamio/extract/builtin_elixir_test.exs` | exit 0 |
| AC4 | `Gamio.Extract.BuiltinElixirTest` "ecto phase records associations as ecto_assoc edges and resolves through chains", "an unresolvable association is an unresolved reference" and "a module with a schema block but a wrapper use is a schema"; `Gamio.Analysis.CouplingCyclesTest` "non-dependency edge kinds form no cycle unless named" | `mix test test/gamio/extract/builtin_elixir_test.exs test/gamio/analysis/coupling_cycles_test.exs` | exit 0 |
| AC5 | `Gamio.Analysis.RiskUntestedComplexityTest`; `Gamio.Commands.AnalyzeTest` "the imported-data analyses fail with missing-data messages on the exploration run" | `mix test test/gamio/analysis/risk_untested_complexity_test.exs test/gamio/commands/analyze_test.exs` | exit 0 |
| AC6 | `Gamio.Analysis.DataEctoGraphTest`; `Gamio.Commands.AnalyzeTest` "the imported-data analyses fail with missing-data messages on the exploration run" | `mix test test/gamio/analysis/data_ecto_graph_test.exs test/gamio/commands/analyze_test.exs` | exit 0 |
| AC7 | `Gamio.DiffTest`; `Gamio.Commands.DiffTest` "diff compares two runs and leaves the store unchanged" | `mix test test/gamio/domain/diff_test.exs test/gamio/commands/diff_test.exs` | exit 0 |
| AC8 | `Gamio.Commands.ReportTest` JSON default, `--format md` golden, risk and overview sections; `Gamio.Report` tests; `Gamio.Render.MarkdownTest` | `mix test test/gamio/commands/report_test.exs test/gamio/domain/report_test.exs test/gamio/render/markdown_test.exs` | exit 0 |
| AC9 | `Gamio.Credo.LayerRulesTest` "reports Mix, Exqlite and File references in lib/gamio/domain" and `mix credo --strict`; CI Lint step grep | `mix test test/credo/layer_rules_test.exs && mix credo --strict && grep -n "mix credo --strict" .github/workflows/ci.yml` | exit 0; one CI line |
| AC10 | `Gamio.Credo.LayerRulesTest` "reports Code.eval_string, System.cmd and Mix.Shell.cmd in the four pure directories" and `mix credo --strict` | `mix test test/credo/layer_rules_test.exs && mix credo --strict` | exit 0 |
| AC11 | `Gamio.Credo.LayerRulesTest` purity cases for domain and render paths; `Gamio.Commands.ReportTest` "report is deterministic and writes nothing" | `mix test test/credo/layer_rules_test.exs test/gamio/commands/report_test.exs` | exit 0 |
| AC12 | `Gamio.Extract.BuiltinElixirTest` coverage and Credo importer tests on fixtures with no tests and no Credo dependency; engine source grep | `mix test test/gamio/extract/builtin_elixir_test.exs && ! grep -n "mix test\|Mix.Task" priv/extractors/elixir/coverage.ex priv/extractors/elixir/credo.ex` | exit 0; grep prints no lines |
| AC13 | `Gamio.Store.SQLite.ReaderTest` module_info coverage/issues tests; `Gamio.Commands.ModuleTest`; `Gamio.Commands.DescribeTest` and golden | `mix test test/gamio/store/sqlite/reader_test.exs test/gamio/commands/module_test.exs test/gamio/commands/describe_test.exs` | exit 0 |
| AC14 | `Gamio.Analysis.RiskUntestedComplexityTest`; `Gamio.Analysis.DataEctoGraphTest`; `Gamio.Commands.ReportTest` "missing imported data renders a not-collected note" | `mix test test/gamio/analysis/risk_untested_complexity_test.exs test/gamio/analysis/data_ecto_graph_test.exs test/gamio/commands/report_test.exs` | exit 0 |
| AC15 | `Gamio.Commands.ReportTest` invalid input and store tests; `Gamio.Interface.CLITest` "report errors stay JSON with status 1" | `mix test test/gamio/commands/report_test.exs test/gamio/interface/cli_test.exs` | exit 0 |
| AC16 | `Gamio.Commands.AnalyzeTest` md/table tests; `Gamio.Render.MarkdownTest`; `Gamio.Render.TableTest` | `mix test test/gamio/commands/analyze_test.exs test/gamio/render/markdown_test.exs test/gamio/render/table_test.exs` | exit 0 |
| AC17 | `Gamio.Commands.CollectTest` coverage, credo-json, ecto, missing-path, mixed-language and default-phase tests | `mix test test/gamio/commands/collect_test.exs` | exit 0 |
| AC18 | `Gamio.Store.SQLite.SchemaTest` migration and rejection tests; `Gamio.Store.SQLite.ReaderTest` v1 rejection; `Gamio.Commands.CollectTest` upgrade test | `mix test test/gamio/store/sqlite/schema_test.exs test/gamio/store/sqlite/reader_test.exs test/gamio/commands/collect_test.exs` | exit 0 |
