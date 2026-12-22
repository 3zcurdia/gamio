# Build: 005 — Importers, report and diff

**Product doc:** `.opencode/docs/features/005-importers-report-and-diff.md`
**Planned:** 2026-12-21 at commit e31b4c6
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
   dependency it does not list; a validation fails 3 times; a step asks for a
   human check.
10. A report gives: the step number, the instruction, what you found (file and
    line, or the command output), and the smallest change that would fix it.
    Then wait for the user.
11. Function bodies are the only thing you design. Keep them short, readable
    top to bottom, and in the style of the files in §2.2.

## 2. Context

### 2.1 Goal

Give the owner and the agent optional Elixir importers for exported coverage,
Credo JSON and Ecto associations, the two analyses that consume them, the
`report`, `diff` and `analyze` text-format commands, and a custom Credo check
that enforces Gamio's purity rules. Every new fact stays in the store and
every read command stays read-only.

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
- `priv/extractors/elixir/facts.ex` and `priv/extractors/elixir/json.ex` —
  `write/10`, sort and dedupe rules, own JSON encoder.
- `priv/extractors/elixir/extractor.exs` — argv parsing, required files,
  phase dispatch order and rescue rule.
- `lib/gamio/extract/elixir.ex` — embedded source lists, `mix run` argv,
  timeout and cleanup.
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
- `lib/gamio/interface/cli.ex` — JSON printing and exit statuses.
- `test/support/elixir_project.ex` and `test/support/exploration.ex` — fixture
  generators and fact-store seeding helpers.
- `test/support/analysis_data.ex` — shared pure analysis fixture.
- `test/gamio/extract/elixir_test.exs`,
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
4. One JSON document with `ok` (rule 4): every command except text formats
   prints one map with `ok` plus `data` or `error`, exit 0 when true and 1
   when false. `report` and `analyze --format md|table` print text on stdout
   with exit 0 on success; their errors are still the JSON error document
   with exit 1.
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
    matching. The extractor phase `try/rescue` turns an exception into one
    `failed` phase record, and is the only rescue in this build.
13. No processes for structure (rule 13): no GenServer, Agent or Task is
    added in this feature; analyses, renderers, report and diff start no
    process.
14. Small scoped changes (rule 14): no new dependency, no unrelated
    refactor; `mix.exs` is not edited by any step.
15. Language-neutral core (rule 15): Elixir-specific names, ASTs and tools
    live only under `priv/extractors/elixir/` and `lib/gamio/extract/`;
    `lib/gamio/domain/`, `lib/gamio/analysis/` and `lib/gamio/render/` know
    no Elixir syntax; the store tables use neutral columns.
16. Module and docs standard: every module has `@moduledoc`; every public
    function in `lib/` has `@doc` and `@spec`; extractor files under
    `priv/extractors/elixir/` keep `@moduledoc false` and no `@doc`/`@spec`.
17. Elixir `~> 1.17` compatibility (decision D-4): no function or option
    introduced after Elixir 1.17; no built-in `JSON` module.
18. JSON library boundary: only `Gamio.Facts`, `Gamio.Store.SQLite.Writer`
    and `Gamio.Interface.CLI` call `Jason` in `lib/`. The extractor uses its
    own `FactsExtractor.JSON`; tests may use `Jason.decode!/1` and
    `Jason.encode!/1`.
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

## 3. Preconditions

Check these before step 1. If one fails, stop and report. Do not fix it.

| Check | Command | Expect |
| --- | --- | --- |
| Clean working tree | `git status --short` | empty output |
| Feature 002 done | `grep -n "^\*\*Status:\*\* done" .opencode/docs/features/002-source-beam-and-app-collectors.md` | one line |
| Feature 003 done | `grep -n "^\*\*Status:\*\* done" .opencode/docs/features/003-read-only-exploration-commands.md` | one line |
| Feature 004 done | `grep -n "^\*\*Status:\*\* done" .opencode/docs/features/004-cross-references-and-coupling-analyses.md` | one line |
| Credo config exists | `test -f .credo.exs` | exit 0 |
| Base tests pass and record coverage | `mix test` then `mix test --cover` | `mix test` exits 0 with 0 failures; write down the `Total` line printed by `mix test --cover` (its exit status is ExUnit's threshold rule) |
| Lint gate exists in CI | `grep -n "mix credo --strict" .github/workflows/ci.yml` | one line in the Lint step |
| Toolchain present | `mix --version && git --version` | both exit 0 and print versions |

## 4. Steps

### Step 1 — Coverage and issue facts records

**Covers:** AC1, AC3, AC5, AC6, AC13 (facts parsing half)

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
{"record":"edge_kind","name":"ecto_assoc","compile_time":false,"meaning":"an Ecto association between two schema modules"}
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
{"record":"issue","check":"Credo.Check.Readability.ModuleDoc","severity":"design","module":"Shop.Billing","file":"lib/shop/billing.ex","line":1,"message":"Modules should have a @moduledoc tag."}
{"record":"issue","check":"Credo.Check.Refactor.CyclomaticComplexity","severity":"warning","module":"Shop.Accounts","file":"lib/shop/accounts.ex","line":4,"message":"Function is too complex (complexity is 8, max is 7)."}
{"record":"issue","check":"Credo.Check.Warning.IgnoredResult","severity":"warning","module":null,"file":"lib/shop/accounts.ex","line":12,"message":"Expression result is ignored."}
```

2. Create `test/fixtures/facts/imports_v2.jsonl` with exactly these lines:

```jsonl
{"record":"header","schema_version":1,"language":"elixir","extractor":"gamio-extract-elixir","extractor_version":"0.1.0","toolchain":{"elixir":"1.20.3","otp":"29"},"root":"/tmp/gamio-imports-root","created_at":"2026-12-21T11:00:00Z"}
{"record":"phase","name":"beam","status":"ok","message":null,"counts":{"unit":4}}
{"record":"phase","name":"coverage","status":"ok","message":null,"counts":{"coverage":8}}
{"record":"phase","name":"credo","status":"ok","message":null,"counts":{"issue":2}}
{"record":"phase","name":"ecto","status":"ok","message":null,"counts":{"edge_kind":1,"edge":0}}
{"record":"phase","name":"groups","status":"ok","message":null,"counts":{"group":1}}
{"record":"phase","name":"source","status":"ok","message":null,"counts":{"unit":4,"symbol":4}}
{"record":"phase","name":"xref","status":"ok","message":"recompiled the project","counts":{"edge_kind":1,"edge":3}}
{"record":"edge_kind","name":"ecto_assoc","compile_time":false,"meaning":"an Ecto association between two schema modules"}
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
{"record":"issue","check":"Credo.Check.Refactor.CyclomaticComplexity","severity":"warning","module":"Shop.Accounts","file":"lib/shop/accounts.ex","line":4,"message":"Function is too complex (complexity is 8, max is 7)."}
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
      the entry `ecto_assoc` with compile_time false and meaning "an Ecto
      association between two schema modules" to the Elixir mapping notes.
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
     current values until Step 9.
7. Add to `test/gamio/facts_test.exs`:
   - `"parse/1 accepts coverage and issue records and counts them"` — parse
     `test/fixtures/facts/imports_v1.jsonl`; assert `length(file.coverage) ==
     7`, `length(file.issues) == 3`, `file.counts["coverage"] == 7`,
     `file.counts["issue"] == 3`; assert the first coverage record equals
     `%{"record" => "coverage", "unit" => "Shop.Accounts", "symbol" => nil,
     "covered_lines" => 3, "relevant_lines" => 10}`; assert the issue with
     module null has `"module" => nil`.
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

**Red check:** before Do.3, the new tests in `facts_test.exs` fail because
coverage and issue records are ignored as unknown types.

**Validate:** `mix test test/gamio/facts_test.exs test/gamio/commands/ingest_test.exs test/support/exploration_test.exs test/gamio/commands/collect_test.exs && grep -n '### coverage' .opencode/docs/facts-format.md && grep -n 'ecto_assoc' .opencode/docs/facts-format.md`

**Expect:** exit 0, 0 failures; both greps print their matching lines.

**If it fails:** a coverage symbol type error means `valid?/2` fell through to
the generic clause; add the `:coverage_symbol_or_null` branch. A missing
`"coverage"` or `"issue"` key in the built map means Do.3.6 skipped one of
the two new explicit keys.

### Step 2 — Store schema version 2 and the version 1 migration

**Covers:** AC18 (store half)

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

   - Add public `@doc`/`@spec migration_statements(pos_integer()) ::
     [String.t()] | :error` returning, for `1`, `[coverage DDL string,
     issues DDL string, "UPDATE meta SET value = '2' WHERE key =
     'schema_version';"]` in that order and `:error` for any other version.
     Reuse the exact DDL strings placed in a module attribute so the
     statements are shared with `@statements`.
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
     execute `DROP TABLE coverage`, `DROP TABLE issues`, `UPDATE meta SET
     value = '1' WHERE key = 'schema_version'` and `INSERT INTO runs (id,
     root, git_sha, started_at, finished_at) VALUES (1, '/r', 'abc', 't',
     't')`, close it; call `SQLite.open_write(db_path)`, close it; assert
     `meta_value == "2"`, `coverage` and `issues` are in `table_names`, and
     `SELECT COUNT(*) FROM runs` is `1` with root `'/r'`.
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

**Validate:** `mix test test/gamio/store/sqlite/schema_test.exs test/gamio/store/sqlite/reader_test.exs`

**Expect:** exit 0, 0 failures.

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
2. In `Gamio.Store.SQLite.Writer`:
   - Extend the insert pipeline in `insert_files/3` after `insert_unresolved`
     to call `insert_coverage` then `insert_issues`.
   - `insert_coverage`: SQL `INSERT INTO coverage (run_id, language,
     unit_name, symbol_name, symbol_arity, symbol_kind, covered_lines,
     relevant_lines) VALUES (?, ?, ?, ?, ?, ?, ?, ?)` over
     `file.coverage`: language from `file.header.language`; the unit field
     from `record["unit"]`; when `record["symbol"]` is `nil` write `""`,
     `-1`, `""`; otherwise write `symbol["name"]`, `symbol["arity"]`,
     `symbol["kind"]`; then `covered_lines` and `relevant_lines`.
   - `insert_issues`: SQL `INSERT INTO issues (run_id, language, check_name,
     severity, module, file, line, message) VALUES (?, ?, ?, ?, ?, ?, ?, ?)`
     over `file.issues`: language from header; `check` as `check_name`;
     `severity`; `module` is `record["module"] || ""`; `file`; `line`;
     `message`.

**Red check:** before Do.2, both new tests fail because the tables have no
rows (the writer ignores the new lists).

**Validate:** `mix test test/gamio/store/sqlite/writer_test.exs`

**Expect:** exit 0, 0 failures.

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

**Validate:** `mix test test/gamio/store/sqlite/reader_test.exs`

**Expect:** exit 0, 0 failures.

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
1. In `Reader.module_info/4`, after the existing queries and before
   returning, add two keys to the dossier:
   - `"issues"`: query
     `SELECT language, check_name, severity, module, file, line, message
     FROM issues WHERE run_id = ? AND (module = ? OR file = ?) ORDER BY file,
     line, check_name, severity, module, message` binding `[run_id, name,
     unit_file_or_empty]` where `unit_file_or_empty` is the unit's `file` or
     `""` when nil; map each row to
     `%{"language" => ..., "check" => check_name, "severity" => ...,
     "module" => nil_or_string, "file" => ..., "line" => ..., "message" =>
     ...}` with `module` mapped from `""` to `nil`.
   - `"coverage"`: query
     `SELECT symbol_name, symbol_arity, symbol_kind, covered_lines,
     relevant_lines FROM coverage WHERE run_id = ? AND language = ? AND
     unit_name = ? ORDER BY symbol_name, symbol_arity, symbol_kind` binding
     `[run_id, unit_language, name]`. When no rows return `nil`. Otherwise
     the module row is the row with `symbol_name == ""` (its covered and
     relevant lines; if absent use 0 and 0 only for totals while still
     reporting symbol rows; do not invent 100%) and the symbol rows are the
     remaining rows mapped to `%{"name" => symbol_name, "arity" =>
     symbol_arity, "kind" => symbol_kind, "covered_lines" => ..., "
     relevant_lines" => ...}`. Return `%{"covered_lines" => module_covered,
     "relevant_lines" => module_relevant, "symbols" => symbol_rows}`.
2. Update `ReaderTest` and add tests:
   - Existing `module_info` tests now expect `"issues" == []` and
     `"coverage" == nil` for `Exploration.seed(db_path)` runs.
   - `"module_info adds coverage rows and matching issues from the imports
     fixture"`: seed imports, call `Reader.module_info(db_path, 1,
     "Shop.Accounts", 1)`; assert `dossier["coverage"] == %{"covered_lines"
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

**Validate:** `mix test test/gamio/store/sqlite/reader_test.exs test/gamio/commands/module_test.exs`

**Expect:** exit 0, 0 failures.

**If it fails:** a `FunctionClauseError` matching `module_info` means the
query bound `name` twice; the module column of `issues` is the Credo-derived module, the file fallback
is the unit's file. A coverage map with `None` values means empty-string
sentinels were not converted back.

### Step 6 — Store reader: analysis snapshot carries phases, coverage, issues and unresolved

**Covers:** AC2, AC5, AC6, AC7, AC13, AC14

**Files:**
- edit `lib/gamio/store/sqlite/reader.ex`
- edit `test/gamio/store/sqlite/reader_test.exs`

**Do:**
1. In `Reader.analysis_data/2`, add four queries to the snapshot map:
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
2. Update `ReaderTest` existing `analysis_data` test: assert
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
     "Shop.Accounts.legacy/0", "reason" => "function not found"}]`.
   - `"analysis_data reports coverage absent without rows"`: seed
     exploration facts; assert `data["coverage"] == []` and there is no
     phase named `"coverage"` with status `"ok"`; assert `"phases"` holds the
     two fixture phases.

**Red check:** before Do.1, the new assertions fail with `KeyError` on
`"phases"` or `"coverage"`.

**Validate:** `mix test test/gamio/store/sqlite/reader_test.exs`

**Expect:** exit 0, 0 failures.

**If it fails:** if `"phases"` lists `"beam"` before `"source"`, the order is
by `language, name` and both are Elixir, so `"beam"` comes first; keep it.
If coverage order places the module row after symbol rows, check the
`ORDER BY` uses `symbol_name` (empty string sorts before letters).

### Step 7 — Query schema metadata for the two new tables

**Covers:** AC13 (describe half)

**Files:**
- edit `lib/gamio/query/schema.ex`
- edit `test/gamio/query/schema_test.exs`
- edit `test/gamio/commands/describe_test.exs`
- edit `test/golden/describe.json`

**Do:**
1. In `Gamio.Query.Schema`, append these two table tuples after `unresolved`
   in the table attribute and update the module doc if it lists fourteen:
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
   (append `"coverage"` after `"run_sources"`? Keep table order: append both
   at the end after `"unresolved"` as `coverage`, `issues`; `table_names/0`
   returns sorted, so sorted list is `coverage, edge_kinds, edges,
   group_edges, groups, issues, meta, phase_counts, phase_results,
   run_sources, runs, source_toolchains, symbols, unit_attributes, units,
   unresolved`); update the test name to `tables/0 returns sixteen tables in
   schema order with complete column metadata` and the flattened column count
   to `108`; add assertions `Schema.table("coverage")["columns"] |> length()
   == 8`, `Schema.table("issues")["meaning"] == "Credo issues imported for a
   run."`.
3. Update `test/gamio/commands/describe_test.exs`: `length(data["tables"]) ==
   16` in both places; add assertion the `coverage` table has a
   `covered_lines` column with unit `"lines"`; update the unknown topic
   message's table list to sorted 16 names; add a `topic: "table:issues"`
   case asserting `table["table"]["name"] == "issues"`.
4. Update `test/golden/describe.json`: append these two objects to the
   `"tables"` array after `unresolved`:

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

**Validate:** `mix test test/gamio/query/schema_test.exs test/gamio/commands/describe_test.exs`

**Expect:** exit 0, 0 failures.

**If it fails:** a decoded golden mismatch lists the first differing table or
column; copy the literal strings from Do.1 and Do.4 exactly, keeping
`"nullable"` false for every new column.

### Step 8 — Extractor JSON decoder

**Covers:** AC3

**Files:**
- edit `priv/extractors/elixir/json.ex`

**Do:**
1. Keep `FactsExtractor.JSON.encode/1` unchanged and add
   `@spec decode(String.t()) :: {:ok, term()} | {:error, String.t()}` with
   a dependency-free recursive-descent JSON parser (no `Jason`, no built-in
   `JSON` module). The decoder accepts JSON whitespace (space, tab, newline,
   carriage return) before and after any value and between tokens; decodes
   objects into maps with string keys, arrays into lists, strings with the
   escapes `\"`, `\`, `\/`, `\b`, `\f`, `\n`, `\r`, `\t` and `\uXXXX`
   (including surrogate pairs), integers and floats (with optional minus,
   digits, fractional part and exponent), `true`, `false` and `null`.
   Reject trailing non-whitespace after the root value. Return exact error
   strings:
   - empty or whitespace-only input: `"unexpected end of input"`;
   - an unexpected character at byte offset N (0-based): `"unexpected
     character at byte #{N}"`;
   - a string missing its closing quote or with an invalid escape:
     `"invalid string"`;
   - malformed number: `"invalid number"`;
   - missing `:` after an object key: `"expected ':'"`;
   - missing `,` or `}` in an object: `"expected ',' or '}'"`;
   - missing `,` or `]` in an array: `"expected ',' or ']'"`;
   - trailing input at byte offset N: `"trailing input at byte #{N}"`.
2. Probe with this exact command:

```sh
elixir -e 'Code.require_file("priv/extractors/elixir/json.ex"); IO.inspect(FactsExtractor.JSON.decode("{\"issues\":[{\"check\":\"A\",\"line_no\":1,\"scope\":null,\"message\":\"x\\ny\"}],\"ok\":true,\"n\":-2.5e1}"))'
```

**Validate:** `mix format priv/extractors/elixir/json.ex && mix credo --strict priv/extractors/elixir/json.ex && elixir -e 'Code.require_file("priv/extractors/elixir/json.ex"); {:ok, m} = FactsExtractor.JSON.decode("{\"a\":[1,true,null,\"x\\ny\"],\"b\":{\"k\":-2}}"); IO.inspect({m["a"], m["b"]["k"]}); IO.inspect(FactsExtractor.JSON.decode(""))'`

**Expect:** format and Credo exit 0; the probe prints
`{[1, true, nil, "x\ny"], -2}` and `{:error, "unexpected end of input"}`.

**If it fails:** if the string probe raises `ArgumentError` in the encoder
instead, the probe's escape was doubled by the shell; compare with the exact
command above. If `decode` returns `{:error, ...}` for valid JSON, check the
surrogate-pair branch and that object key strings are decoded before use.

### Step 9 — Extractor writes ten record lists and seven phase results

**Covers:** AC1, AC2, AC3, AC4, AC17

**Files:**
- edit `priv/extractors/elixir/facts.ex`
- edit `priv/extractors/elixir/extractor.exs`
- edit `test/gamio/extract/elixir_test.exs`
- edit `test/golden/elixir_single.jsonl`
- edit `test/gamio/commands/collect_test.exs`

**Do:**
1. In `FactsExtractor.Facts`, replace `write/10` with `write/12`:
   `write(path, header, phases, edge_kinds, groups, group_edges, units,
   symbols, edges, unresolved, coverage, issues)`. Keep the existing sort and
   dedupe rules for the first ten lists and add:
   - coverage sorted by `{unit, symbol_name, symbol_arity, symbol_kind}` with
     `symbol` nil using `""`, `-1`, `""`; drop later duplicates with the same
     key; record order after `unresolved` is coverage then issues.
   - issue sorted by `{check, severity, module_or_empty, file, line,
     message}`; drop later duplicates with the same key.
   Encode with `FactsExtractor.JSON.encode/1` in the order header, phases,
   edge_kinds, groups, group_edges, units, symbols, edges, unresolved,
   coverage, issues.
2. In `extractor.exs`, change the final `Facts.write/10` call to pass `[]`
   for coverage and issues as the last two arguments. Record three
   additional skipped phase records in the initial phase list:
   `"coverage"`, `"credo"`, `"ecto"`, each status `"skipped"`, message
   `"not requested"`, counts `%{}`. The phase list written is still sorted
   by `Facts.write/12` by `"name"`, so the file has seven phase records even
   when none of the new phases is requested.
3. Update `test/golden/elixir_single.jsonl`: insert these three lines in the
   phase block after the `beam` phase line and before the `groups` phase
   line, byte for byte:

```json
{"counts":{},"message":"not requested","name":"coverage","record":"phase","status":"skipped"}
{"counts":{},"message":"not requested","name":"credo","record":"phase","status":"skipped"}
{"counts":{},"message":"not requested","name":"ecto","record":"phase","status":"skipped"}
```

4. Update `test/gamio/extract/elixir_test.exs` tests that assert default
   phases or phase counts: the phase names sorted are `["beam", "coverage",
   "credo", "ecto", "groups", "source", "xref"]`; the default run reports
   `coverage`, `credo` and `ecto` as `"skipped"` with message `"not
   requested"`; tests requesting `phases: ["source"]` also see those three
   skipped and `beam`/`xref` skipped; all phase count assertions become 7.
   Update the test names only where a name says "three phases".
5. Update `test/gamio/commands/collect_test.exs` exact counts maps: `"phase"
   => 7`, `"coverage" => 0`, `"issue" => 0` in every whole counts map; in
   tests asserting phase maps, assert `coverage`, `credo`, `ecto` are
   `"skipped"` with `"not requested"`. Keep the current unknown-phase error
   expectation unchanged in this step; Step 13 updates it to the new valid
   phase list. Do not edit `lib/gamio/commands/collect.ex` in this step;
   `sum_counts/1` already copies every key present in `file.counts`, so
   `coverage` and `issue` appear with 0.

**Red check:** before Do.1–Do.2, the extractor tests fail on five phases and
missing phase records; the updated golden has seven phase records.

**Validate:** `mix test test/gamio/extract/elixir_test.exs test/gamio/commands/collect_test.exs`

**Expect:** exit 0, 0 failures.

**If it fails:** a golden mismatch naming line order means the three lines
were inserted after `groups`; phase records sort by `name`. If
`FactsExtractor.Facts.write/12` raises `UndefinedFunctionError`, the
`extractor.exs` call still passes ten arguments.

### Step 10 — Coverage importer in the Elixir extractor

**Covers:** AC1, AC2, AC12

**Files:**
- create `priv/extractors/elixir/coverage.ex`
- edit `priv/extractors/elixir/extractor.exs`
- edit `lib/gamio/extract/elixir.ex`
- edit `test/support/elixir_project.ex`
- edit `test/gamio/extract/elixir_test.exs`

**Do:**
1. In `test/support/elixir_project.ex`, add public
   `@doc`/`@spec export_coverage(String.t(), String.t()) :: :ok`:
   1. `compile_project(root)`.
   2. Take `Path.wildcard(Path.join([root, "_build", "*", "lib",
      "*", "ebin", "*.beam"])) |> Enum.sort()`.
   3. Start cover: `:cover.start()` returns `{:ok, _pid}` or `{:error,
      {:already_started, _pid}}`; both continue. Any other result raises
      `RuntimeError` with `inspect(result)`.
   4. For each beam path call `:cover.compile_beam(path)`; collect the
      returned module atoms in order; raise on any non-`{:ok, mod}` result.
   5. Find the module atom whose `Atom.to_string/1` is
      `"Elixir.SampleApp.Accounts"` and call `apply(mod, :create_user,
      [%{id: 1}])`; ignore its return value.
   6. Call `:cover.export(out_path, mods)`; raise unless `:ok`.
   7. Call `:cover.stop()`; for each module atom call `:code.purge(mod)` and
      `:code.delete(mod)`; return `:ok`.
2. Create `priv/extractors/elixir/coverage.ex` defining
   `FactsExtractor.Coverage` with `@moduledoc false` and one public function
   `@spec collect(String.t(), [map()], [map()]) :: {:ok, {[map()],
   [map()]}} | {:error, String.t()}` taking `(path, units, symbols)` where
   `units` and `symbols` are record maps of the final source facts:
   1. Start cover as in Do.1.3; on other result return `{:error, "Cannot
      start :cover: #{inspect(result)}."}`. Always call `:cover.stop()`
      before returning on every path after a successful start.
   2. Call `:cover.import(path)`; on `{:error, reason}` return `{:error,
      "Cannot read coverage file #{path}: #{inspect(reason)}."}`.
   3. `mods = :cover.imported_modules()`; for each atom `mod`:
      `name = Atom.to_string(mod) |> String.replace_prefix("Elixir.", "")`.
      Find recorded unit in `units` whose `"name" == name` and
      `"language" == "elixir"`; if none, add unresolved `%{"record" =>
      "unresolved", "phase" => "coverage", "file" => nil, "line" => nil,
      "ref" => name, "reason" => "module not found in the recorded units"}`
      and continue. If found, call `:cover.analyse(mod, :calls, :line)`; on
      `{:ok, entries}` keep entries `{line, count}` with integer line > 0;
      on error return `{:error, "Cannot analyse coverage for #{name}:
      #{inspect(reason)}."}`. Build the module row `%{"record" =>
      "coverage", "unit" => name, "symbol" => nil, "covered_lines" =>
      count(count > 0), "relevant_lines" => length(entries)}` and for each
      recorded symbol of that unit (all `symbols` records with `"unit" ==
      name` and `"language" == "elixir"`) take entries whose line is between
      `"line_start"` and `"line_end"` inclusive; when that list is non-empty
      add a symbol row with `"symbol" => %{"name" => symbol["name"], "arity"
      => symbol["arity"], "kind" => symbol["kind"]}` and the covered and
      relevant counts over those entries.
   4. Sort coverage records by `{unit, symbol_name_or_empty,
      symbol_arity_or_minus_one, symbol_kind_or_empty}`; sort unresolved by
      `{phase, file_or_empty, line_or_zero, ref}`; return `{:ok, {coverage,
      unresolved}}`.
3. In `extractor.exs`:
   1. Add `Code.require_file("coverage.ex", __DIR__)` with the other
      requires.
   2. Parse args key `"coverage"` (path or nil). Requested set includes
      `"coverage"` when the phase list has it.
3. In `extractor.exs`:
   1. Add `Code.require_file("coverage.ex", __DIR__)` with the other
      requires.
   2. Parse args key `"coverage"` (path or nil). Requested set includes
      `"coverage"` when the phase list has it.
   3. Extend the entry's support rule so the groups collection and the
      source phase also run when `"coverage"` is in the requested set: when
      `"coverage"` is requested and `"source"` is not in the requested set,
      the source phase record is `"ok"` with message `"recorded to support
      the requested phases"`; when `"groups"` is not in the requested set,
      the groups phase record is `"ok"` with the same support message.
      `"coverage"` without `"source"` implies source exactly as `"xref"`
      does in feature 004's entry rule 4.
   4. After the beam phase and before writing the file, run the coverage
      phase when `"coverage"` is in the requested set: if `args["coverage"]`
      is nil record phase `"failed"` with message `"missing --coverage
      path"` and empty lists; otherwise call
      `FactsExtractor.Coverage.collect(args["coverage"], written_units,
      source_symbols)` where `written_units` is the value
      currently passed as the `units` argument to
      `FactsExtractor.Facts.write/12` and `source_symbols` is the symbol
      list from the source phase, inside the same `try/rescue` pattern as
      xref (`"failed"` with `Exception.message(error)` on rescue). On
      `{:ok, {coverage, unresolved}}` record phase `"ok"`, message nil,
      counts `%{"coverage" => length(coverage)}` plus `"unresolved"` when
      `length(unresolved) > 0`, and assign `coverage_records`,
      `coverage_unresolved`. On `{:error, message}` record `"failed"` with
      message and empty lists. When not requested record `"skipped"` /
      `"not requested"`, counts `%{}`, empty lists.
   5. Merge `coverage_unresolved` into the unresolved list passed to
      `FactsExtractor.Facts.write/12`, and pass `coverage_records` as the
      coverage argument (issues remain `[]` until Step 11).
4. In `lib/gamio/extract/elixir.ex`: add the `@external_resource` line and
   `@sources` pair for `coverage.ex` using the existing
   `Path.expand("../../../priv/extractors/elixir/coverage.ex", __DIR__)`
   form. Read `opts[:coverage]` (default `nil`); when not nil append
   `"--coverage", path` to the `mix run` argument list after
   `--extractor-version`. Change no other launcher behaviour.
5. Add to `test/gamio/extract/elixir_test.exs`:
   - `"coverage phase records module and symbol coverage from a coverdata
     file"`: create tmp root, `ElixirProject.single_project(root)`, make a
     tmp path `cov`, call `ElixirProject.export_coverage(root, cov)`; call
     `Elixir.run(root, out, phases: ["coverage"], coverage: cov)`;
     decode; `phases["coverage"]["status"] == "ok"`, counts has
     `"coverage"` equal to `length(coverage_records)` and greater than 0;
     `phases["source"]["status"] == "ok"` with message `"recorded to support
     the requested phases"`, `phases["groups"]["status"] == "ok"` with the
     same message, beam/xref/credo/ecto are `"skipped"`/`"not requested"`.
     Find coverage record `unit == "SampleApp.Accounts", symbol == nil`:
     assert `is_integer(covered_lines)`, `is_integer(relevant_lines)`,
     `relevant_lines > 0`, `covered_lines >= 0`, `covered_lines <=
     relevant_lines`. Find symbol coverage for `create_user` arity 1 kind
     `"def"`: assert `relevant_lines > 0` and `covered_lines <=
     relevant_lines`; assert `records_second == coverage_records` when the
     run is repeated to a second out file (decode and compare coverage
     records).
   - `"coverage phase fails with a plain message on a missing or invalid
     file"`: `Elixir.run(root, out, phases: ["coverage"], coverage:
     Path.join(root, "missing.coverdata"))` returns `{:ok, out}`; decoded
     phase coverage status `"failed"` and message starts with `"Cannot read
     coverage file "`; write `"not cover data"` to a tmp file and run again;
     status `"failed"` and message starts with `"Cannot read coverage
     file "`. `length(coverage records) == 0`.
   - `"coverage phase is skipped when not requested"`: `Elixir.run(root, out,
     phases: ["source"])` yields coverage skipped/not requested and zero
     coverage records.

**Red check:** before Do.1–Do.4, the new tests fail because
`Gamio.Extract.Elixir.run/3` rejects the unknown `:coverage` option or the
coverage phase stays skipped.

**Validate:** `mix test test/gamio/extract/elixir_test.exs test/support/elixir_project_test.exs`

**Expect:** exit 0, 0 failures.

**If it fails:** if `:cover.imported_modules()` returns [] after import, the
coverdata file was exported with `:cover.export(out_path, mods)` using
module atoms that are not listed; probe `:cover.imported_modules()` in the
helper with `elixir -pa ...` before changing importer logic. If
`Symbol arity -1` appears in coverage records for a symbol row, the unit
list was passed instead of the symbol list. If `:cover.start()` fails with
`already_started`, the already-started branch is missing.

### Step 11 — Credo importer in the Elixir extractor

**Covers:** AC3, AC12

**Files:**
- create `priv/extractors/elixir/credo.ex`
- create `test/fixtures/credo_sample.json`
- edit `priv/extractors/elixir/extractor.exs`
- edit `lib/gamio/extract/elixir.ex`
- edit `test/gamio/extract/elixir_test.exs`

**Do:**
1. Create `test/fixtures/credo_sample.json` with exactly this content:

```json
{
  "issues": [
    {
      "check": "Credo.Check.Readability.ModuleDoc",
      "category": "design",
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
      "category": "warning",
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
   with `@moduledoc false` and one public function `@spec collect(String.t())
   :: {:ok, [map()]} | {:error, String.t()}`:
   1. `File.read(path)`; on `{:error, reason}` return `{:error, "Cannot read
      Credo JSON file #{path}: #{inspect(reason)}."}`.
   2. `FactsExtractor.JSON.decode(content)`; on `{:error, reason}` return
      `{:error, "Invalid Credo JSON: #{reason}."}`.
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
      => issue["line_no"], "message" => issue["message"]}`. `module_from_scope(nil)`
      is `nil`; `module_from_scope("")` is `nil`; otherwise split on `"."`,
      drop the last segment when it starts with a lowercase letter `a-z` or
      `_` and more than one segment remains, join with `"."`, and return
      `nil` when the result is `""`.
   6. Sort by `{check, severity, module_or_empty, file, line, message}` and
      drop later duplicates with the same key; return `{:ok, issues}`.
3. In `extractor.exs`:
   1. Add `Code.require_file("credo.ex", __DIR__)` to requires.
   2. Parse `args["credo-json"]`.
   3. Run the credo phase when `"credo"` is in the requested set: if
      `args["credo-json"]` is nil record `"failed"` with message `"missing
      --credo-json path"`; otherwise call `FactsExtractor.Credo.collect(path)`
      in the same `try/rescue` pattern. On ok record `"ok"`, message nil,
      counts `%{"issue" => length(issues)}` and assign `issue_records`; on
      error record `"failed"` with the message and `issue_records = []`.
      When not requested record `"skipped"`/`"not requested"`, counts `%{}`,
      `issue_records = []`.
   4. Pass `issue_records` as the final argument to
      `FactsExtractor.Facts.write/12`.
4. In `lib/gamio/extract/elixir.ex`: embed `credo.ex` with the same two
   lines as Step 10; read `opts[:credo_json]` (default `nil`) and append
   `"--credo-json", path` to the `mix run` arguments when not nil.
5. Add to `test/gamio/extract/elixir_test.exs`:
   - `"credo phase stores issues with check, severity, module, file, line
     and message"`: create tmp root with `single_project`; call
     `Elixir.run(root, out, phases: ["credo"], credo_json:
     Path.expand("test/fixtures/credo_sample.json"))`; decoded issues equal
     exactly:

```elixir
[
  %{"record" => "issue", "check" => "Credo.Check.Readability.ModuleDoc",
    "severity" => "design", "module" => "SampleApp.Accounts",
    "file" => "lib/sample_app/accounts.ex", "line" => 1,
    "message" => "Modules should have a @moduledoc tag."},
  %{"record" => "issue", "check" => "Credo.Check.Refactor.CyclomaticComplexity",
    "severity" => "warning", "module" => "SampleApp.Accounts",
    "file" => "lib/sample_app/accounts.ex", "line" => 6,
    "message" => "Function is too complex (complexity is 12, max is 7)."}
]
```

     Assert phase credo status `"ok"` and counts `%{"issue" => 2}`; groups
     and source are `"skipped"` with `"not requested"`; all other phases
     skipped.
   - `"credo phase fails with plain messages on missing or invalid JSON"`:
     missing path -> phase credo status failed, message starts `"Cannot read
     Credo JSON file "`; write `"{bad"` to tmp file -> failed, message
     starts `"Invalid Credo JSON: "`; write `"{\"nope\":[]}"` -> failed,
     message equals `Invalid Credo JSON: expected an object with an "issues"
     array.`; write `{"issues":[{"check":1}]}` -> failed, message equals
     `Invalid Credo JSON: issue 0 field "check" must be a string.`.

**Red check:** before Do.2–Do.4, the new test fails because the credo phase
is skipped or `:credo_json` is not accepted by the launcher.

**Validate:** `mix test test/gamio/extract/elixir_test.exs`

**Expect:** exit 0, 0 failures.

**If it fails:** if the second fixture issue has module
`"SampleApp.Accounts.create_user"`, the module-from-scope rule did not trim
the lowercase last segment; if the first issue comes after the second, the
sort key is on `check` ascending (`Readability` before `Refactor`).

### Step 12 — Ecto importer in the Elixir extractor

**Covers:** AC4

**Files:**
- create `priv/extractors/elixir/ecto.ex`
- edit `priv/extractors/elixir/extractor.exs`
- edit `lib/gamio/extract/elixir.ex`
- edit `test/support/elixir_project.ex`
- edit `test/gamio/extract/elixir_test.exs`

**Do:**
1. Add `@doc`/`@spec ecto_project(String.t()) :: :ok` to
   `Gamio.Test.ElixirProject`: write the ten single-app files plus these
   three files with exact content (no leading blank line):
   `lib/sample_app/blog/author.ex`:

```elixir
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
```

   `lib/sample_app/blog/post.ex`:

```elixir
defmodule SampleApp.Blog.Post do
  @moduledoc "Sample post."
  use Ecto.Schema

  alias SampleApp.Blog.Comment

  schema "posts" do
    belongs_to :author, SampleApp.Blog.Author
    has_many :comments, Comment
  end
end
```

   `lib/sample_app/blog/comment.ex`:

```elixir
defmodule SampleApp.Blog.Comment do
  @moduledoc "Sample comment."
  use Ecto.Schema

  schema "comments" do
    belongs_to :post, SampleApp.Blog.Post
  end
end
```

2. Create `priv/extractors/elixir/ecto.ex` defining `FactsExtractor.Ecto`
   with `@moduledoc false` and one public function `@spec collect(String.t(),
   map(), [map()]) :: {[map()], [map()], [map()]}` returning `{edge_kinds,
   edges, unresolved}` taking `(root, internal, units)` where `internal` is
   the groups-phase internal map (`"groups"` list) and `units` the final
   recorded unit records:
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
      name keep the set of modules whose body contains a direct `use` call
      `{"use", _, [{:__aliases__, _, ["Ecto", "Schema"]} | _]}` (schema
      modules), the direct `alias` statements (`{"alias", _, [alias_ast |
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
      candidate present in the recorded unit name set of language `"elixir"`.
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
      schema modules"}` even when there are no edges. Deduplicate edges by
      the Facts natural key ignoring line keeping the smallest integer line;
      deduplicate unresolved by `{phase, file, line, ref}`; sort edges by
      the facts-key order from Step 9 and unresolved by
      `{phase, file_or_empty, line_or_zero, ref}`. Return `{edge_kinds,
      edges, unresolved}`.
3. In `extractor.exs`:
   1. Add `Code.require_file("ecto.ex", __DIR__)` to requires.
   2. Extend the entry's support rule so the groups collection and the
      source phase also run when `"ecto"` is in the requested set: with
      `"ecto"` requested and `"source"` not requested, the source phase
      record is `"ok"` with message `"recorded to support the requested
      phases"`; with `"groups"` not requested, the groups phase record uses
      the same support message.
   3. After beam/coverage/credo phases run the ecto phase when `"ecto"` is
      in the requested set by calling `FactsExtractor.Ecto.collect(root,
      internal, written_units)` where `written_units` is the value currently
      passed as the `units` argument to `FactsExtractor.Facts.write/12`, in
      the same `try/rescue` pattern; on ok record phase `"ok"`, message nil,
      counts `%{"edge_kind" => length(edge_kinds), "edge" =>
      length(edges)}` plus `"unresolved"` when non-empty; merge `edge_kinds`
      into the edge-kind list passed to `Facts.write/12`, merge `edges` into
      the edge list, and merge unresolved into the unresolved list. On error
      record `"failed"` with the message and merge nothing. When not
      requested record `"skipped"` / `"not requested"`, counts `%{}` and merge
      nothing.
4. In `lib/gamio/extract/elixir.ex`: embed `ecto.ex` with the same two
   lines. The launcher needs no new option for Ecto.
5. Add to `test/gamio/extract/elixir_test.exs`:
   - `"ecto phase records associations as ecto_assoc edges and resolves
     through chains"`: tmp root, `ElixirProject.ecto_project(root)`, call
     `Elixir.run(root, out, phases: ["ecto"])`; decode; assert phase ecto
     `"ok"` with counts `%{"edge_kind" => 1, "edge" => 5}`; assert edge_kind
     records equal `[%{"record" => "edge_kind", "name" => "ecto_assoc",
     "compile_time" => false, "meaning" => "an Ecto association between two
     schema modules"}]`; assert edges equal these five maps in this order:

```elixir
[
  %{"record" => "edge", "kind" => "ecto_assoc", "from_unit" => "SampleApp.Blog.Author",
    "from_symbol" => nil, "to_unit" => "SampleApp.Blog.Comment", "to_symbol" => nil,
    "file" => "lib/sample_app/blog/author.ex", "line" => 10},
  %{"record" => "edge", "kind" => "ecto_assoc", "from_unit" => "SampleApp.Blog.Author",
    "from_symbol" => nil, "to_unit" => "SampleApp.Blog.Post", "to_symbol" => nil,
    "file" => "lib/sample_app/blog/author.ex", "line" => 9},
  %{"record" => "edge", "kind" => "ecto_assoc", "from_unit" => "SampleApp.Blog.Comment",
    "from_symbol" => nil, "to_unit" => "SampleApp.Blog.Post", "to_symbol" => nil,
    "file" => "lib/sample_app/blog/comment.ex", "line" => 6},
  %{"record" => "edge", "kind" => "ecto_assoc", "from_unit" => "SampleApp.Blog.Post",
    "from_symbol" => nil, "to_unit" => "SampleApp.Blog.Author", "to_symbol" => nil,
    "file" => "lib/sample_app/blog/post.ex", "line" => 8},
  %{"record" => "edge", "kind" => "ecto_assoc", "from_unit" => "SampleApp.Blog.Post",
    "from_symbol" => nil, "to_unit" => "SampleApp.Blog.Comment", "to_symbol" => nil,
    "file" => "lib/sample_app/blog/post.ex", "line" => 9}
]
```

     Assert unresolved records `[]`; source and groups phases are `"ok"` with
     message `"recorded to support the requested phases"`.
   - `"an unresolvable association is an unresolved reference"`: same tmp
     root; write `lib/sample_app/blog/broken.ex` with:

```elixir
defmodule SampleApp.Blog.Broken do
  @moduledoc "Broken associations."
  use Ecto.Schema

  schema "broken" do
    has_many :things, Missing
    has_many :ghosts, through: [:nope, :x]
  end
end
```

     run `phases: ["ecto"]`; assert unresolved records include exactly
     `%{"record" => "unresolved", "phase" => "ecto", "file" =>
     "lib/sample_app/blog/broken.ex", "line" => 6, "ref" => "Missing",
     "reason" => "association target module not found in the recorded
     units"}` and `%{"record" => "unresolved", "phase" => "ecto", "file" =>
     "lib/sample_app/blog/broken.ex", "line" => 7, "ref" =>
     "SampleApp.Blog.Broken.nope", "reason" => "through association not
     found"}`; no edge from `SampleApp.Blog.Broken`.
   - `"ecto phase is skipped when not requested"`: `Elixir.run(root, out)`
     on `single_project` has ecto skipped/not requested and no `ecto_assoc`
     edge kind or edge.

**Red check:** before Do.2–Do.4, the new tests fail because the ecto phase
is skipped and `ecto_project/1` does not exist.

**Validate:** `mix test test/gamio/extract/elixir_test.exs test/support/elixir_project_test.exs`

**Expect:** exit 0, 0 failures.

**If it fails:** if the through edge is missing, check the chain resolves
`"posts"` on Author to Post and `"comments"` on Post to Comment; if the
fixture line numbers differ, count the lines in Do.1 content (no leading
blank line). If `alias` resolution returns `SampleApp.Blog.Post` for Comment,
the alias map key is the last segment, not the whole string.

### Step 13 — Collect importers, phases and the coverage-absence warning

**Covers:** AC2, AC17

**Files:**
- edit `lib/gamio/commands/collect.ex`
- edit `test/gamio/commands/collect_test.exs`

**Do:**
1. In `Gamio.Commands.Collect`:
   - `Options.validate(opts, "collect", ["root", "language", "db", "phases",
     "include-deps", "coverage", "credo-json"])`.
   - `parse_phases/1`: accepted values become `["source", "beam", "groups",
     "xref", "coverage", "credo", "ecto"]`; default stays `["source", "beam",
     "groups", "xref"]`; error message becomes `Option --phases needs a
     comma-separated subset of source, beam, groups, xref, coverage, credo,
     ecto, got "#{value}".`.
   - Add path validation before `ensure_clean` after phase parsing:
     - when `opts["coverage"] == ""` return `{:error, "Option --coverage
       needs a file path."}`; when `opts["credo-json"] == ""` return
       `{:error, "Option --credo-json needs a file path."}`.
     - when `phases` includes `"coverage"` and `opts["coverage"]` is absent
       return `{:error, "Option --phases includes \"coverage\" but --coverage
       is missing."}`; when `phases` includes `"credo"` and
       `opts["credo-json"]` is absent return `{:error, "Option --phases
       includes \"credo\" but --credo-json is missing."}`.
     - effective phases: start from the parsed `phases` list; when
       `opts["coverage"]` is present append `"coverage"` if absent; when
       `opts["credo-json"]` is present append `"credo"` if absent. Resolve
       `coverage_path = opts["coverage"] && Path.expand(opts["coverage"],
       cwd)` and `credo_path = opts["credo-json"] && Path.expand(opts
       ["credo-json"], cwd)`.
   - Mixed-language rule: when `(phases_given? or include_deps == true or
     opts["coverage"] or opts["credo-json"]) and languages != ["elixir"]`
     return `{:error, "Options --phases, --include-deps, --coverage and
     --credo-json apply only to elixir, but the detected languages are
     #{Enum.join(languages, ", ")}."}` before resolving or running.
   - Pass to `Gamio.Extract.Elixir.run/3`: `phases: effective_phases,
     include_deps: include_deps, coverage: coverage_path, credo_json:
     credo_path`.
   - After storing the run, append the warning
     `"No coverage data was collected; coverage is stored as absent for this
     run."` to the file warnings when `"elixir"` is in the detected
     languages and `opts["coverage"]` is absent; no warning when the path is
     present.
   - Add `"coverage"` and `"issue"` to the `sum_counts/1` empty keys list.
2. Update `test/gamio/commands/collect_test.exs`:
   - The unknown-phase expected message becomes the new valid list in Do.1.
   - The mixed-language test expected message becomes `Options --phases,
     --include-deps, --coverage and --credo-json apply only to elixir, but
     the detected languages are elixir, go.`
   - Existing success tests on Elixir without `--coverage` now return
     `warnings: ["No coverage data was collected; coverage is stored as
     absent for this run."]`; update assertions that expected `warnings: []`
     on successful Elixir collects (calls using fake external languages
     still have no warning).
   - Add tests:
     - `"collect without --coverage warns and records the coverage phase
       skipped"`: single project tracked; call collect; assert `{:ok, %{data:
       data, warnings: ["No coverage data was collected; coverage is stored
       as absent for this run."]}}`; the Elixir source phases map has
       coverage status `"skipped"` message `"not requested"`; counts
       `"coverage" == 0`, `"issue" == 0`, `"phase" == 7`; store has zero
       coverage rows (query via `Reader.analysis_data` coverage == []).
     - `"collect --coverage imports coverage and implies source and groups"`:
       single project tracked; export coverage with
       `ElixirProject.export_coverage(root, cov)`; call collect with
       `%{"coverage" => cov}` (no `phases`); assert the absence warning is
       not in `warnings`, counts coverage > 0, phases coverage ok, source ok
       message `nil` (requested by default), groups ok;
       `Reader.analysis_data` coverage length equals counts coverage.
     - `"collect --credo-json imports issues without running Credo"`: single
       project tracked; call with `%{"credo-json" => Path.expand(
       "test/fixtures/credo_sample.json")}`; assert counts issue 2; phases
       credo ok; issues stored; warnings include the coverage absence
       warning; the fixture project has no `credo` dependency, proving Credo
       did not run inside it.
     - `"collect --phases ecto records associations and implies source and
       groups"`: `ecto_project` tracked; call with `%{"phases" => "ecto"}`;
       assert `"edge_kind" == 1`, `"edge" == 5`, `"unresolved" == 0`; phases
       ecto ok, source/groups ok message `"recorded to support the requested
       phases"`, beam/xref/coverage/credo skipped `"not requested"`.
     - `"coverage and credo phases require their path options"`: call with
       `%{"phases" => "coverage"}` expects `Option --phases includes
       "coverage" but --coverage is missing.` and refute the db; call with
       `%{"phases" => "credo"}` expects `Option --phases includes "credo"
       but --credo-json is missing.`; call with `%{"coverage" => ""}` expects
       `Option --coverage needs a file path.`; call with `%{"credo-json" =>
       ""}` expects `Option --credo-json needs a file path.`.
     - `"importer paths on a mixed-language project fail before running"`:
       root with `mix.exs` and `go.mod` tracked; call with `%{"coverage" =>
       "x.coverdata"}` expects the mixed-language message naming elixir, go
       and refute the db; call with `%{"credo-json" => "x.json"}` same.
     - `"collect upgrades a version 1 store keeping its runs"`: make a
       database with the current schema, then execute `DROP TABLE coverage`,
       `DROP TABLE issues`, `UPDATE meta SET value = '1' WHERE key =
       'schema_version'` and insert a run row `(1, '/old', 'oldsha',
       '2026-12-20T10:00:00Z', '2026-12-20T10:00:01Z')` using
       `Exqlite.Sqlite3.execute/2`; track a single project; call collect on
       it; assert `{:ok, %{data: %{"run_id" => 2}}}`; open store read-only
       and assert `meta` schema_version is `"2"`, `coverage` and `issues`
       tables exist, and run 1 still has root `"/old"` and git SHA
       `"oldsha"`.
     - `"a missing coverage file fails the collect naming the phase and
       stores nothing"`: single project tracked; call with `%{"coverage" =>
       Path.join(root, "none.coverdata")}`; assert `{:error, message}` with
       `String.starts_with?(message, "Cannot collect: phase \"coverage\"
       failed: Cannot read coverage file ")` and refute the db exists. Same
       for an invalid Credo JSON path with message starting `Cannot collect:
       phase "credo" failed: Invalid Credo JSON: `.

**Red check:** before Do.1, the new options are rejected as unknown and
existing success tests still see no absence warning.

**Validate:** `mix test test/gamio/commands/collect_test.exs`

**Expect:** exit 0, 0 failures.

**If it fails:** if `collect --coverage` leaves source phase skipped, the
effective phase list did not append coverage or the extractor entry did not
imply source for coverage; check both. If a fake external-language collect
now warns, the warning condition must also require `"elixir" in languages`.

### Step 14 — Analysis fixture with imported data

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
   schema modules"}`; `"edges"` = the existing five plus `%{"language" =>
   "elixir", "kind" => "ecto_assoc", "from_unit" => "Shop.Accounts",
   "from_symbol" => nil, "to_unit" => "Shop.Billing", "to_symbol" => nil,
   "file" => "lib/shop/accounts.ex", "line" => 8}`.
2. Add test `"sample_with_imports adds phases, coverage, issues and an ecto
   edge"` to `AnalysisDataTest`: assert phases names include coverage and
   ecto with ok, `length(data["coverage"]) == 3`, `data["issues"] == []`,
   last edge kind name `"ecto_assoc"`, `length(data["edges"]) == 6`, and the
   original `sample()` has no `"phases"` key.

**Red check:** the new test fails before Do.1 with an undefined function.

**Validate:** `mix test test/support/analysis_data_test.exs`

**Expect:** exit 0, 0 failures.

**If it fails:** if `Map.merge` removes a sample key, pass the base map as
the first argument to `Map.merge/2`; the override edges list must include the
five existing edges.

### Step 15 — Risk analysis `risk.untested_complexity`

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
     (create_user: complexity 8, uncovered 6, score 48; charge: complexity
     6, uncovered 3, score 18); the first finding equals:

```elixir
%{
  "id" => "risk.untested_complexity:Shop.Accounts.create_user/1",
  "severity" => "medium",
  "title" => "Complex function with poor coverage",
  "subject" => "Shop.Accounts.create_user/1",
  "metrics" => %{"complexity" => 8, "covered_lines" => 2,
    "relevant_lines" => 8, "uncovered_lines" => 6, "risk_score" => 48},
  "evidence" => [%{"file" => "lib/shop/accounts.ex", "line" => 4}],
  "rationale" => "Cyclomatic complexity 8; 2 of 8 lines covered (6 uncovered); risk score 48."
}
```

     second has metrics complexity 6, covered 5, relevant 8, uncovered 3,
     score 18, severity `"low"`.
   - `"applies the complexity threshold, scope and limit"`: with
     `%{"scope" => "Shop.Billing"}` returns only charge; with
     `%{"limit" => 1}` returns only create_user; mutate a copy with
     create_user complexity 4 and require `{:ok, []}` when no other symbol
     passes (remove charge coverage row too); symbol with coverage ratio
     exactly 0.8 (covered 8 relevant 10) does not qualify; missing coverage
     row for a complex symbol does not qualify.
   - `"refuses runs without coverage data with the missing-data message"`:
     `RiskUntestedComplexity.run(AnalysisData.sample(), %{}) == {:error,
     "This run has no coverage data. Run gamio collect with --coverage
     PATH."}`; run with phases present but no coverage phase ok returns the
     same error.
   - `"invalid parameters are refused with exact messages"`: unknown
     parameter `"nope"` gives `Unknown parameter "nope" for analysis
     "risk.untested_complexity".`; limit `0` gives `Analysis
     "risk.untested_complexity" parameter "limit" needs a positive integer
     no larger than 1000.`; scope `1` gives `Analysis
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
     `Params.scope/2`, limit via `Params.limit/3` default 10. Check coverage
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
     -complexity, unit, name, arity_or_minus_one, kind}`. Take limit. Label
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

**Validate:** `mix test test/gamio/analysis/risk_untested_complexity_test.exs`

**Expect:** exit 0, 0 failures.

**If it fails:** if charge appears before create_user, the score descending
sort sign is missing; if a 0.8 ratio symbol qualifies, the strict comparison
`covered * 5 < relevant * 4` was written `<=`.

### Step 16 — Ecto graph analysis `data.ecto_graph`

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
      "file" => "lib/shop/accounts.ex", "line" => 8}]
  },
  "evidence" => [%{"file" => "lib/shop/accounts.ex", "line" => 8}],
  "rationale" => "2 Ecto schema modules connected by 1 association edges of kind ecto_assoc."
}
```

   - `"scope keeps only the subgraph whose endpoints match the namespace"`:
     with `"scope" => "Shop.Accounts"` returns no finding (`{:ok, []}`)
     because Billing is outside; with `"scope" => "Shop"` returns the
     finding. Add another `ecto_assoc` edge from `Shop.Billing` to
     `Shop.Ledger` on a copy and assert nodes/edges sorted by `{from, to,
     file, line}`.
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

**Validate:** `mix test test/gamio/analysis/data_ecto_graph_test.exs`

**Expect:** exit 0, 0 failures.

**If it fails:** if scope `"Shop"` excludes `Shop.Accounts`, the helper used
a plain prefix without the dot boundary; use `Params.in_scope?/2`.

### Step 17 — Analysis catalog and describe goldens add the two analyses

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
     "lib/shop/post.ex", "line" => 6}]}, "evidence" => [%{"file" =>
     "lib/shop/post.ex", "line" => 6}], "rationale" => "2 Ecto schema
     modules connected by 1 association edges of kind ecto_assoc."}]`.

**Red check:** before Do.1, the catalog tests fail with 9 ids and undefined
modules; the describe golden decoded comparison fails on missing ids.

**Validate:** `mix test test/gamio/analysis/catalog_test.exs test/gamio/commands/describe_test.exs test/gamio/commands/analyze_test.exs`

**Expect:** exit 0, 0 failures.

**If it fails:** an analysis entry order mismatch means `@analyses` order must
match sorted id; if the describe golden fails on a parameter default, the
limit default is 10 not 100.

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

**Validate:** `mix test test/gamio/render/mermaid_test.exs`

**Expect:** exit 0, 0 failures.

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
      "file" => "lib/a.ex", "line" => 2}]
  },
  "ecto_graph" => %{
    "nodes" => [%{"language" => "elixir", "name" => "Shop.Post"}],
    "edges" => []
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
     + `\n````; when `document["ecto_graph"]` is a map add blank line,
     `## Ecto association graph`, blank line, fenced Mermaid block with
     `Mermaid.graph(ecto_graph)`; for each section in `"sections"` order add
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

**Validate:** `mix test test/gamio/render/markdown_test.exs`

**Expect:** exit 0, 0 failures.

**If it fails:** a missing blank line in the exact string means `Enum.join`
of list blocks without `""`; build sections as lists of lines joined with
`"\n"` and join blocks with `"\n\n"`.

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

**Validate:** `mix test test/gamio/render/table_test.exs`

**Expect:** exit 0, 0 failures.

**If it fails:** if a rationale cell keeps a newline, replace `"\r"` and
`"\n"` separately as specified; if the separator row differs, copy the exact
literal from Do.2.

### Step 21 — Pure report builder

**Covers:** AC8, AC11, AC14

**Files:**
- create `lib/gamio/domain/report.ex`
- create `test/gamio/domain/report_test.exs`

**Do:**
1. Write `Gamio.ReportTest` (`use ExUnit.Case, async: true`, aliases
   `Gamio.Report`, `Gamio.Test.AnalysisData`) with:
   - `"build/4 composes the overview document in fixed order"`: call
     `Report.build("overview", nil, %{"id" => 1, "root" => "/tmp/r",
     "git_sha" => "abc123"}, AnalysisData.sample_with_imports())`; assert
     document `"profile" == "overview"`, `"scope" == nil`, `"run"` equals
     input run map, `"graph"` nodes names include all 4 sample units and
     edges length 6; section ids equal `["size.largest_modules",
     "complexity.hotspots", "coupling.hubs", "coupling.cycles",
     "coupling.compile_time_chains", "data.ecto_graph"]`; all sections
     status `"ok"`; `"ecto_graph"` is a map with nodes `["Shop.Accounts",
     "Shop.Billing"]` and one edge.
   - `"build/4 composes boundaries and risk profiles and missing data notes"`:
     boundaries section ids `["boundaries.cross_app",
     "boundaries.namespace_leaks", "coupling.cycles"]`; risk section ids
     `["risk.untested_complexity", "complexity.hotspots", "coupling.hubs",
     "hygiene.undocumented_public", "hygiene.dead_candidates"]`; for risk,
     `risk.untested_complexity` status `"ok"` on the imports sample; on
     `AnalysisData.sample()` (no coverage/ecto phases) overview's
     `data.ecto_graph` section has status `"missing"`, message `"This run has
     no Ecto association data. Run gamio collect with --phases ecto."`, and
     `"ecto_graph"` is nil; risk's `risk.untested_complexity` section has
     status `"missing"` with coverage message.
   - `"build/4 filters the graph and analysis inputs by namespace scope"`:
     call scope `"Shop.Accounts"` on sample_with_imports; graph node names
     all satisfy `Params.in_scope?(name, "Shop.Accounts")` (Shop.Accounts and
     Shop.Accounts.Internal.Cache);
     the `data.ecto_graph` section has status `"ok"` and `"findings" => []`
     because Billing is excluded; risk finds only create_user.
   - `"build/4 does not call the shell or evaluate code"`: assert building
     twice returns equal maps; no OS process is started (covered by Credo
     check; test asserts the builder returns a plain map with string keys).
2. Create `lib/gamio/domain/report.ex` defining `Gamio.Report` with
   `@moduledoc`, `@type document`, and one public `@doc`/`@spec build(String.t(),
   String.t() | nil, map(), map()) :: map()`:
   1. Profile sections tables exactly as Q1:
      overview aliases `[SizeLargestModules, ComplexityHotspots,
      CouplingHubs, CouplingCycles, CouplingCompileTimeChains,
      DataEctoGraph]`; boundaries `[BoundariesCrossApp,
      BoundariesNamespaceLeaks, CouplingCycles]`; risk
      `[RiskUntestedComplexity, ComplexityHotspots, CouplingHubs,
      HygieneUndocumentedPublic, HygieneDeadCandidates]`.
   2. For each analysis module call `module.run(snapshot, params)` where
      `params` is `%{}` when scope nil else `%{"scope" => scope}`; map
      `{:ok, findings}` to `%{"id" => module.id(), "question" =>
      module.describe()["question"], "status" => "ok", "message" => nil,
      "findings" => findings}` and `{:error, message}` to status `"missing"`,
      message, findings `[]`.
   3. Scoped graph: keep units whose `"name"` satisfies
      `Gamio.Analysis.Params.in_scope?(name, scope)`; node keys
      `{language, name}`; map nodes to `%{"language" => ..., "name" => ...}`
      sorted by `{language, name}`; keep edges whose `{language, from_unit}`
      and `{language, to_unit}` are both node keys, mapped to
      `%{"language" => ..., "kind" => ..., "from_unit" => ...,
      "to_unit" => ..., "file" => ..., "line" => ...}`, sorted by
      `{language, from_unit, to_unit, kind, file, line || 0}`.
   4. Ecto graph: only for profile `"overview"`, when the
      `data.ecto_graph` section has status `"ok"` and non-empty findings,
      take the first finding metrics `"nodes"` (names) and `"edges"`; build
      `%{"nodes" => [%{"language" => "elixir", "name" => name} sorted],
      "edges" => [%{"language" => "elixir", "kind" => "ecto_assoc",
      "from_unit" => ..., "to_unit" => ..., "file" => ..., "line" => ...}
      sorted]}`; otherwise `nil`.
   5. Return `%{"profile" => profile, "scope" => scope, "run" => run,
      "graph" => graph, "ecto_graph" => ecto_graph, "sections" =>
      sections}` with string keys. No file, process, shell or evaluation call.

**Red check:** before Do.2, the test fails with an undefined module.

**Validate:** `mix test test/gamio/domain/report_test.exs`

**Expect:** exit 0, 0 failures.

**If it fails:** if `ecto_graph` is present in boundaries/risk, it must be
built only when profile is `"overview"`; if scope `"Shop.Accounts"` includes
`Shop.Accounts.Internal.Cache` in the sample, that is expected because the
dot-boundary rule includes dotted children.

### Step 22 — Report command, API dispatch and CLI text output

**Covers:** AC8, AC11, AC14, AC15

**Files:**
- create `lib/gamio/commands/report.ex`
- edit `lib/gamio/api.ex`
- edit `lib/gamio/interface/cli.ex`
- create `test/gamio/commands/report_test.exs`
- edit `test/gamio/interface/cli_test.exs`
- create `test/golden/report_overview.md`
- create `test/golden/report_boundaries.md`
- create `test/golden/report_risk.md`
- create then delete `test/gamio/commands/report_golden_probe_test.exs`

**Do:**
1. Write `Gamio.Commands.ReportTest` (`use ExUnit.Case`, aliases
   `Gamio.Interface.CLI`, `Gamio.Test.{Exploration, Sandbox}`) with helpers
   `seed` (fresh dir + db + `Exploration.seed_imports(db)`), `call(db, dir,
   args, extra \\ %{})`, `snapshot`. Tests:
   - `"report overview renders Markdown with dependency and Ecto diagrams"`:
     `CLI.run(["report", "--profile", "overview", "--db", db, "--run", "1"])`
     returns `{text, 0}`; assert `text == File.read!("test/golden/report_overview.md")`.
   - `"report boundaries and risk render their fixed sections"`: run both
     profiles through `CLI.run`, assert exit 0; boundaries text starts
     `# Gamio report: boundaries`, contains `## boundaries.cross_app`, `##
     boundaries.namespace_leaks`, `## coupling.cycles` in that order; risk
     contains `## risk.untested_complexity` first and `##
     hygiene.dead_candidates` last; assert each text contains the substring
     `"```mermaid"` and `"flowchart LR"`; assert boundaries equals
     `File.read!("test/golden/report_boundaries.md")` and risk equals
     `File.read!("test/golden/report_risk.md")`.
   - `"report applies scope and repeating it is deterministic"`: scope
     `"Shop.Accounts"` profile overview returns text with `- Scope:
     Shop.Accounts`, graph text omits `Shop.Billing`; call twice and assert
     equal text.
   - `"missing imported data renders a not-collected note"`: create a second
     db with `Exploration.seed(db)` using the exploration fixture (no
     coverage/issues/ecto phases); risk report on it exits 0 and contains
     `Not collected: This run has no coverage data. Run gamio collect with
     --coverage PATH.` followed by `## complexity.hotspots`; overview report
     exits 0 and its `data.ecto_graph` section contains `Not collected: This
     run has no Ecto association data. Run gamio collect with --phases ecto.`
     and the text does not contain `Ecto association graph`.
   - `"invalid input returns the standard errors"`: with seeded db, API call
     with missing profile returns `{:error, "Option --profile is required;
     choose overview, boundaries or risk."}`; profile `"nope"` returns
     `{:error, ~s{Option --profile must be overview, boundaries or risk,
     got "nope".}}`; extra positional arg returns `Command "report" takes no
     arguments.`; `--scope ""` returns `Option --scope needs a non-empty
     string.`; unknown option `--bogus x` returns `Unknown option --bogus for
     command "report".`; `--run 9` returns `The store at #{db} has no run 9.
     Run gamio runs to list them.`; missing store path returns `No store at
     #{missing}. Run gamio collect first.`; after each error the db snapshot
     is unchanged.
   - `"report leaves the store unchanged"`: snapshot before/after call.
   - `"report is deterministic and writes nothing"`: run twice, compare
     texts and directory listing.
2. Create `lib/gamio/commands/report.ex` defining `Gamio.Commands.Report`
   with `@moduledoc`, `@doc`, and `@spec run([String.t()], map(), keyword())
   :: {:ok, map()} | {:error, String.t()}`:
   1. `Options.validate(opts, "report", ["profile", "scope", "run", "db"])`.
   2. `Read.no_args(args, "report")`.
   3. Parse profile: absent -> error `Option --profile is required; choose
      overview, boundaries or risk.`; value in `["overview", "boundaries",
      "risk"]` ok; other -> `Option --profile must be overview, boundaries
      or risk, got "#{value}".`.
   4. Parse scope: absent or nil -> `{:ok, nil}`; `""` -> `Option --scope
      needs a non-empty string.`; non-empty string ok.
   5. Build context via `Read.context(opts, adapters)`, resolve run with
      `Read.resolve_run(opts, adapters, ctx)`, load snapshot with
      `adapters[:store].analysis_data(ctx, run["id"])`.
   6. `document = Gamio.Report.build(profile, scope, run, snapshot)`; return
      `{:ok, %{text: Gamio.Render.Markdown.render(document), warnings: []}}`.
3. In `lib/gamio/api.ex`: alias `Report` and add a `"report"` clause calling
   `Report.run(args, opts, @adapters)` with the same `"cwd"` check as the
   other commands; update `@moduledoc` to name `report`.
4. In `lib/gamio/interface/cli.ex`: in `run/1`, add a clause before the
   `%{data: data, warnings: warnings}` branch:
   `{:ok, %{text: text, warnings: _}} -> {text, 0}`. Update `@doc` to state
   text results (`%{text: ...}`) are returned verbatim without JSON encoding.
   `main/1` keeps `IO.puts/1`, which adds the final newline.
5. Add to `test/gamio/interface/cli_test.exs`:
   - `"report errors stay JSON with status 1"`: `CLI.run(["report",
     "--profile", "nope"])` returns `{json, 1}` where `Jason.decode!(json)`
     equals `%{"ok" => false, "error" => ~s{Option --profile must be
     overview, boundaries or risk, got "nope".}}`.
   - `"report success prints Markdown text"`: create a tmp dir with
     `Sandbox.tmp_dir()`, add `on_exit` removal, create a db path in it and
     call `Exploration.seed_imports(db)`; call `CLI.run(["report",
     "--profile", "risk", "--db", db])`; assert status 0,
     `String.starts_with?(text, "# Gamio report: risk")`, and
     `Jason.decode(text)` returns `{:error, _}`.
6. Create the three golden files from the exact output of
   `Gamio.API.run("report", ["--profile", profile, "--db", db], %{"cwd" =>
   dir})` on a db seeded with `Exploration.seed_imports`. Write a temporary
   ExUnit file `test/gamio/commands/report_golden_probe_test.exs` with one
   test that seeds a tmp db, calls `Gamio.API.run/3` for each profile
   `"overview"`, `"boundaries"`, `"risk"`, asserts `{:ok, %{text: text}}`
   and `File.write!(Path.expand("test/golden/report_#{profile}.md"), text)`;
   run `mix test test/gamio/commands/report_golden_probe_test.exs`, delete
   the probe file, and inspect each golden file: it starts with `# Gamio
   report: <profile>`, contains `## Dependency graph` followed by a
   `mermaid` block, contains its profile section headings in Step 21 order,
   overview contains `## Ecto association graph`, and none contains `Not
   collected:`.

**Red check:** before Do.2–Do.4, `Gamio.API.run("report", ...)` returns
`Unknown command: "report".` and the CLI text branch is absent.

**Validate:** `mix test test/gamio/commands/report_test.exs test/gamio/interface/cli_test.exs`

**Expect:** exit 0, 0 failures.

**If it fails:** if `CLI.run` returns JSON around the Markdown, the
`%{text: text}` clause was added after the `%{data: ...}` clause or the
command returned `data` instead of `text`. If a golden contains a trailing
newline or blank line, rewrite it from `{:ok, %{text: text}}` exactly as
Do.6 states.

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
   - Keep the existing JSON success result `{:ok, %{data: %{"run_id" =>
     run["id"], "analysis" => id, "findings" => findings}, warnings: []}}`
     when format is absent or `"json"`.
   - When format is `"md"` return `{:ok, %{text: Gamio.Render.Markdown.findings
     (%{"run_id" => run["id"], "analysis" => id, "findings" => findings}),
     warnings: []}}`; when `"table"` return `{:ok, %{text:
     Gamio.Render.Table.render(%{"run_id" => run["id"], "analysis" => id,
     "findings" => findings}), warnings: []}}`.
2. Update `test/gamio/commands/analyze_test.exs`:
   - Existing `--format` error test changes input `"md"` to `"xml"` and
     expects `Option --format expects json, md or table.`.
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

**Validate:** `mix test test/gamio/commands/analyze_test.exs`

**Expect:** exit 0, 0 failures.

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
     build `from_data` and `to_data` by seeding two temp dbs with
     `Exploration.seed_imports(db_a)` and `Exploration.seed_imports_v2(db_b)`
     and calling `Reader.analysis_data(db, 1)`; compute cycles from
     `Gamio.Analysis.CouplingCycles.run(data, %{})` for each and pass
     `Map.get(finding["metrics"], "members")`/`"layering"`? Define the
     `compare/4` arguments as `compare(from_data, to_data, from_cycles,
     to_cycles)` where each cycle list is the list of
     `%{"members" => members, "layering" => layering}` maps built by the
     command; in this test build them with a helper that calls
     `CouplingCycles.run(data, %{})` and maps each finding to
     `%{"members" => f["metrics"]["members"], "layering" =>
     f["metrics"]["layering"]}`. Assert result equals:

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
    "edges" => %{"from" => 3, "to" => 3, "delta" => 0},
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
        "design" => %{"from" => 1, "to" => 0, "delta" => -1},
        "warning" => %{"from" => 2, "to" => 2, "delta" => 0}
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
      - `"edges"` length of `data["edges"]`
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

**Validate:** `mix test test/gamio/domain/diff_test.exs`

**Expect:** exit 0, 0 failures.

**If it fails:** a coverage delta counting symbol rows too means the module
row filter `"symbol" == nil` is missing; a cycles appeared list containing a
cycle with only layering changed means comparison used the whole entry
instead of members.

### Step 25 — Diff command

**Covers:** AC7

**Files:**
- create `lib/gamio/commands/diff.ex`
- edit `lib/gamio/api.ex`
- create `test/gamio/commands/diff_test.exs`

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
3. In `lib/gamio/api.ex`: alias `Diff` and add `"diff"` clause calling
   `Diff.run(args, opts, @adapters)` with the same `"cwd"` check; update
   `@moduledoc` command list.

**Red check:** before Do.2–Do.3, the tests fail with unknown command
`"diff"`.

**Validate:** `mix test test/gamio/commands/diff_test.exs`

**Expect:** exit 0, 0 failures.

**If it fails:** if `diff --from 1 --to 2` returns unknown run 2, the test
seeded both fixtures into one db in the wrong order; run 1 is v1 and run 2 is
v2.

### Step 26 — Custom Credo check for purity and domain references

**Covers:** AC9, AC10, AC11

**Files:**
- edit `.credo.exs`
- create `lib/gamio/credo/layer_rules.ex`
- create `test/gamio/credo/layer_rules_test.exs`

**Do:**
1. In `.credo.exs`, add `"lib/gamio/credo/layer_rules.ex"` to the
   `requires: []` list (leave any existing entries) and add
   `{Gamio.Credo.LayerRules, []},` as the first entry of
   `checks: %{ enabled: [`; change no other config setting.
2. Write `Gamio.Credo.LayerRulesTest` (`use ExUnit.Case, async: false`,
   alias `Gamio.Credo.LayerRules`):
   - `setup_all` starts `Credo.Service.SourceFileAST`, `SourceFileLines` and
     `SourceFileSource` with `start_link/0` when not already alive:
     ```
     for service <- [Credo.Service.SourceFileAST, Credo.Service.SourceFileLines, Credo.Service.SourceFileSource] do
       if Process.whereis(service) == nil, do: {:ok, _} = service.start_link()
     end
     :ok
     ```
   - Helper `issues(code, filename)` builds `Credo.SourceFile.parse(code,
     filename)` and calls `LayerRules.run(source_file, [])`; returns list of
     `%Credo.Issue{}` maps with `issue.message`, `issue.trigger`,
     `issue.line_no`.
   - Tests:
     - `"allows ordinary pure modules in the four directories"`: code
       `defmodule Foo do\n  def run(data), do: Enum.map(data, & &1)\nend\n`
       in `"lib/gamio/domain/foo.ex"`, `"lib/gamio/query/foo.ex"`,
       `"lib/gamio/analysis/foo.ex"`, `"lib/gamio/render/foo.ex"` returns `[]`.
     - `"reports Code.eval_string, System.cmd and Mix.Shell.cmd in the four
       pure directories"`: for each path `"lib/gamio/domain/foo.ex"`,
       `"lib/gamio/query/foo.ex"`, `"lib/gamio/analysis/foo.ex"`,
       `"lib/gamio/render/foo.ex"` run code with one line each:
       `Code.eval_string("1")`, `System.cmd("ls", [])`, `Mix.Shell.cmd("ls",
       [], [])`; assert 3 issues, triggers `["Code.eval_string",
       "System.cmd", "Mix.Shell.cmd"]`, messages
       `Modules in lib/gamio/domain/, lib/gamio/query/, lib/gamio/analysis/
       and lib/gamio/render/ must not call Code.eval_string.` (and the
       matching sentence for each trigger), line numbers 3, 4, 5.
     - `"does not report those calls outside the four directories"`: same code
       in `"lib/gamio/commands/foo.ex"` returns `[]`; same in
       `"lib/gamio/render/foo.ex"` but only inside a string or comment
       (`"# Code.eval_string(\"x\")"`) returns `[]`.
     - `"reports Mix, Exqlite and File references in lib/gamio/domain"`: code
       with `alias Mix.Project`, `Exqlite.Sqlite3.open("x")`,
       `File.read!("x")` in `"lib/gamio/domain/foo.ex"` returns 3 issues with
       triggers `["Mix.Project", "Exqlite.Sqlite3", "File"]`; messages
       `Modules in lib/gamio/domain/ must not reference Mix, Exqlite or File
       (found Mix).` (and found Exqlite / File); code in
       `"lib/gamio/analysis/foo.ex"` with the same lines returns `[]`.
     - `"run/2 also accepts a file outside the checked prefixes"` returns `[]`
       for `"lib/gamio/foo.ex"` with a `System.cmd` call.
3. Create `lib/gamio/credo/layer_rules.ex` defining
   `Gamio.Credo.LayerRules` with `use Credo.Check, base_priority: :high,
   category: :warning, explanations: [check: "..."]` (real explanation
   sentence naming the four pure directories and the domain rule),
   `@moduledoc` (Credo checks generated by `use Credo.Check` do not require
   `@moduledoc`? Add `@moduledoc false` at top so project doc rule is met),
   and `@impl true @spec run(Credo.SourceFile.t(), keyword()) :: [Credo.Issue.t()]`.
   Implement:
   1. Normalise filename with `String.replace_prefix(filename, "./", "")`.
   2. `side_effect_dirs = ["lib/gamio/domain/", "lib/gamio/query/",
      "lib/gamio/analysis/", "lib/gamio/render/"]`; `domain_dir =
      "lib/gamio/domain/"`.
   3. Parse AST with `Credo.Code.prewalk(source_file, &walk/2, [])` or
      `Macro.prewalk(Credo.SourceFile.ast(source_file), [], fn node, acc ->
      {node, detect(node, acc)} end)` returning list of
      `%{trigger: trigger, message: message, line: line}`; for each
      side-effect allowed dir detect remote call nodes
      `{{:., meta, [{:__aliases__, _, parts}, fun]}, _, _}` where
      `{Enum.join(parts, "."), fun}` is one of
      `{"Code", :eval_string}`, `{"System", :cmd}`, `{"Mix.Shell", :cmd}`:
      trigger `"Code.eval_string"`, `"System.cmd"`, `"Mix.Shell.cmd"`, line
      `meta[:line] || 1`, message `Modules in lib/gamio/domain/,
      lib/gamio/query/, lib/gamio/analysis/ and lib/gamio/render/ must not
      call <trigger>.`.
   4. For `domain_dir` also detect any `{:__aliases__, meta, parts}` node
      whose first part is one of `"Mix"`, `"Exqlite"`, `"File"`; skip
      duplicate reports for the same alias occurrence inside a remote call
      by collecting per line/trigger once; trigger is the full dotted alias
      (`Enum.join(parts, ".")`, which is `"Mix.Project"` for `Mix.Project`,
      `"Exqlite.Sqlite3"`, `"File"`); message `Modules in lib/gamio/domain/
      must not reference Mix, Exqlite or File (found <root>).` where root is
      the first part (`Mix`, `Exqlite`, `File`); line `meta[:line] || 1`.
   5. Build issues with `Credo.Check.format_issue(issue_meta, [line_no:
      line, trigger: trigger, message: message], __MODULE__)` (or
      `Credo.IssueMeta.for(source_file, params)` and
      `format_issue(issue_meta, line_no: line, trigger: trigger, message:
      message)` inside the module), sorted by `{line, trigger}`; return the
      list. If neither path matches return `[]`.

**Red check:** after writing `.credo.exs` and the test but before
`lib/gamio/credo/layer_rules.ex`, `mix test
test/gamio/credo/layer_rules_test.exs` fails with an undefined module.

**Validate:** `mix test test/gamio/credo/layer_rules_test.exs && mix credo --strict`

**Expect:** exit 0; 5 tests pass; Credo reports no issues on the whole
project (the new check passes on the existing code).

**If it fails:** if Credo reports `requires` path error, the path in
`.credo.exs` must be `"lib/gamio/credo/layer_rules.ex"` relative to the
project root. If `LayerRules.run/2` returns a map instead of a list, return
`ctx.issues` from the walk; if the domain alias detector reports `Mix` twice
for `Mix.Project` (once alias node and once call), dedupe by
`{line, trigger, message}` before building issues.

### Step 27 — Update architecture.md

**Covers:** docs

**Files:**
- edit `.opencode/docs/architecture.md`

**Do:**
1. In the §1 current-state table replace the row
   `| Importers, `report` and `diff` | not started |` with
   `| Importers, `report` and `diff` | built |`.
2. In §2 replace the sentence
   `The only custom Credo check allowed is the one acceptance criterion AC-5
   asks for (feature 005).` with
   `The only custom Credo check is Gamio.Credo.LayerRules, which enforces
   the purity rules of design rule 6 and the domain-layer ban on Mix,
   Exqlite and File (feature 005).`
3. In §3 under Facts store, replace the fragment
   `` `coverage` and `issues` with feature 005 `` with
   `` `coverage` and `issues` (built by feature 005) ``.
4. In §3 under Domain, add:
   `` - `Gamio.Report` — composes a report profile document and `Gamio.Diff`
   — compares two run snapshots and their cycle groups. Files:
   `lib/gamio/domain/report.ex` and `lib/gamio/domain/diff.ex`. ``
5. In §3 under Ports, replace the `Gamio.Renderer` bullet with:
   `` - `Gamio.Renderer` — implemented by `Gamio.Render.Mermaid`,
   `Gamio.Render.Markdown` and `Gamio.Render.Table`, each returning text
   from data (feature 005). File: `lib/gamio/ports/renderer.ex`. ``
6. In §3 under Extractors, append to the `priv/extractors/elixir/` entry:
   `Its importers (feature 005) are coverage.ex, credo.ex and ecto.ex,
   registered in extractor.exs and the launcher's embedded sources.`
7. In §3 under Renderers, add `lib/gamio/render/table.ex` beside
   `markdown.ex` and `mermaid.ex`, and state: `Text encoders only:
   Mermaid.graph/1 and render/1, Markdown.render/1 and findings/1,
   Table.render/1.`
8. In §4 add a table row for the custom check:
   `| Credo check | lib/gamio/credo/layer_rules.ex | The one custom Credo
   check; enforces purity and domain references |`
9. Update the suite counts and coverage percentage from the commands
   `mix test` and `mix test --cover` run in this build: in §2 replace the
   number after `Today the suite has ` with the count of tests reported by
   `mix test`; in §7 replace the number after `Today's suite: ` with the
   same count and replace the percentage before `on` in the `(the Total
   line of mix test --cover, ...)` parenthetical with the percentage on the
   `Total` line; keep every other word of those sentences.
10. In §8 in the `Ownership and the write boundary` bullet add one sentence:
    `A version 1 store is upgraded to version 2 only by collect's write
    transaction; read-only commands reject version 1 until then.`

**Validate:** `grep -n 'Importers,.*built' .opencode/docs/architecture.md && grep -n 'Gamio.Credo.LayerRules' .opencode/docs/architecture.md && grep -n 'lib/gamio/domain/report.ex' .opencode/docs/architecture.md && grep -n 'lib/gamio/render/table.ex' .opencode/docs/architecture.md`

**Expect:** four matching lines print.

**If it fails:** stop and report the missing grep text and file line.

## 5. Final validation

Run every check in order after the last step. All must pass. Paste the
summary line of each.

| # | Command | Expect |
| --- | --- | --- |
| 1 | `mix deps.get` | exit 0 |
| 2 | `mix compile --warnings-as-errors` | exit 0 |
| 3 | `mix format --check-formatted` | exit 0 |
| 4 | `mix credo --strict` | exit 0, no violations |
| 5 | `mix test` | exit 0, 0 failures |
| 6 | `mix test --cover` | `Total` line at least the baseline recorded in §3 |
| 7 | `mix escript.build` | exit 0, `./gamio` exists |
| 8 | `./gamio __no_such_command__` | exit 1, one JSON document with `"ok":false` |
| 9 | `mix docs` | exit 0 |
| 10 | `grep -rn "to_atom" lib priv test/support` | no lines |
| 11 | `grep -rn "mix test\|Mix.Task" priv/extractors/elixir` | no lines |
| 12 | `grep -n "mix credo --strict" .github/workflows/ci.yml` | one line in the Lint step |

Acceptance criteria. Each one must be proven by a check that passed. Same
mapping as the product doc §3, with the exact commands.

| AC | Proven by | Command | Expect |
| --- | --- | --- | --- |
| AC1 | `Gamio.Extract.ElixirTest` "coverage phase records module and symbol coverage from a coverdata file" | `mix test test/gamio/extract/elixir_test.exs` | exit 0 |
| AC2 | `Gamio.Commands.CollectTest` "collect without --coverage warns and records the coverage phase skipped"; `Gamio.Store.SQLite.ReaderTest` "analysis_data reports coverage absent without rows" | `mix test test/gamio/commands/collect_test.exs test/gamio/store/sqlite/reader_test.exs` | exit 0 |
| AC3 | `Gamio.Extract.ElixirTest` "credo phase stores issues with check, severity, module, file, line and message" | `mix test test/gamio/extract/elixir_test.exs` | exit 0 |
| AC4 | `Gamio.Extract.ElixirTest` "ecto phase records associations as ecto_assoc edges and resolves through chains" and "an unresolvable association is an unresolved reference" | `mix test test/gamio/extract/elixir_test.exs` | exit 0 |
| AC5 | `Gamio.Analysis.RiskUntestedComplexityTest`; `Gamio.Commands.AnalyzeTest` "the imported-data analyses fail with missing-data messages on the exploration run" | `mix test test/gamio/analysis/risk_untested_complexity_test.exs test/gamio/commands/analyze_test.exs` | exit 0 |
| AC6 | `Gamio.Analysis.DataEctoGraphTest`; `Gamio.Commands.AnalyzeTest` "the imported-data analyses fail with missing-data messages on the exploration run" | `mix test test/gamio/analysis/data_ecto_graph_test.exs test/gamio/commands/analyze_test.exs` | exit 0 |
| AC7 | `Gamio.DiffTest`; `Gamio.Commands.DiffTest` "diff compares two runs and leaves the store unchanged" | `mix test test/gamio/domain/diff_test.exs test/gamio/commands/diff_test.exs` | exit 0 |
| AC8 | `Gamio.Commands.ReportTest` profile goldens; `Gamio.Render.MarkdownTest` | `mix test test/gamio/commands/report_test.exs test/gamio/render/markdown_test.exs` | exit 0 |
| AC9 | `Gamio.Credo.LayerRulesTest` "reports Mix, Exqlite and File references in lib/gamio/domain" and `mix credo --strict`; CI Lint step grep | `mix test test/gamio/credo/layer_rules_test.exs && mix credo --strict && grep -n "mix credo --strict" .github/workflows/ci.yml` | exit 0; one CI line |
| AC10 | `Gamio.Credo.LayerRulesTest` "reports Code.eval_string, System.cmd and Mix.Shell.cmd in the four pure directories" and `mix credo --strict` | `mix test test/gamio/credo/layer_rules_test.exs && mix credo --strict` | exit 0 |
| AC11 | `Gamio.Credo.LayerRulesTest` purity cases for domain and render paths; `Gamio.Commands.ReportTest` "report is deterministic and writes nothing" | `mix test test/gamio/credo/layer_rules_test.exs test/gamio/commands/report_test.exs` | exit 0 |
| AC12 | `Gamio.Extract.ElixirTest` coverage and Credo importer tests on fixtures with no tests and no Credo dependency; engine source grep | `mix test test/gamio/extract/elixir_test.exs && grep -rn "mix test\|Mix.Task" priv/extractors/elixir` | exit 0; grep prints no lines |
| AC13 | `Gamio.Store.SQLite.ReaderTest` module_info coverage/issues tests; `Gamio.Commands.ModuleTest`; `Gamio.Commands.DescribeTest` and golden | `mix test test/gamio/store/sqlite/reader_test.exs test/gamio/commands/module_test.exs test/gamio/commands/describe_test.exs` | exit 0 |
| AC14 | `Gamio.Analysis.RiskUntestedComplexityTest`; `Gamio.Analysis.DataEctoGraphTest`; `Gamio.Commands.ReportTest` "missing imported data renders a not-collected note" | `mix test test/gamio/analysis/risk_untested_complexity_test.exs test/gamio/analysis/data_ecto_graph_test.exs test/gamio/commands/report_test.exs` | exit 0 |
| AC15 | `Gamio.Commands.ReportTest` invalid input and store tests; `Gamio.Interface.CLITest` "report errors stay JSON with status 1" | `mix test test/gamio/commands/report_test.exs test/gamio/interface/cli_test.exs` | exit 0 |
| AC16 | `Gamio.Commands.AnalyzeTest` md/table tests; `Gamio.Render.MarkdownTest`; `Gamio.Render.TableTest` | `mix test test/gamio/commands/analyze_test.exs test/gamio/render/markdown_test.exs test/gamio/render/table_test.exs` | exit 0 |
| AC17 | `Gamio.Commands.CollectTest` coverage, credo-json, ecto, missing-path, mixed-language and default-phase tests | `mix test test/gamio/commands/collect_test.exs` | exit 0 |
| AC18 | `Gamio.Store.SQLite.SchemaTest` migration and rejection tests; `Gamio.Store.SQLite.ReaderTest` v1 rejection; `Gamio.Commands.CollectTest` upgrade test | `mix test test/gamio/store/sqlite/schema_test.exs test/gamio/store/sqlite/reader_test.exs test/gamio/commands/collect_test.exs` | exit 0 |
