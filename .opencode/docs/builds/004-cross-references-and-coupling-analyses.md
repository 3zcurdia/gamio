# Build: 004 — Cross-references and coupling analyses

**Product doc:** `.opencode/docs/features/004-cross-references-and-coupling-analyses.md`
**Planned:** 2026-12-21 at commit ed593ce
**Steps:** 17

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

Give the owner and the AI coding agent cross-reference facts (kind,
compile-time flag, file and line) collected from an Elixir project that does
not depend on Gamio, pure DSM and degree centrality over any language's
graph, the nine-analysis catalog filled into `describe`, and the read-only
`analyze` command whose findings carry file and line evidence and accept a
namespace scope and analysis parameters.

### 2.2 Read before step 1

- `lib/gamio/commands/analyze.ex` does not exist yet; the nearest existing
  command implementations are `lib/gamio/commands/describe.ex`,
  `lib/gamio/commands/query.ex` and `lib/gamio/commands/read.ex` — copy
  their `Options.validate/3` call, `with` chain, `Read.context/2`,
  `Read.resolve_run/3`, `Read.one_arg/3` and `{:ok, %{data: data, warnings:
  []}}` return shape.
- `test/gamio/commands/describe_test.exs` and
  `test/gamio/commands/query_test.exs` — command test style: seeding with
  `Gamio.Test.Exploration.seed/1`, `Sandbox.tmp_dir/0`, `on_exit` removal,
  `CLI.run/1` golden comparisons after decoding with `Jason.decode!/1`, and
  exact-message assertions.
- `lib/gamio/analysis/catalog.ex` and `test/gamio/analysis/catalog_test.exs`
  — the placeholder catalog that returns `[]`; its `list/1` signature and
  the shape the describe command embeds in `data["analyses"]`.
- `lib/gamio/commands/describe.ex` — how `Catalog.list/1` is called with the
  run's languages and returned as `data["analyses"]`.
- `lib/gamio/ports/fact_store.ex`, `lib/gamio/store/sqlite.ex` and
  `lib/gamio/store/sqlite/reader.ex` — the read callbacks added by feature
  003 (`resolve_run/2`, `describe_run/2`, `query/6`), the `@behaviour` and
  `@impl true` pattern, the read-only connection close-on-every-path style,
  and the private `query/3` helper.
- `lib/gamio/store/sqlite/schema.ex` — the exact columns of `units`,
  `symbols`, `edges`, `edge_kinds`, `groups`, `group_edges` and
  `run_sources` that `Reader.analysis_data/2` reads.
- `lib/gamio/facts.ex` — the `edge_kind`, `edge`, `unresolved` record fields
  and natural keys in `.opencode/docs/facts-format.md` section 2; the
  reader already accepts these records.
- `test/support/exploration.ex` and `test/fixtures/facts/exploration_v1.jsonl`
  — the hand-written facts fixture with two edge kinds, five edges, two
  groups, four units, six symbols and two unresolved rows used by reader
  and command tests.
- `test/golden/describe.json` — the golden document whose `analyses` array
  is `[]` before this build and holds the nine catalog entries after it.
- `priv/extractors/elixir/facts.ex` — feature 002's `Facts.write/8` writer:
  the sorting, duplicate collapsing, record order, JSON encoding and
  trailing newline this build extends for `edge_kind` and `edge` records.
- `priv/extractors/elixir/extractor.exs` — the phase dispatch and rescue
  shape; feature 002's `groups`, `source`, `beam` phases and its final call
  to `Facts.write/8`.
- `priv/extractors/elixir/groups.ex`, `source.ex` and `beam.ex` — the record
  map shapes (string keys), the internal group map keys (`"name"`,
  `"dir"`, `"external"`), and the `units`/`symbols` lists the xref phase
  reads.
- `lib/gamio/extract/elixir.ex` — the launcher's `@external_resource` and
  `@sources` lists, the `opts[:phases]` default and the `mix run
  --no-start --no-compile` invocation.
- `lib/gamio/commands/collect.ex` — `parse_phases/1`, the default phase
  list, the error message that names valid phases, and the built-in
  Elixir branch that calls `Gamio.Extract.Elixir.run/3`.
- `test/gamio/extract/elixir_test.exs` — the `decode_records/1`,
  `records_named/2`, `phases_by_name/1`, `normalize/1`, `hash_files/2`
  helpers and the golden test that this build updates.
- `test/golden/elixir_single.jsonl` — the default-extraction golden that
  gains the xref phase record and edge-kind records in this build.
- `test/support/elixir_project.ex` and
  `test/support/elixir_project_test.exs` — the generated single-app,
  umbrella, path-dependency and runtime-config fixture projects; the
  umbrella child content this build changes to form a cycle.
- `test/gamio/commands/collect_test.exs` — the exact count maps and phase
  assertions this build updates for the fourth default phase and xref.
- `test/gamio/git/cli_test.exs` and `test/support/sandbox.ex` — the
  hermetic PATH rule and temporary directory helpers; new tests use
  `Sandbox.tmp_dir/0`, `ElixirProject.track/1`, and `on_exit` removal.
- `.opencode/docs/architecture.md` — sections 4 to 8, quoted in §2.4, and
  the sections updated in Step 17.
- `.opencode/docs/facts-format.md` — sections 2, 3 and 6 for the edge and
  edge-kind records and the Elixir edge-kind list.

### 2.3 Commands

| Purpose | Command | Pass |
| --- | --- | --- |
| Fetch dependencies | `mix deps.get` | exit 0 |
| Compile | `mix compile --warnings-as-errors` | exit 0 |
| Format check | `mix format --check-formatted` | exit 0 |
| Lint | `mix credo --strict` | exit 0, no violations |
| Run all tests | `mix test` | exit 0, summary line reports `0 failures` |
| Run one test file | `mix test test/gamio/domain/dsm_test.exs` | exit 0, all tests in the file pass |
| Coverage | `mix test --cover` | read the `Total` line; the exit status follows the 90% threshold rule in `architecture.md` §7 |
| Build escript | `mix escript.build` | exit 0, `./gamio` exists |
| Build docs | `mix docs` | exit 0 |

### 2.4 Conventions

1. **Dependencies point inward (rule 1).** `Gamio.Commands.Analyze` depends
   only on `Gamio.FactStore`, `Gamio.Commands.Read`, `Gamio.Analysis.Catalog`,
   `Gamio.Analysis.Params` and the analysis modules; the pure modules under
   `lib/gamio/domain/` and `lib/gamio/analysis/` reference no adapter. Tell:
   `grep -rn "Exqlite\|Mix\.\|System\.cmd\|Code.eval_string\|File\." lib/gamio/domain lib/gamio/analysis lib/gamio/query lib/gamio/render` prints no lines.
2. **Analyses are pure data-to-findings (rule 2, rule 12).** Every analysis
   returns `{:ok, findings}` or `{:error, plain message}` and never renders,
   reads a file or queries a store. Tell: `grep -rn "IO.puts\|IO.write" lib/gamio/analysis lib/gamio/domain` prints no lines.
3. **Read-only analyze (rule 5).** `analyze` opens the store through the
   read-only adapter and writes no byte; the reader closes its connection on
   every result path. Tell: the "analyze leaves the store unchanged" test
   passes and `grep -rn "open_write\|write_run" lib/gamio/commands/analyze.ex lib/gamio/analysis` prints no lines.
4. **No code evaluation or shell in analysis paths (rule 6).**
   `lib/gamio/domain/` and `lib/gamio/analysis/` contain no
   `Code.eval_string`, `System.cmd` or `Mix.Shell.cmd`. Tell:
   `grep -rn "Code.eval_string\|System.cmd\|Mix.Shell.cmd" lib/gamio/domain lib/gamio/analysis lib/gamio/query lib/gamio/render` prints no lines.
5. **Language-neutral core (rule 15).** Only `lib/gamio/extract/` and
   `priv/extractors/` know Elixir syntax, Mix calls or file names. The two
   Elixir-only analyses declare `["elixir"]` as data from `languages/0`;
   the other seven declare `["*"]`. A schema change would be checked against
   Elixir and Go, but this feature adds no schema. Tell:
   `grep -rn "Mix\.Project\|mix.exs\|\.ex\b" lib/gamio/domain lib/gamio/analysis lib/gamio/commands/analyze.ex` prints no lines (the string `"elixir"` in `languages/0` is allowed).
6. **Atoms are literals and downcase (rule 11).** No `String.to_atom/1`,
   `String.to_existing_atom/1` or `List.to_atom/1` anywhere in the diff;
   parsed JSON, facts and analysis names stay strings. Tell:
   `grep -rn "to_atom" lib priv test/support` prints no lines.
7. **Failures are values (rule 12).** Public functions return `{:ok, value}`
   or `{:error, plain string}`; branch with `with`, `case` and pattern
   matching. The only `raise` added is an `ArgumentError` in
   `Gamio.Analysis.Finding` for a programmer-supplied invalid severity, and
   its message names the value. Tell: `mix credo --strict` is clean and
   `grep -rn "try do" lib/gamio/domain lib/gamio/analysis lib/gamio/commands/analyze.ex` prints no lines.
8. **One JSON document (rule 4).** No new module writes to stdout; the CLI
   encodes the one document. The target's compile output in the xref phase
   is captured by the extractor launcher, not printed by Gamio. Tell:
   `grep -rn "IO.puts\|IO.write" lib/gamio/commands lib/gamio/analysis lib/gamio/domain priv/extractors` prints no lines.
9. **Jason call list (rule 5 Elixir specifics).** Jason is called in exactly
   seven production modules after this build: `Gamio.Facts`,
   `Gamio.Store.SQLite.Writer`, `Gamio.Store.SQLite.Reader`,
   `Gamio.Query.Params`, `Gamio.Query.Builder`, `Gamio.Analysis.Params` and
   `Gamio.Interface.CLI`. Tell:
   `grep -rln "Jason" lib/gamio --include='*.ex' | sort` lists exactly those
   seven files; no other module calls `Jason`.
10. **Extractor protocol and Elixir 1.17 (decision D-14).** Extractor files
    under `priv/extractors/elixir/` are plain Elixir, no dependencies, no
    atoms created from strings, no private `Mix.Dep` APIs, and public Mix
    APIs only (`Mix.Task.run/2` with the public `--tracer` flag,
    `Mix.Project` reads). They compile on Elixir 1.17.3 to 1.20.5. Tell:
    `grep -rn "Mix.Dep\|String.to_atom\|List.to_atom" lib priv` prints no
    lines.
11. **Documentation and tests (section 7).** Every new module under
    `lib/gamio/` has `@moduledoc` and every public function has `@doc` and
    `@spec`; every new public module/function has tests mirroring `lib/`
    under `test/gamio/`. Pure module tests use
    `use ExUnit.Case, async: true`; tests that create files or stores omit
    `async: true` and remove temporary directories with `on_exit`. Coverage
    (read the `Total` line of `mix test --cover`) does not go below the
    baseline recorded in Preconditions.
12. **From 001's drifts.** Never write a `~s(...)` sigil around text that
    contains `)`; use `~s{...}` or a double-quoted string. Expected counts
    in a test are derived from the fixture written in the same step. Tests
    never assume `cat` or `git` lives in a particular directory. Do not
    compare `run_id` columns across runs. Format every file you create or
    edit with `mix format` before validating its step.

### 2.5 Message catalog

Every string below is the exact text; a step that uses one references its
id. Messages with `(...)` in tests use `~s{...}`.

Analysis parameters (`Gamio.Analysis.Params`):
- PA1 `Option --params needs a JSON object.`
- PA2 `Analysis "ID" parameter "scope" needs a non-empty string.`
- PA3 `Analysis "ID" parameter "limit" needs a positive integer no larger than 1000.`
- PA4 `Analysis "ID" parameter "internal_segment" needs a non-empty string.`
- PA5 `Analysis "ID" parameter "edge_kinds" needs a non-empty array of edge kind names.`
- PA6 `Unknown edge kind "NAME" for analysis "ID". Declared edge kinds: KINDS.`
- PA7 `Unknown edge kind "NAME" for analysis "ID". The run declares no edge kinds.`
- PA8 `Analysis "ID" parameter "allowed" needs an object mapping group names to arrays of group names.`
- PA9 `Analysis "ID" parameter "allowed" names unknown group "NAME". Known groups: GROUPS.`
- PA10 `Analysis "ID" parameter "allowed" names unknown group "NAME". The run records no groups.`
- PA11 `Unknown parameter "NAME" for analysis "ID".`

Analyze command (`Gamio.Commands.Analyze`):
- AN1 `Option --format expects json.`
- AN2 `Unknown analysis "ID". Valid analyses: IDS.` and when no valid ids: `Unknown analysis "ID". Valid analyses: none.`
- AN3 `Analysis "ID" supports languages: LANGS; the run has languages: RUNLANGS.`

Extractor and collect:
- XC1 `recompiled the project` (xref phase ok message)
- XC2 `Option --phases needs a comma-separated subset of source, beam, groups, xref, got "VALUE".`
- XC3 `Recompiling the project failed: DIAGNOSTICS.`
- XC4 `module not found in the recorded units` (xref unresolved reason)
- XC5 `recorded to support the requested phases` (existing 002 support message, reused for source and groups when implied)

Existing messages reused unchanged: `Gamio.Commands.Read` SR1–SR6 and `no_args`/`one_arg` messages, `Gamio.Commands.Options` unknown-option message, `Gamio.Store.SQLite` S1–S4, `Gamio.Store.SQLite.Reader` SS1–SS2.

## 3. Preconditions

Check these before step 1. If one fails, stop and report. Do not fix it.

| Check | Command | Expect |
| --- | --- | --- |
| Clean working tree | `git status --short` | empty output |
| Features 002 and 003 finished | `grep -n "^\*\*Status:\*\* done" .opencode/docs/features/002-source-beam-and-app-collectors.md .opencode/docs/features/003-read-only-exploration-commands.md` | two lines, one per file |
| Base is green | `mix test` | exit 0, `0 failures`; then run `mix test --cover` and record the `Total` line for §2.4 rule 11 |
| Expected files exist | `grep -n "def write" priv/extractors/elixir/facts.ex && test -f test/golden/elixir_single.jsonl && test -f test/golden/describe.json` | the grep line prints and both files exist (exit 0) |
| Elixir and git present | `mix --version && git --version` | both exit 0 and print versions |

## 4. Steps

### Step 1 — Facts writer support for edge kinds and edges

**Covers:** setup (data path for AC1, AC2, AC3)

**Files:**
- edit `priv/extractors/elixir/facts.ex` — extend `write` to ten arguments in facts-format order
- edit `priv/extractors/elixir/extractor.exs` — pass the two new empty lists to `Facts.write`

**Do:**
1. In `FactsExtractor.Facts`, replace the public `write/8` function with
   `write/10` with this signature and numbered behaviour:
   `write(path, header, phases, edge_kinds, groups, group_edges, units, symbols, edges, unresolved)`.
   Record order written is header, phases, edge_kinds, groups, group_edges,
   units, symbols, edges, unresolved.
   1. Sort `phase` records by `"name"`, drop later records whose `"name"`
      repeats; keep the existing rule.
   2. Sort `edge_kind` records by `"name"`, drop later duplicates of
      `"name"`.
   3. Sort `group` records by `"name"`, drop later duplicates.
   4. Sort `group_edge` records by `{"from", "to", "kind"}`, drop later
      duplicates.
   5. Sort `unit` records by `"name"`, drop later duplicates.
   6. Sort `symbol` records by `{"unit", "name", arity, "kind"}` with `nil`
      arity sorting as `-1`, drop later duplicates.
   7. Sort `edge` records by the key
      `{kind, from_unit, from_symbol_name, from_symbol_arity,
      to_unit, to_symbol_name, to_symbol_arity, file, line_sort}` where
      `from_symbol_name` and `to_symbol_name` are `""` when the symbol is
      `nil`, `from_symbol_arity` and `to_symbol_arity` are `-1` when `nil`,
      and `line_sort` is `{0, line}` for an integer line and `{1, 0}` for
      `nil`; each symbol field is read from the nested map `"name"` and
      `"arity"` when the symbol is a map. Drop later records whose key
      equals an earlier record's key with `line_sort` removed, so only the
      smallest line (or the `nil` line when no integer exists) remains.
   8. Sort `unresolved` records by
      `{phase, file_or_empty, line_or_zero, ref}` as feature 002 did and
      drop later duplicates of that key.
   9. Encode the header, then the sorted lists as JSON Lines with
      `FactsExtractor.JSON.encode/1`, join with `"\n"`, append one final
      `"\n"`, and write with `File.write!/2`. Every record map already
      carries its `"record"` key from its producer.
2. In `priv/extractors/elixir/extractor.exs`, change the final
   `FactsExtractor.Facts.write(out, header, phases, groups, group_edges,
   units, symbols, unresolved)` call to
   `FactsExtractor.Facts.write(out, header, phases, [], groups,
   group_edges, units, symbols, [], unresolved)`; no other entry change
   in this step.
3. Format both files and run the existing extractor tests.

**Validate:** `mix test test/gamio/extract/elixir_test.exs`
**Expect:** exit 0, `0 failures` (the existing extractor tests still pass;
no golden file changes in this step).
**If it fails:** a `KeyError` from `edge_key/1` on a `nil` symbol means rule
7's `nil` handling is missing; `FactsExtractor.JSON.encode/1` raising
`ArgumentError` means a record map lacked `"record"` when built. Fix only
the two files of this step.

### Step 2 — Compiler tracer and xref phase in the extractor

**Covers:** AC1, AC2 (cross-reference data)

**Files:**
- create `priv/extractors/elixir/tracer.ex`
- create `priv/extractors/elixir/xref.ex`
- edit `priv/extractors/elixir/extractor.exs` — require tracer/xref and dispatch xref
- edit `lib/gamio/extract/elixir.ex` — embed tracer.ex and xref.ex
- edit `test/gamio/extract/elixir_test.exs` — add xref tests

**Do:**
1. Write the tests first by appending to
   `Gamio.Extract.ElixirTest` (keep the existing helpers and tests) and add
   the private helper `write_extra/3`:

```elixir
  test "xref phase records declared edge kinds and cross-references with file and line" do
    root = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(root) end)
    ElixirProject.single_project(root)

    write_extra(root, "lib/sample_app/contract.ex", """
    defmodule SampleApp.Contract do
      @moduledoc "A contract."

      @callback ping() :: :ok
    end
    """)

    write_extra(root, "lib/sample_app/caller.ex", """
    defmodule SampleApp.Caller do
      @moduledoc "A caller."

      alias SampleApp.Repo
      require SampleApp.Macros
      import SampleApp.Macros, only: [twice: 1]

      @behaviour SampleApp.Contract

      @impl true
      def ping, do: :ok

      def build(attrs) do
        _ = %Repo{url: attrs}
        twice(attrs)
        SampleApp.Macros.twice(attrs)
        SampleApp.Accounts.create_user(attrs)
      end
    end
    """)

    out = Path.join(root, "xref.jsonl")
    assert {:ok, ^out} = Gamio.Extract.Elixir.run(root, out, phases: ["xref"])
    records = decode_records(out)
    phases = phases_by_name(records)
    edges = records_named(records, "edge")
    kinds = records_named(records, "edge_kind")

    assert phases["xref"]["status"] == "ok"
    assert phases["xref"]["message"] == "recompiled the project"
    assert phases["source"]["status"] == "ok"
    assert phases["source"]["message"] == "recorded to support the requested phases"
    assert phases["groups"]["status"] == "ok"
    assert phases["groups"]["message"] == "recorded to support the requested phases"
    assert phases["beam"]["status"] == "skipped"
    assert phases["beam"]["message"] == "not requested"
    assert phases["xref"]["counts"] == %{"edge_kind" => 7, "edge" => length(edges)}

    assert Enum.map(kinds, & &1["name"]) ==
             ["alias", "behaviour", "import", "macro", "remote_call", "require", "struct"]

    assert Enum.find(kinds, &(&1["name"] == "remote_call"))["compile_time"] == false

    assert Enum.all?(Enum.reject(kinds, &(&1["name"] == "remote_call")), & &1["compile_time"])

    find_edge = fn kind, from, to ->
      Enum.find(edges, fn edge ->
        edge["kind"] == kind and edge["from_unit"] == from and edge["to_unit"] == to
      end)
    end

    assert %{"file" => "lib/sample_app/caller.ex", "line" => 4} =
             find_edge.("alias", "SampleApp.Caller", "SampleApp.Repo")

    assert %{"file" => "lib/sample_app/caller.ex", "line" => 5} =
             find_edge.("require", "SampleApp.Caller", "SampleApp.Macros")

    assert %{"file" => "lib/sample_app/caller.ex", "line" => 6} =
             find_edge.("import", "SampleApp.Caller", "SampleApp.Macros")

    behaviour = find_edge.("behaviour", "SampleApp.Caller", "SampleApp.Contract")
    assert behaviour["file"] == "lib/sample_app/caller.ex"
    assert is_integer(behaviour["line"])

    assert %{"file" => "lib/sample_app/caller.ex", "line" => 14, "to_unit" => "SampleApp.Repo"} =
             find_edge.("struct", "SampleApp.Caller", "SampleApp.Repo")

    assert %{"file" => "lib/sample_app/caller.ex", "line" => 15} =
             find_edge.("macro", "SampleApp.Caller", "SampleApp.Macros")

    assert %{
             "file" => "lib/sample_app/caller.ex",
             "line" => 17,
             "to_symbol" => %{"name" => "create_user", "arity" => 1}
           } = find_edge.("remote_call", "SampleApp.Caller", "SampleApp.Accounts")

    refute Enum.any?(edges, fn edge -> edge["from_unit"] == edge["to_unit"] end)
    assert Enum.all?(edges, fn edge -> is_binary(edge["file"]) and is_integer(edge["line"]) end)
    refute Enum.any?(records_named(records, "unresolved"), &(&1["ref"] == "GenServer"))
  end

  test "a source-only run records no cross-reference records" do
    root = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(root) end)
    ElixirProject.single_project(root)

    out = Path.join(root, "source.jsonl")
    assert {:ok, ^out} = Gamio.Extract.Elixir.run(root, out, phases: ["source"])
    records = decode_records(out)
    phases = phases_by_name(records)

    assert records_named(records, "edge_kind") == []
    assert records_named(records, "edge") == []
    assert phases["xref"]["status"] == "skipped"
    assert phases["xref"]["message"] == "not requested"
  end

  defp write_extra(root, relative, content) do
    path = Path.join(root, relative)
    File.mkdir_p!(Path.dirname(path))
    File.write!(path, content)
  end
```

2. Run `mix test test/gamio/extract/elixir_test.exs`; the new tests fail
   because the xref phase is not dispatched yet. That is the red check.
3. Create `priv/extractors/elixir/tracer.ex` defining the internal module
   `FactsExtractor.Xref.Tracer` with `@moduledoc false` and one public
   function `trace/2` (`@doc false` and `@spec false` are not allowed; the
   extractor files carry `@moduledoc false` and no `@doc`/`@spec` per
   feature 002 convention). Behaviour:
   1. Read the collector pid with
      `:persistent_term.get({FactsExtractor.Xref, :collector}, nil)`. When
      it is not a pid, do nothing and return `:ok`.
   2. Ignore every event for which `env.module` is not an atom or is
      `nil`.
   3. Normalise `from_unit` with the module-to-string rule: `Atom.to_string/1`,
      then remove a leading `"Elixir."` with
      `String.replace_prefix(value, "Elixir.", "")`.
   4. Map events to an edge kind and target:
      - `{:remote_function, meta, module, :behaviour_info, 1}` when
        `is_atom(module)` and (`meta == []` or `env.function == {:__info__,
        1}`) → kind `"behaviour"`, `to_symbol` `nil`;
      - other `{:remote_function, meta, module, name, arity}` →
        kind `"remote_call"`, `to_symbol`
        `%{"name" => Atom.to_string(name), "arity" => arity}`;
      - `{:imported_function, meta, module, name, arity}` → kind
        `"remote_call"`, same symbol map;
      - `{:remote_macro, meta, module, name, arity}` and
        `{:imported_macro, meta, module, name, arity}` → kind `"macro"`,
        same symbol map;
      - `{:import, meta, module, _opts}` → kind `"import"`,
        `to_symbol` `nil`;
      - `{:alias, meta, module, _as, _opts}` → kind `"alias"`,
        `to_symbol` `nil`;
      - `{:require, meta, module, _opts}` → kind `"require"`,
        `to_symbol` `nil`;
      - `{:struct_expansion, meta, module, _keys}` → kind `"struct"`,
        `to_symbol` `nil`;
      - every other event → ignore and return `:ok`.
      Every event ignores a target `module` that is not an atom.
   5. Take `line` from `Keyword.get(meta, :line)` when `meta` is a keyword
      list, falling back to `env.line` and then to `1`; take `file` as
      `to_string(env.file)`.
   6. Send the map
      `%{kind: kind, from_unit: from_unit, to_unit: to_unit, to_symbol:
      to_symbol, file: file, line: line}` to the collector pid with
      `send(pid, {:gamio_xref_event, map})` and return `:ok`.
4. Create `priv/extractors/elixir/xref.ex` defining the internal module
   `FactsExtractor.Xref` with `@moduledoc false` and one public function
   `collect/3`: `collect(root, internal_groups, units)` returns
   `{:ok, {edge_kinds, edges, unresolved}} | {:error, String.t()}`.
   Behaviour:
   1. Declare the seven edge-kind records in a module attribute, each map
      with `"record" => "edge_kind"`, name, `compile_time` and meaning:
      `remote_call` false `"a call to a function in another module"`;
      `import` true `"an imported module"`; `alias` true
      `"an alias of another module"`; `require` true
      `"a required module"`; `struct` true
      `"a struct expansion of another module"`; `macro` true
      `"a macro call from another module"`; `behaviour` true
      `"a behaviour implemented by a module"`.
   2. Put `{FactsExtractor.Xref, :collector}` in `:persistent_term` pointing
      at `self()`. Call `Mix.Task.run("compile", ["--force", "--tracer",
      FactsExtractor.Xref.Tracer])`.
   3. Treat `:ok`, `:noop`, `{:ok, _diagnostics}` and
      `{:noop, _diagnostics}` as compile success; treat
      `{:error, diagnostics}` and any other return as failure: erase the
      persistent term and return `{:error, "Recompiling the project failed:
      " <> format_diagnostics(diagnostics)}` where `format_diagnostics`
      uses the diagnostics when present and `inspect/1` otherwise (this
      fills XC3). On an exception raised by the compile task, let the entry
      script's rescue record a failed phase.
   4. Drain every `{:gamio_xref_event, map}` message from the process
      mailbox with `receive ... after 0` into a list, then erase the
      persistent term.
   5. Recorded unit names are the set of `"name"` values in `units`.
      Project module names are the set of module names found by taking, for
      every group in `internal_groups["groups"]`, the sorted wildcard
      `Path.wildcard(Path.join([root, "_build", "*", "lib", group["name"],
      "ebin", "*.beam"]))`, taking each basename without `".beam"`, and
      removing a leading `"Elixir."`. Sort and uniq the project module list
      before building the set.
   6. For each event map:
      - skip when `from_unit == to_unit`;
      - skip when `from_unit` is not in the recorded unit set;
      - when `to_unit` is in the recorded unit set, build an edge record
        `%{"record" => "edge", "kind" => kind, "from_unit" => from_unit,
        "from_symbol" => nil, "to_unit" => to_unit, "to_symbol" =>
        to_symbol, "file" => relative_file, "line" => line}` where
        `relative_file` is
        `Path.relative_to(Path.expand(file, root), root)`;
      - when `to_unit` is not in the recorded unit set and is in the
        project module set, build an unresolved record
        `%{"record" => "unresolved", "phase" => "xref", "ref" => to_unit,
        "reason" => "module not found in the recorded units", "file" =>
        relative_file, "line" => line}`;
      - when `to_unit` is in neither set, skip the event (external
        modules such as `GenServer`, `Kernel` or `Enum` are outside the
        project graph and are not unresolved references).
   7. Deduplicate edges by the exact natural key Step 1 rule 7 defines,
      keeping the smallest `line` (integer lines before `nil`), and sort
      them by the same full key. Deduplicate unresolved records by
      `{phase, file, line, ref}` and sort them by the same key. Edge-kind
      records sort by name. Return the three lists.
5. Update `priv/extractors/elixir/extractor.exs`:
   1. Add `Code.require_file("tracer.ex", __DIR__)` then
      `Code.require_file("xref.ex", __DIR__)` after the existing requires.
      `tracer.ex` defines the collector callback module and `xref.ex`
      defines the xref phase; requiring tracer first makes the tracer
      module available to the compile task.
   2. Parse requested phase names from `args["phases"]` split on `","`
      into a set. The phases this entry understands are `"groups"`,
      `"source"`, `"beam"`, `"xref"`.
   3. Run the groups collection whenever any of those four is requested.
      Its phase record is `"ok"` with message `nil` when `"groups"` is in
      the requested set, and `"ok"` with message
      `"recorded to support the requested phases"` otherwise (the 002 rule
      extended to xref).
   4. Run the source collection when `"source"` is requested or `"xref"` is
      requested. Its phase record is `"ok"` with message `nil` when
      `"source"` is in the requested set, and `"ok"` with message
      `"recorded to support the requested phases"` when only xref implies
      it; counts are the 002 source counts. When neither is requested, the
      source record stays `"skipped"` / `"not requested"` and
      `source_units` is `[]`.
   5. Run the xref phase when `"xref"` is requested, after source and
      before beam, by calling `FactsExtractor.Xref.collect(root, internal,
      source_units)`. On `{:ok, {edge_kinds, edges, xref_unresolved}}`,
      record the phase `"ok"` with message `"recompiled the project"` and
      counts `%{"edge_kind" => length(edge_kinds), "edge" =>
      length(edges)}` plus `"unresolved" => length(xref_unresolved)` only
      when that length is greater than zero. On `{:error, message}`, record
      the phase `"failed"` with that message and use empty edge-kind, edge
      and xref-unresolved lists. On a rescued exception, record the phase
      `"failed"` with `Exception.message(error)` and use empty lists. When
      `"xref"` is not requested, record `"skipped"` / `"not requested"`
      with counts `%{}` and empty edge-kind and edge lists.
   6. Run the beam phase after xref exactly as 002 did, taking its file
      list after the xref compile so a fresh target gains beam facts from
      the same compile. When beam runs, the final written units are the
      beam-returned units; when beam is skipped or not requested, the final
      written units are `source_units`. Merge source, groups, xref and beam
      unresolved lists into one `unresolved` list.
   7. Call `FactsExtractor.Facts.write/10` with `out`, header, phases,
      `edge_kinds`, groups, group_edges, final units, symbols, `edges` and
      the merged unresolved list. The script writes nothing to stdout and
      exits 0 on success and on a rescued failed phase, as in 002.
6. Edit `lib/gamio/extract/elixir.ex`: add one `@external_resource` line
   and one `@sources` pair for `tracer.ex` and one for `xref.ex`, using the
   same `Path.expand("../../../priv/extractors/elixir/<name>", __DIR__)`
   form as the existing files. Change no other launcher behaviour in this
   step.

**Red check:** before Do.3, both new tests fail with a skipped xref phase
or missing edge records.
**Validate:** `mix test test/gamio/extract/elixir_test.exs`
**Expect:** exit 0, `0 failures` (the existing tests plus the two new
tests).
**If it fails:** if the xref test reports a missing edge for one of the
seven kinds, print the actual `edge` records and the `trace/2` event shapes
from the target compile; stop and report the observed event name and
metadata for the missing kind instead of inventing an event. If an edge
target is a project module but appears in `unresolved`, check the
project-module wildcard includes the umbrella/child ebin path and the
`"Elixir."` prefix removal. If `assert %{"line" => 14}` fails for `struct`
or 15 for `macro`, the tracer `line` fallback took `env.line` instead of
`Keyword.get(meta, :line)`; fix rule 5 of the tracer.

### Step 3 — Collect integration, fixture cycle and golden update

**Covers:** AC1, AC2, AC3 (collection side)

**Files:**
- edit `lib/gamio/commands/collect.ex` — valid phases, default phases, message
- edit `lib/gamio/extract/elixir.ex` — default phases include xref
- edit `test/support/elixir_project.ex` — make the umbrella apps call each other
- edit `test/gamio/commands/collect_test.exs` — update counts/phases and add xref tests
- edit `test/gamio/extract/elixir_test.exs` — update default-run phase assertion
- edit `test/golden/elixir_single.jsonl` — regenerate default-extraction golden

**Do:**
1. In `test/support/elixir_project.ex`, replace the umbrella
   `apps/sample_a/lib/sample_a.ex` content with exactly:

```elixir
defmodule SampleA do
  @moduledoc "Sample A."

  def hello do
    SampleB.hello()
  end
end
```

   The file still has seven lines and `hello/0` still starts at line 4 with
   body line 5; no other fixture content changes.
2. In `lib/gamio/commands/collect.ex`:
   - add `"xref"` to the accepted phase names so the valid set is
     `["source", "beam", "groups", "xref"]` and the default parsed list is
     `["source", "beam", "groups", "xref"]`;
   - change the invalid-phase message to XC2:
     `Option --phases needs a comma-separated subset of source, beam,
     groups, xref, got "VALUE".` with the received value substituted.
3. In `lib/gamio/extract/elixir.ex`, change the `opts[:phases]` default
   from `["source", "beam", "groups"]` to
   `["source", "beam", "groups", "xref"]`. Change nothing else there.
4. Update `test/gamio/commands/collect_test.exs`:
   1. In the default single-project test
      ("collect runs the built-in elixir extractor on a generated project
      and stores the run"), keep every assertion and update the counts map
      to exactly
      `%{"phase" => 4, "edge_kind" => 7, "group" => 1, "group_edge" => 0,
      "unit" => 6, "symbol" => 9, "edge" => 0, "unresolved" => 0}`; keep
      "every source phase status is ok" (now four phases, all ok for a
      compiled project).
   2. In "collect stores an umbrella project's groups", update the
      expected counts to
      `%{"phase" => 4, "edge_kind" => 7, "group" => 2, "group_edge" => 1,
      "unit" => 2, "symbol" => 2, "edge" => 2, "unresolved" => 0}`.
   3. In "phases source records the other phases skipped and stores the
      run", keep the existing assertions and add that the `xref` phase is
      `"skipped"` with message `"not requested"`; keep the counts map
      updated to include `"phase" => 4, "edge_kind" => 0, "edge" => 0`.
   4. In "an unknown or duplicate phase fails naming the valid phases",
      update the expected message to XC2 with `source, beam, groups, xref`
      (the same test values `"xref"`, `"source,source"` and `""` stay).
   5. In "dependency facts are excluded by default and recorded with
      include-deps", when the test compares the whole counts map, add
      `"phase" => 4, "edge_kind" => 7, "edge" => 0` to both the default and
      include-deps maps (default keeps `"group" => 1, "unresolved" => 1,
      "unit" => 6`; include-deps keeps `"group" => 2, "group_edge" => 1,
      "unresolved" => 0, "unit" => 7, "symbol" => 10`). When it asserts
      individual count keys, keep those assertions and add assertions that
      `counts["phase"] == 4`, `counts["edge_kind"] == 7` and `counts["edge"]
      == 0` for both calls.
   6. Add this test:

```elixir
  test "phases xref implies source and groups and stores the umbrella cycle edges" do
    root = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(root) end)
    ElixirProject.umbrella_project(root)
    ElixirProject.track(root)

    assert {:ok, %{data: data}} = call(root, %{"phases" => "xref"})
    assert data["counts"] == %{
             "phase" => 4,
             "edge_kind" => 7,
             "group" => 2,
             "group_edge" => 1,
             "unit" => 2,
             "symbol" => 2,
             "edge" => 2,
             "unresolved" => 0
           }

    phases = hd(data["sources"])["phases"] |> Map.new(&{&1["name"], &1})
    assert phases["xref"]["status"] == "ok"
    assert phases["xref"]["message"] == "recompiled the project"
    assert phases["source"]["status"] == "ok"
    assert phases["source"]["message"] == "recorded to support the requested phases"
    assert phases["groups"]["status"] == "ok"
    assert phases["groups"]["message"] == "recorded to support the requested phases"
    assert phases["beam"]["status"] == "skipped"
    assert phases["beam"]["message"] == "not requested"
  end
```

      This test assumes the existing `call/2` helper in `CollectTest` accepts
      `(root, opts)`; use the file's existing call shape and pass
      `%{"phases" => "xref"}` through its options argument.
5. In `test/gamio/extract/elixir_test.exs`, in the test that calls
   `Gamio.Extract.Elixir.run(root, out)` with no `phases:` option, update
   its phase assertions so all four phases are `"ok"` and the xref phase
   message is `"recompiled the project"`; if the test asserted exact phase
   count or names, include `"xref"`. Do not change its other assertions.
6. Regenerate `test/golden/elixir_single.jsonl` through a scratch probe
   test, never by hand: create
   `test/gamio/extract/golden_probe_test.exs` with module
   `Gamio.Extract.GoldenProbeTest` (`use ExUnit.Case`) that generates
   `single_project` in a tmp root, calls `ElixirProject.compile_project`,
   runs `Gamio.Extract.Elixir.run(root, out)` with default options, decodes
   each line, applies the existing `normalize/1` rules (header `root`
   `"/fixture/root"`, toolchain `%{"elixir" => "0.0.0", "otp" => "0"}`,
   `created_at` `"2000-01-01T00:00:00Z"`), encodes each map with
   `Jason.encode!/1`, joins with `"\n"` plus trailing `"\n"`, and writes it
   to `Path.expand("test/golden/elixir_single.jsonl")`. In the probe test
   assert the decoded golden has four phase records named `beam`, `groups`,
   `source`, `xref`; seven `edge_kind` records; six `unit` records; nine
   `symbol` records; zero `edge` records; zero `unresolved` records. Run
   `mix test test/gamio/extract/golden_probe_test.exs` once, then delete
   the probe file.
7. Format every edited file.

**Red check:** before Do.2–Do.3, the updated collect/extractor tests fail
on the old three-phase default and missing xref validation.
**Validate:** `mix test test/gamio/commands/collect_test.exs test/gamio/extract/elixir_test.exs test/support/elixir_project_test.exs`
**Expect:** exit 0, `0 failures`.
**If it fails:** if the umbrella edge count is not 2, print the decoded
`edge` records for the fixture and check `sample_a` line 5 (
`SampleB.hello()`) and `sample_b` line 5 (`SampleA.hello()`) are both
traced as `remote_call` between units `SampleA` and `SampleB`; stop and
report the actual edges if another project edge appears. If a count map
differs in `phase` or `edge_kind`, the launcher default was not updated or
the xref phase was not counted; recheck Do.2 and Do.3.

### Step 4 — Pure DSM and degree centrality

**Covers:** AC8

**Files:**
- create `lib/gamio/domain/dsm.ex`
- create `lib/gamio/domain/centrality.ex`
- create `test/gamio/domain/dsm_test.exs`
- create `test/gamio/domain/centrality_test.exs`

**Do:**
1. Write the test files first, exactly:

```elixir
defmodule Gamio.DSMTest do
  use ExUnit.Case, async: true

  doctest Gamio.DSM

  alias Gamio.DSM

  test "triangularize/2 is deterministic and orders dependencies before dependents" do
    vertices = ["C", "A", "B"]
    edges = [{"A", "B"}, {"B", "C"}, {"A", "B"}, {"A", "A"}, {"A", "Missing"}]

    expected = %{order: ["C", "B", "A"], groups: []}

    assert DSM.triangularize(vertices, edges) == expected
    assert DSM.triangularize(Enum.reverse(vertices), Enum.reverse(edges)) == expected
    assert DSM.triangularize(Enum.shuffle(vertices), Enum.shuffle(edges)) == expected
  end

  test "triangularize/2 returns sorted cyclic groups and orders condensation components" do
    assert DSM.triangularize(["A", "B"], [{"A", "B"}, {"B", "A"}]) ==
             %{order: ["A", "B"], groups: [["A", "B"]]}

    assert DSM.triangularize(
             ["C", "B", "A"],
             [{"A", "B"}, {"B", "A"}, {"C", "A"}]
           ) == %{order: ["A", "B", "C"], groups: [["A", "B"]]}

    assert DSM.triangularize(
             ["D", "C", "B", "A"],
             [{"B", "A"}, {"A", "B"}, {"D", "C"}, {"C", "D"}]
           ) == %{order: ["A", "B", "C", "D"], groups: [["A", "B"], ["C", "D"]]}
  end

  test "triangularize/2 handles an empty graph" do
    assert DSM.triangularize([], []) == %{order: [], groups: []}
  end
end
```

```elixir
defmodule Gamio.CentralityTest do
  use ExUnit.Case, async: true

  doctest Gamio.Centrality

  alias Gamio.Centrality

  test "degree_centrality/2 counts distinct directed edges and is deterministic" do
    vertices = ["A", "B", "C"]
    edges = [{"A", "B"}, {"A", "B"}, {"B", "C"}, {"A", "A"}, {"A", "Missing"}]

    expected = %{
      "A" => %{in_degree: 0, out_degree: 1, degree: 1},
      "B" => %{in_degree: 1, out_degree: 1, degree: 2},
      "C" => %{in_degree: 1, out_degree: 0, degree: 1}
    }

    assert Centrality.degree_centrality(vertices, edges) == expected
    assert Centrality.degree_centrality(Enum.reverse(vertices), Enum.reverse(edges)) == expected
    assert Centrality.degree_centrality(Enum.shuffle(vertices), Enum.shuffle(edges)) == expected
  end

  test "degree_centrality/2 keeps vertices with zero degree" do
    assert Centrality.degree_centrality(["A", "B"], []) == %{
             "A" => %{in_degree: 0, out_degree: 0, degree: 0},
             "B" => %{in_degree: 0, out_degree: 0, degree: 0}
           }
  end
end
```

2. Run `mix test test/gamio/domain/dsm_test.exs test/gamio/domain/centrality_test.exs`;
   both fail with an undefined-module error. That is the red check.
3. Create `lib/gamio/domain/dsm.ex` with module `Gamio.DSM`,
   `@moduledoc`, one public function with `@doc` and `@spec`:
   `triangularize(vertices, edges)` returning
   `%{order: [String.t()], groups: [[String.t()]]}`. Include these two
   `iex>` examples in the `@doc` exactly, because they run as doctests:

```elixir
    iex> Gamio.DSM.triangularize(["A", "B", "C"], [{"A", "B"}, {"B", "C"}])
    %{order: ["C", "B", "A"], groups: []}

    iex> Gamio.DSM.triangularize(["B", "A"], [{"A", "B"}, {"B", "A"}, {"A", "A"}])
    %{order: ["A", "B"], groups: [["A", "B"]]}
```

   Numbered behaviour:
   1. `vertices` is uniqed and sorted ascending. Keep an edge from `edges`
      only when both endpoints are in the vertex set and `from != to`;
      uniq and sort the remaining edges as `{from, to}`.
   2. Compute strongly connected components with Tarjan's algorithm over
      the adjacency map from each vertex to its sorted out-neighbors
      (`from -> to` edges). Visit vertices in sorted order and each
      adjacency list in sorted order. Sort each component's members
      ascending.
   3. `groups` is every component with more than one member, sorted by
      `List.first/1`; keep the same component list for ordering.
   4. Build the condensation DAG: each sorted component is one node,
      ordered by its first member; for every edge whose endpoints are in
      different components add a directed dependency from the from
      component to the to component (uniq and sort). Compute each
      component's remaining out-degree (distinct dependency components).
   5. Kahn's loop over the condensation: repeatedly choose, among
      components with remaining out-degree zero, the component with the
      lexicographically smallest first member; append its sorted members
      to `order`; for every component that depends on it decrement that
      component's remaining out-degree and add it to the ready set when it
      reaches zero. Stop when every component is appended.
   6. Return `%{order: order, groups: groups}`. No input map/list is
      mutated; repeated calls with different input orders return equal
      maps.
4. Create `lib/gamio/domain/centrality.ex` with module `Gamio.Centrality`,
   `@moduledoc`, one public function with `@doc` and `@spec`:
   `degree_centrality(vertices, edges)` returning
   `%{String.t() => %{in_degree: non_neg_integer(), out_degree:
   non_neg_integer(), degree: non_neg_integer()}}`. Include this doctest in
   the `@doc`:

```elixir
    iex> Gamio.Centrality.degree_centrality(["A", "B", "C"], [{"A", "B"}, {"A", "B"}, {"B", "C"}, {"A", "A"}])
    %{
      "A" => %{in_degree: 0, out_degree: 1, degree: 1},
      "B" => %{in_degree: 1, out_degree: 1, degree: 2},
      "C" => %{in_degree: 1, out_degree: 0, degree: 1}
    }
```

   Numbered behaviour: uniq the vertex list; keep edges whose endpoints are
   both vertices and `from != to`; uniq and sort them; start a map with
   every vertex at `%{in_degree: 0, out_degree: 0, degree: 0}`; for each
   edge increment `out_degree` on `from` and `in_degree` on `to`; then set
   each vertex's `degree` to `in_degree + out_degree`. Return the map.

**Red check:** before Do.3 and Do.4, both test files fail with an
undefined-module error.
**Validate:** `mix test test/gamio/domain/dsm_test.exs test/gamio/domain/centrality_test.exs`
**Expect:** exit 0, `0 failures` (the doctests and the listed tests pass).
**If it fails:** if a doctest map differs only in `order`, the condensation
tie-break or the `from -> to` dependency direction is reversed: an edge
`from -> to` means `from` depends on `to`, so `to` must appear before
`from` in `order`. Do not change the doctest expectations.

### Step 5 — Analysis behaviour and finding builder

**Covers:** AC5

**Files:**
- create `lib/gamio/analysis/analysis.ex`
- create `lib/gamio/analysis/finding.ex`
- create `test/gamio/analysis/analysis_test.exs`
- create `test/gamio/analysis/finding_test.exs`

**Do:**
1. Write the tests first:

```elixir
defmodule Gamio.AnalysisTest do
  use ExUnit.Case, async: true

  test "declares the four analysis callbacks" do
    assert Enum.sort(Gamio.Analysis.behaviour_info(:callbacks)) ==
             [describe: 0, id: 0, languages: 0, run: 2]
  end
end
```

```elixir
defmodule Gamio.Analysis.FindingTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.Finding

  test "new/7 builds the seven required fields and sorts unique evidence" do
    finding =
      Finding.new(
        "analysis.subject",
        "medium",
        "A title",
        "A subject",
        %{"count" => 2},
        [
          %{"file" => "b.ex", "line" => 2},
          %{"file" => "a.ex", "line" => nil},
          %{"file" => "a.ex", "line" => 5},
          %{"file" => "a.ex", "line" => 5},
          %{"file" => nil, "line" => 1}
        ],
        "A rationale."
      )

    assert Enum.sort(Map.keys(finding)) ==
             ["evidence", "id", "metrics", "rationale", "severity", "subject", "title"]

    assert finding["id"] == "analysis.subject"
    assert finding["severity"] == "medium"
    assert finding["title"] == "A title"
    assert finding["subject"] == "A subject"
    assert finding["metrics"] == %{"count" => 2}
    assert finding["rationale"] == "A rationale."

    assert finding["evidence"] == [
             %{"file" => "a.ex", "line" => 5},
             %{"file" => "a.ex", "line" => nil},
             %{"file" => "b.ex", "line" => 2}
           ]
  end

  test "new/7 rejects an unknown severity naming the value" do
    assert_raise ArgumentError, ~s{Unknown finding severity: "severe".}, fn ->
      Finding.new("id", "severe", "Title", "Subject", %{}, [], "Reason")
    end
  end
end
```

2. Run `mix test test/gamio/analysis/analysis_test.exs test/gamio/analysis/finding_test.exs`;
   the tests fail with undefined modules. That is the red check.
3. Create `lib/gamio/analysis/analysis.ex` defining `Gamio.Analysis` with
   `@moduledoc` and these types and callbacks:
   - `@type finding :: %{String.t() => term()}`;
   - `@type run_data :: %{String.t() => term()}`;
   - `@callback id() :: String.t()`;
   - `@callback describe() :: %{String.t() => term()}` — returns the map
     with string keys `"question"` and `"parameters"` (list of parameter
     metadata maps as produced by `Gamio.Analysis.Params`);
   - `@callback languages() :: [String.t()]` — a list of language ids or
     `["*"]`;
   - `@callback run(run_data(), map()) :: {:ok, [finding()]} | {:error, String.t()}`.
4. Create `lib/gamio/analysis/finding.ex` defining `Gamio.Analysis.Finding`
   with `@moduledoc` and one public function:
   `@spec new(String.t(), String.t(), String.t(), String.t(), map(),
   [map()], String.t()) :: Gamio.Analysis.finding()`. Numbered behaviour:
   1. When `severity` is not one of `"low"`, `"medium"`, `"high"`, raise
      `ArgumentError` with message
      `"Unknown finding severity: #{inspect(severity)}."`.
   2. Keep evidence entries whose `"file"` value is a binary; map each to
      `%{"file" => file, "line" => Map.get(entry, "line")}`; uniq the list;
      sort by `{file, line_sort}` where `line_sort` is `{0, line}` for an
      integer line and `{1, 0}` when the line is `nil` or any other term.
   3. Return a map with exactly the string keys `"id"`, `"severity"`,
      `"title"`, `"subject"`, `"metrics"`, `"evidence"` (the sorted list)
      and `"rationale"`, holding the seven arguments in that order.

**Red check:** before Do.3 and Do.4, both test files fail with undefined
modules.
**Validate:** `mix test test/gamio/analysis/analysis_test.exs test/gamio/analysis/finding_test.exs`
**Expect:** exit 0, `0 failures`.
**If it fails:** `behaviour_info/1` returning a different order means the
test's `Enum.sort` is missing; do not change the callback list. An evidence
order difference means the line sort put `nil` first instead of last.

### Step 6 — Shared analysis parameter decoding and validation

**Covers:** AC7 (parameter validation)

**Files:**
- create `lib/gamio/analysis/params.ex`
- create `test/gamio/analysis/params_test.exs`

**Do:**
1. Write the test file first:

```elixir
defmodule Gamio.Analysis.ParamsTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.Params

  test "decode/1 accepts nil and JSON objects and rejects everything else" do
    assert Params.decode(nil) == {:ok, %{}}
    assert Params.decode(~s({"scope":"Shop","limit":5})) == {:ok, %{"scope" => "Shop", "limit" => 5}}

    for bad <- ["{", "[]", ~s("text"), "1", "true", "null"] do
      assert Params.decode(bad) == {:error, "Option --params needs a JSON object."}
    end
  end

  test "validate_keys/3 names the first unknown parameter in sorted order" do
    assert Params.validate_keys(%{"scope" => "Shop"}, "a.id", ["scope", "limit"]) == :ok

    assert Params.validate_keys(%{"zeta" => 1, "alpha" => 2}, "a.id", ["scope"]) ==
             {:error, ~s{Unknown parameter "alpha" for analysis "a.id".}}
  end

  test "scope/2 defaults to nil and requires a non-empty string" do
    assert Params.scope(%{}, "a.id") == {:ok, nil}
    assert Params.scope(%{"scope" => "Shop"}, "a.id") == {:ok, "Shop"}

    for bad <- ["", 1, true, nil, []] do
      assert Params.scope(%{"scope" => bad}, "a.id") ==
               {:error, ~s{Analysis "a.id" parameter "scope" needs a non-empty string.}}
    end
  end

  test "limit/3 applies the default and enforces 1 to 1000" do
    assert Params.limit(%{}, "a.id", 10) == {:ok, 10}
    assert Params.limit(%{"limit" => 1}, "a.id", 10) == {:ok, 1}
    assert Params.limit(%{"limit" => 1000}, "a.id", 10) == {:ok, 1000}

    for bad <- [0, 1001, -1, "5", 1.5, nil] do
      assert Params.limit(%{"limit" => bad}, "a.id", 10) ==
               {:error, ~s{Analysis "a.id" parameter "limit" needs a positive integer no larger than 1000.}}
    end
  end

  test "internal_segment/2 defaults to Internal and requires a non-empty string" do
    assert Params.internal_segment(%{}, "a.id") == {:ok, "Internal"}
    assert Params.internal_segment(%{"internal_segment" => "Private"}, "a.id") == {:ok, "Private"}

    for bad <- ["", 1, nil, []] do
      assert Params.internal_segment(%{"internal_segment" => bad}, "a.id") ==
               {:error, ~s{Analysis "a.id" parameter "internal_segment" needs a non-empty string.}}
    end
  end

  test "edge_kinds/3 defaults to all declared kinds and validates a non-empty list" do
    assert Params.edge_kinds(%{}, "a.id", ["remote_call", "macro"]) ==
             {:ok, ["macro", "remote_call"]}

    assert Params.edge_kinds(%{"edge_kinds" => ["remote_call"]}, "a.id", ["remote_call", "macro"]) ==
             {:ok, ["remote_call"]}

    for bad <- [[], ["remote_call", 1], "remote_call", nil, true] do
      assert Params.edge_kinds(%{"edge_kinds" => bad}, "a.id", ["remote_call"]) ==
               {:error, ~s{Analysis "a.id" parameter "edge_kinds" needs a non-empty array of edge kind names.}}
    end

    assert Params.edge_kinds(%{"edge_kinds" => ["bogus"]}, "a.id", ["remote_call", "macro"]) ==
             {:error,
              ~s{Unknown edge kind "bogus" for analysis "a.id". Declared edge kinds: macro, remote_call.}}

    assert Params.edge_kinds(%{"edge_kinds" => ["bogus"]}, "a.id", []) ==
             {:error,
              ~s{Unknown edge kind "bogus" for analysis "a.id". The run declares no edge kinds.}}

    assert Params.edge_kinds(%{}, "a.id", []) == {:ok, []}
  end

  test "allowed/3 defaults to an empty object and names unknown groups" do
    assert Params.allowed(%{}, "a.id", ["web", "shop"]) == {:ok, %{}}

    allowed = %{"web" => ["shop"], "shop" => []}

    assert Params.allowed(%{"allowed" => allowed}, "a.id", ["web", "shop", "dep"]) ==
             {:ok, allowed}

    for bad <- [[], ~s(text), %{"web" => "shop"}, %{"web" => [1]}, %{1 => ["web"]}] do
      assert Params.allowed(%{"allowed" => bad}, "a.id", ["web"]) ==
               {:error,
                ~s{Analysis "a.id" parameter "allowed" needs an object mapping group names to arrays of group names.}}
    end

    assert Params.allowed(%{"allowed" => %{"web" => ["bogus"]}}, "a.id", ["web", "shop"]) ==
             {:error,
              ~s{Analysis "a.id" parameter "allowed" names unknown group "bogus". Known groups: shop, web.}}

    assert Params.allowed(%{"allowed" => %{"bogus" => []}}, "a.id", []) ==
             {:error,
              ~s{Analysis "a.id" parameter "allowed" names unknown group "bogus". The run records no groups.}}
  end

  test "in_scope?/2 matches a namespace and its dotted children only" do
    assert Params.in_scope?("Foo.Bar", nil)
    assert Params.in_scope?("Foo", "Foo")
    assert Params.in_scope?("Foo.Bar", "Foo")
    assert Params.in_scope?("Foo.Bar.Baz", "Foo")
    refute Params.in_scope?("Food", "Foo")
    refute Params.in_scope?("Food.Bar", "Foo")
    refute Params.in_scope?("Foo", "Foo.Bar")
  end

  test "metadata helpers return the parameter descriptors" do
    assert Params.scope_meta()["name"] == "scope"
    assert Params.scope_meta()["type"] == "string"
    assert Params.scope_meta()["required"] == false
    assert Params.scope_meta()["default"] == nil

    assert Params.limit_meta(10)["name"] == "limit"
    assert Params.limit_meta(10)["default"] == 10
    assert Params.limit_meta(100)["default"] == 100

    assert Params.edge_kinds_meta("desc") == %{
             "name" => "edge_kinds",
             "type" => "array of strings",
             "required" => false,
             "default" => nil,
             "description" => "desc"
           }

    assert Params.allowed_meta()["name"] == "allowed"
    assert Params.allowed_meta()["default"] == %{}

    assert Params.internal_segment_meta()["name"] == "internal_segment"
    assert Params.internal_segment_meta()["default"] == "Internal"
  end
end
```

2. Run `mix test test/gamio/analysis/params_test.exs`; it fails with an
   undefined module. That is the red check.
3. Create `lib/gamio/analysis/params.ex` defining `Gamio.Analysis.Params`
   with `@moduledoc` and these public functions, each with `@doc` and
   `@spec`:
   - `decode(value)` with `value` `String.t() | nil`: `nil` → `{:ok, %{}}`;
     decode a binary with `Jason.decode/1`; return `{:ok, map}` only when
     the decoded value is a map; every other result, including an invalid
     JSON string and every non-map JSON value, returns
     `{:error, "Option --params needs a JSON object."}`.
   - `validate_keys(params, analysis_id, allowed)` returning
     `:ok | {:error, String.t()}`: sort the keys of `params`; the first key
     not in `allowed` returns
     `{:error, "Unknown parameter \"#{key}\" for analysis \"#{analysis_id}\"."}`;
     when every key is in `allowed` return `:ok`.
   - `scope(params, analysis_id)` returning `{:ok, nil | String.t()} | {:error, String.t()}`:
     absent key → `{:ok, nil}`; a non-empty binary → `{:ok, value}`; every
     other value → PA2 with the analysis id.
   - `limit(params, analysis_id, default)` returning
     `{:ok, pos_integer()} | {:error, String.t()}`: absent key →
     `{:ok, default}`; an integer from 1 to 1000 inclusive →
     `{:ok, value}`; every other value → PA3 with the analysis id.
   - `internal_segment(params, analysis_id)` returning
     `{:ok, String.t()} | {:error, String.t()}`: absent key →
     `{:ok, "Internal"}`; a non-empty binary → `{:ok, value}`; every other
     value → PA4.
   - `edge_kinds(params, analysis_id, declared_names)` returning
     `{:ok, [String.t()]} | {:error, String.t()}`: normalise
     `declared_names` to uniq sorted strings; absent key →
     `{:ok, declared}`; a present value must be a non-empty list whose
     elements are all binaries, otherwise PA5; then check elements in
     input order against `declared`: the first element not declared
     returns PA7 when `declared == []`, else PA6 with
     `Enum.join(declared, ", ")`; a valid list returns `{:ok, list}`.
   - `allowed(params, analysis_id, group_names)` returning
     `{:ok, map()} | {:error, String.t()}`: normalise `group_names` to uniq
     sorted strings; absent key → `{:ok, %{}}`; a present value must be a
     map whose keys are binaries and whose values are lists of binaries,
     otherwise PA8; then check keys in sorted order and each value list in
     order against `group_names`: the first unknown name returns PA10 when
     `group_names == []`, else PA9 with `Enum.join(group_names, ", ")`;
     otherwise `{:ok, value}`.
   - `in_scope?(name, scope)` returning `boolean()`:
     `in_scope?(_name, nil)` is `true`; otherwise `name == scope` or
     `String.starts_with?(name, scope <> ".")`.
   - Five metadata functions returning literal maps:
     `scope_meta/0` =
     `%{"name" => "scope", "type" => "string", "required" => false,
     "default" => nil, "description" => "Restrict the analysis to names
     equal to this value or starting with it followed by a dot."}`;
     `limit_meta(default)` =
     `%{"name" => "limit", "type" => "integer", "required" => false,
     "default" => default, "description" => "Maximum number of findings to
     return (1 to 1000)."}`;
     `edge_kinds_meta(description)` =
     `%{"name" => "edge_kinds", "type" => "array of strings", "required" =>
     false, "default" => nil, "description" => description}`;
     `allowed_meta/0` =
     `%{"name" => "allowed", "type" => "object of arrays of strings",
     "required" => false, "default" => %{}, "description" => "Allowed
     group-to-group edges as {from: [to, ...]}; edges into external groups
     are always allowed."}`;
     `internal_segment_meta/0` =
     `%{"name" => "internal_segment", "type" => "string", "required" =>
     false, "default" => "Internal", "description" => "Namespace segment
     that marks internal units."}`.
4. Keep `Jason` used only in `decode/1` in this module; no other function
   in it calls `Jason`.

**Red check:** before Do.3, the test file fails with an undefined module.
**Validate:** `mix test test/gamio/analysis/params_test.exs`
**Expect:** exit 0, `0 failures`.
**If it fails:** a message mismatch means one of PA1–PA11 has a different
word order or punctuation; copy the exact text from §2.5. If
`in_scope?("Food", "Foo")` returns true, the prefix comparison omitted the
dot.

### Step 7 — Analysis snapshot test helper

**Covers:** setup (shared pure analysis fixture for AC2, AC5, AC6, AC7)

**Files:**
- create `test/support/analysis_data.ex`
- create `test/support/analysis_data_test.exs`

**Do:**
1. Write the test file first:

```elixir
defmodule Gamio.Test.AnalysisDataTest do
  use ExUnit.Case, async: true

  alias Gamio.Test.AnalysisData

  test "sample/0 carries every fact group the nine analyses read" do
    data = AnalysisData.sample()

    assert data["languages"] == ["elixir"]
    assert length(data["edge_kinds"]) == 2
    assert length(data["groups"]) == 3
    assert length(data["group_edges"]) == 2
    assert length(data["units"]) == 4
    assert length(data["symbols"]) == 4
    assert length(data["edges"]) == 5

    assert Enum.map(data["edge_kinds"], &{&1["name"], &1["compile_time"]}) == [
             {"macro", true},
             {"remote_call", false}
           ]

    assert Enum.find(data["group_edges"], &(&1["from"] == "web"))["to"] == "shop"

    assert Enum.find(data["units"], &(&1["name"] == "Shop.Accounts.Internal.Cache"))["file"] ==
             "lib/shop/accounts/internal/cache.ex"

    assert Enum.any?(data["symbols"], &(&1["name"] == "create_user" and &1["complexity"] == 12))
    assert Enum.any?(data["edges"], &(&1["kind"] == "macro" and &1["to_unit"] == "Shop.Ledger"))
  end
end
```

2. Run `mix test test/support/analysis_data_test.exs`; it fails with an
   undefined module. That is the red check.
3. Create `test/support/analysis_data.ex` defining `Gamio.Test.AnalysisData`
   with `@moduledoc` and one public function `sample/0` returning this exact
   map (string keys, lists in the order shown):

```elixir
%{
  "languages" => ["elixir"],
  "edge_kinds" => [
    %{"language" => "elixir", "name" => "macro", "compile_time" => true, "meaning" => "a macro call"},
    %{"language" => "elixir", "name" => "remote_call", "compile_time" => false, "meaning" => "a remote call"}
  ],
  "groups" => [
    %{"language" => "elixir", "name" => "dep", "kind" => "otp_app", "path" => "deps/dep", "external" => true},
    %{"language" => "elixir", "name" => "shop", "kind" => "otp_app", "path" => ".", "external" => false},
    %{"language" => "elixir", "name" => "web", "kind" => "otp_app", "path" => "apps/web", "external" => false}
  ],
  "group_edges" => [
    %{"language" => "elixir", "from" => "shop", "to" => "dep", "kind" => "dependency"},
    %{"language" => "elixir", "from" => "web", "to" => "shop", "kind" => "dependency"}
  ],
  "units" => [
    %{"language" => "elixir", "name" => "Shop.Accounts", "kind" => "module", "group" => "shop", "file" => "lib/shop/accounts.ex", "line" => 1, "loc" => 520, "documented" => true},
    %{"language" => "elixir", "name" => "Shop.Accounts.Internal.Cache", "kind" => "module", "group" => "shop", "file" => "lib/shop/accounts/internal/cache.ex", "line" => 1, "loc" => 40, "documented" => false},
    %{"language" => "elixir", "name" => "Shop.Billing", "kind" => "module", "group" => "shop", "file" => "lib/shop/billing.ex", "line" => 1, "loc" => 210, "documented" => true},
    %{"language" => "elixir", "name" => "Shop.Ledger", "kind" => "module", "group" => "shop", "file" => "lib/shop/ledger.ex", "line" => 1, "loc" => 30, "documented" => true}
  ],
  "symbols" => [
    %{"language" => "elixir", "unit" => "Shop.Accounts", "name" => "create_user", "arity" => 1, "kind" => "def", "public" => true, "file" => "lib/shop/accounts.ex", "line_start" => 4, "line_end" => 20, "loc" => 17, "complexity" => 12, "documented" => false, "specced" => false},
    %{"language" => "elixir", "unit" => "Shop.Accounts", "name" => "validate", "arity" => 1, "kind" => "def", "public" => true, "file" => "lib/shop/accounts.ex", "line_start" => 22, "line_end" => 25, "loc" => 4, "complexity" => 3, "documented" => true, "specced" => false},
    %{"language" => "elixir", "unit" => "Shop.Billing", "name" => "charge", "arity" => 2, "kind" => "def", "public" => true, "file" => "lib/shop/billing.ex", "line_start" => 3, "line_end" => 12, "loc" => 10, "complexity" => 8, "documented" => true, "specced" => true},
    %{"language" => "elixir", "unit" => "Shop.Billing", "name" => "unused", "arity" => 0, "kind" => "def", "public" => true, "file" => "lib/shop/billing.ex", "line_start" => 14, "line_end" => 16, "loc" => 3, "complexity" => 1, "documented" => true, "specced" => true}
  ],
  "edges" => [
    %{"language" => "elixir", "kind" => "remote_call", "from_unit" => "Shop.Accounts", "from_symbol" => nil, "to_unit" => "Shop.Billing", "to_symbol" => %{"name" => "charge", "arity" => 2}, "file" => "lib/shop/accounts.ex", "line" => 8},
    %{"language" => "elixir", "kind" => "macro", "from_unit" => "Shop.Accounts", "from_symbol" => nil, "to_unit" => "Shop.Ledger", "to_symbol" => nil, "file" => "lib/shop/accounts.ex", "line" => 9},
    %{"language" => "elixir", "kind" => "remote_call", "from_unit" => "Shop.Billing", "from_symbol" => nil, "to_unit" => "Shop.Accounts", "to_symbol" => %{"name" => "create_user", "arity" => 1}, "file" => "lib/shop/billing.ex", "line" => 6},
    %{"language" => "elixir", "kind" => "macro", "from_unit" => "Shop.Billing", "from_symbol" => nil, "to_unit" => "Shop.Accounts", "to_symbol" => nil, "file" => "lib/shop/billing.ex", "line" => 7},
    %{"language" => "elixir", "kind" => "remote_call", "from_unit" => "Shop.Billing", "from_symbol" => nil, "to_unit" => "Shop.Accounts.Internal.Cache", "to_symbol" => nil, "file" => "lib/shop/billing.ex", "line" => 10}
  ]
}
```

**Red check:** before Do.3, the test fails with an undefined module.
**Validate:** `mix test test/support/analysis_data_test.exs`
**Expect:** exit 0, `1 test, 0 failures`.
**If it fails:** compare the requested key against the map above; a missing
`"language"` key or a different count is a transcription error.

### Step 8 — Size and complexity analyses

**Covers:** AC5, AC6, AC7

**Files:**
- create `lib/gamio/analysis/size_largest_modules.ex`
- create `lib/gamio/analysis/complexity_hotspots.ex`
- create `test/gamio/analysis/size_largest_modules_test.exs`
- create `test/gamio/analysis/complexity_hotspots_test.exs`

**Do:**
1. Write the tests first:

```elixir
defmodule Gamio.Analysis.SizeLargestModulesTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.SizeLargestModules
  alias Gamio.Test.AnalysisData

  test "ranks units by loc with metrics and evidence" do
    assert {:ok, findings} = SizeLargestModules.run(AnalysisData.sample(), %{})

    assert Enum.map(findings, & &1["subject"]) == [
             "Shop.Accounts",
             "Shop.Billing",
             "Shop.Accounts.Internal.Cache",
             "Shop.Ledger"
           ]

    assert hd(findings) == %{
             "id" => "size.largest_modules:Shop.Accounts",
             "severity" => "high",
             "title" => "Large module",
             "subject" => "Shop.Accounts",
             "metrics" => %{"loc" => 520, "symbols" => 2},
             "evidence" => [%{"file" => "lib/shop/accounts.ex", "line" => 1}],
             "rationale" => "Ranked by lines of code; 520 lines across 2 symbols."
           }

    second = Enum.at(findings, 1)
    assert second["severity"] == "medium"
    assert second["metrics"] == %{"loc" => 210, "symbols" => 2}
  end

  test "scope matches the namespace boundary and limit truncates" do
    assert {:ok, findings} =
             SizeLargestModules.run(AnalysisData.sample(), %{"scope" => "Shop.Accounts"})

    assert Enum.map(findings, & &1["subject"]) ==
             ["Shop.Accounts", "Shop.Accounts.Internal.Cache"]

    assert SizeLargestModules.run(AnalysisData.sample(), %{"scope" => "Shop.Acc"}) ==
             {:ok, []}

    assert {:ok, [only]} = SizeLargestModules.run(AnalysisData.sample(), %{"limit" => 1})
    assert only["subject"] == "Shop.Accounts"
  end

  test "invalid parameters are refused with exact messages" do
    assert SizeLargestModules.run(AnalysisData.sample(), %{"limit" => 0}) ==
             {:error,
              ~s{Analysis "size.largest_modules" parameter "limit" needs a positive integer no larger than 1000.}}

    assert SizeLargestModules.run(AnalysisData.sample(), %{"nope" => 1}) ==
             {:error, ~s{Unknown parameter "nope" for analysis "size.largest_modules".}}
  end

  test "catalog metadata declares the question, parameters and languages" do
    assert SizeLargestModules.id() == "size.largest_modules"
    assert SizeLargestModules.languages() == ["*"]
    desc = SizeLargestModules.describe()
    assert desc["question"] == "Where is the bulk of the code?"
    assert Enum.map(desc["parameters"], & &1["name"]) == ["scope", "limit"]
    assert Enum.at(desc["parameters"], 1)["default"] == 10
  end
end
```

```elixir
defmodule Gamio.Analysis.ComplexityHotspotsTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.ComplexityHotspots
  alias Gamio.Test.AnalysisData

  test "ranks symbols by complexity with metrics and evidence" do
    assert {:ok, findings} = ComplexityHotspots.run(AnalysisData.sample(), %{})

    assert Enum.map(findings, & &1["subject"]) == [
             "Shop.Accounts.create_user/1",
             "Shop.Billing.charge/2",
             "Shop.Accounts.validate/1"
           ]

    assert hd(findings) == %{
             "id" => "complexity.hotspots:Shop.Accounts.create_user/1",
             "severity" => "high",
             "title" => "Complex function",
             "subject" => "Shop.Accounts.create_user/1",
             "metrics" => %{
               "complexity" => 12,
               "loc" => 17,
               "line_start" => 4,
               "line_end" => 20
             },
             "evidence" => [%{"file" => "lib/shop/accounts.ex", "line" => 4}],
             "rationale" => "Cyclomatic complexity 12; 17 lines from line 4 to line 20."
           }

    assert Enum.at(findings, 1)["severity"] == "medium"
    assert Enum.at(findings, 2)["severity"] == "low"
  end

  test "scope, limit and invalid parameters are enforced" do
    assert {:ok, findings} =
             ComplexityHotspots.run(AnalysisData.sample(), %{"scope" => "Shop.Billing"})

    assert Enum.map(findings, & &1["subject"]) == ["Shop.Billing.charge/2"]

    assert {:ok, one} = ComplexityHotspots.run(AnalysisData.sample(), %{"limit" => 1})
    assert length(one) == 1

    assert ComplexityHotspots.run(AnalysisData.sample(), %{"nope" => 1}) ==
             {:error, ~s{Unknown parameter "nope" for analysis "complexity.hotspots".}}
  end

  test "catalog metadata declares the question, parameters and languages" do
    assert ComplexityHotspots.id() == "complexity.hotspots"
    assert ComplexityHotspots.languages() == ["*"]
    desc = ComplexityHotspots.describe()
    assert desc["question"] == "Which functions are the most complex?"
    assert Enum.map(desc["parameters"], & &1["name"]) == ["scope", "limit"]
  end
end
```

2. Run both test files; they fail with undefined modules. That is the
   red check.
3. Create `lib/gamio/analysis/size_largest_modules.ex` defining
   `Gamio.Analysis.SizeLargestModules` with `@behaviour Gamio.Analysis`,
   `@moduledoc`, and `@impl true` callbacks:
   - `id/0` returns `"size.largest_modules"`; `languages/0` returns
     `["*"]`; `describe/0` returns
     `%{"question" => "Where is the bulk of the code?", "parameters" =>
     [Params.scope_meta(), Params.limit_meta(10)]}`.
   - `run/2`: validate keys `["scope", "limit"]`; `scope` via
     `Params.scope/2`; `limit` via `Params.limit/3` with default 10. Count
     symbols per unit from `data["symbols"]` (`"unit"` key); keep units
     whose `"name"` is `Params.in_scope?(name, scope)`; sort by
     `{-loc, name}`; take `limit`. Build one finding per unit:
     id `"size.largest_modules:" <> name`, title `"Large module"`,
     subject `name`, metrics `%{"loc" => loc, "symbols" => symbol_count}`,
     evidence `[%{"file" => file, "line" => unit["line"]}]` when
     `unit["file"]` is a binary and `[]` otherwise, rationale
     `"Ranked by lines of code; #{loc} lines across #{symbol_count}
     symbols."`, severity `"high"` when `loc >= 500`, `"medium"` when
     `loc >= 200`, otherwise `"low"`. Use `Finding.new/7`. Return
     `{:ok, findings}`.
4. Create `lib/gamio/analysis/complexity_hotspots.ex` defining
   `Gamio.Analysis.ComplexityHotspots` with `@behaviour Gamio.Analysis`,
   `@moduledoc` and `@impl true` callbacks:
   - `id/0` returns `"complexity.hotspots"`; `languages/0` returns
     `["*"]`; `describe/0` returns
     `%{"question" => "Which functions are the most complex?",
     "parameters" => [Params.scope_meta(), Params.limit_meta(10)]}`.
   - `run/2`: validate keys `["scope", "limit"]`; parse scope and limit
     (default 10). Keep symbols whose `"complexity"` is an integer and
     whose `"unit"` is `Params.in_scope?(unit, scope)`. Sort by
     `{-complexity, -loc, unit, name, arity_or_minus_one, kind}`. Take
     `limit`. Label each symbol `"#{unit}.#{name}/#{arity}"` when
     `arity` is an integer, else `"#{unit}.#{name}"`. Build findings with
     id `"complexity.hotspots:" <> label`, title `"Complex function"`,
     subject `label`, metrics `%{"complexity" => complexity, "loc" => loc,
     "line_start" => line_start, "line_end" => line_end}`, evidence
     `[%{"file" => symbol["file"], "line" => symbol["line_start"]}]`,
     rationale `"Cyclomatic complexity #{complexity}; #{loc} lines from
     line #{line_start} to line #{line_end}."`, severity `"high"` when
     `complexity >= 10`, `"medium"` when `complexity >= 5`, else `"low"`.
     Use `Finding.new/7`; return `{:ok, findings}`.

**Red check:** before Do.3 and Do.4, both test files fail with undefined
modules.
**Validate:** `mix test test/gamio/analysis/size_largest_modules_test.exs test/gamio/analysis/complexity_hotspots_test.exs`
**Expect:** exit 0, `0 failures`.
**If it fails:** a second-place order difference means the tie-breaker
inside the sort key is missing; the sort keys in Do.3 and Do.4 are exact.
A finding key mismatch means a `Finding.new/7` argument was reordered;
`new(id, severity, title, subject, metrics, evidence, rationale)`.

### Step 9 — Hub and cycle analyses

**Covers:** AC2, AC5, AC6, AC7

**Files:**
- create `lib/gamio/analysis/coupling_hubs.ex`
- create `lib/gamio/analysis/coupling_cycles.ex`
- create `test/gamio/analysis/coupling_hubs_test.exs`
- create `test/gamio/analysis/coupling_cycles_test.exs`

**Do:**
1. Write the tests first:

```elixir
defmodule Gamio.Analysis.CouplingHubsTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.CouplingHubs
  alias Gamio.Test.AnalysisData

  test "ranks units by degree with incident edge evidence" do
    assert {:ok, findings} = CouplingHubs.run(AnalysisData.sample(), %{})

    assert Enum.map(findings, & &1["subject"]) == [
             "Shop.Accounts",
             "Shop.Billing",
             "Shop.Accounts.Internal.Cache",
             "Shop.Ledger"
           ]

    assert hd(findings) == %{
             "id" => "coupling.hubs:Shop.Accounts",
             "severity" => "low",
             "title" => "Hub module",
             "subject" => "Shop.Accounts",
             "metrics" => %{"in_degree" => 1, "out_degree" => 2, "degree" => 3},
             "evidence" => [
               %{"file" => "lib/shop/accounts.ex", "line" => 8},
               %{"file" => "lib/shop/accounts.ex", "line" => 9},
               %{"file" => "lib/shop/billing.ex", "line" => 6},
               %{"file" => "lib/shop/billing.ex", "line" => 7}
             ],
             "rationale" => "1 inbound and 2 outbound unit dependencies (3 distinct edges)."
           }
  end

  test "edge_kinds restricts the graph and scope restricts subjects" do
    assert {:ok, findings} =
             CouplingHubs.run(AnalysisData.sample(), %{"edge_kinds" => ["macro"]})

    assert Enum.map(findings, & &1["subject"]) == [
             "Shop.Accounts",
             "Shop.Billing",
             "Shop.Ledger"
           ]

    assert hd(findings)["metrics"] == %{"in_degree" => 1, "out_degree" => 1, "degree" => 2}

    assert {:ok, [only]} =
             CouplingHubs.run(AnalysisData.sample(), %{"scope" => "Shop.Billing"})

    assert only["subject"] == "Shop.Billing"
    assert only["metrics"] == %{"in_degree" => 1, "out_degree" => 2, "degree" => 3}
  end

  test "invalid parameters are refused with exact messages" do
    assert CouplingHubs.run(AnalysisData.sample(), %{"edge_kinds" => ["bogus"]}) ==
             {:error,
              ~s{Unknown edge kind "bogus" for analysis "coupling.hubs". Declared edge kinds: macro, remote_call.}}

    assert CouplingHubs.run(AnalysisData.sample(), %{"nope" => 1}) ==
             {:error, ~s{Unknown parameter "nope" for analysis "coupling.hubs".}}
  end

  test "catalog metadata declares the question, parameters and languages" do
    assert CouplingHubs.id() == "coupling.hubs"
    assert CouplingHubs.languages() == ["*"]
    desc = CouplingHubs.describe()
    assert desc["question"] == "Which modules have the highest in and out degree?"
    assert Enum.map(desc["parameters"], & &1["name"]) == ["scope", "edge_kinds", "limit"]
  end
end
```

```elixir
defmodule Gamio.Analysis.CouplingCyclesTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.CouplingCycles
  alias Gamio.Test.AnalysisData

  test "lists each cyclic group with members, suggested layering and closing edge evidence" do
    assert {:ok, findings} = CouplingCycles.run(AnalysisData.sample(), %{})

    assert findings == [
             %{
               "id" => "coupling.cycles:Shop.Accounts,Shop.Billing",
               "severity" => "low",
               "title" => "Dependency cycle",
               "subject" => "Shop.Accounts, Shop.Billing",
               "metrics" => %{
                 "size" => 2,
                 "members" => ["Shop.Accounts", "Shop.Billing"],
                 "layering" => ["Shop.Accounts", "Shop.Billing"]
               },
               "evidence" => [
                 %{"file" => "lib/shop/accounts.ex", "line" => 8},
                 %{"file" => "lib/shop/billing.ex", "line" => 6},
                 %{"file" => "lib/shop/billing.ex", "line" => 7}
               ],
               "rationale" =>
                 "These 2 modules form a cycle. Suggested layering (dependencies first): Shop.Accounts, Shop.Billing; remove the references from an earlier module to a later one."
             }
           ]
  end

  test "edge_kinds restrict cycle edges and scope selects subject groups" do
    assert {:ok, [finding]} =
             CouplingCycles.run(AnalysisData.sample(), %{"edge_kinds" => ["remote_call"]})

    assert finding["evidence"] == [
             %{"file" => "lib/shop/accounts.ex", "line" => 8},
             %{"file" => "lib/shop/billing.ex", "line" => 6}
           ]

    assert CouplingCycles.run(AnalysisData.sample(), %{"edge_kinds" => ["macro"]}) == {:ok, []}

    assert {:ok, [_one]} =
             CouplingCycles.run(AnalysisData.sample(), %{"scope" => "Shop.Accounts"})

    assert CouplingCycles.run(AnalysisData.sample(), %{"scope" => "Shop.Ledger"}) == {:ok, []}
  end

  test "running twice returns the same findings" do
    data = AnalysisData.sample()
    assert CouplingCycles.run(data, %{}) == CouplingCycles.run(data, %{})
  end

  test "catalog metadata declares the question, parameters and languages" do
    assert CouplingCycles.id() == "coupling.cycles"
    assert CouplingCycles.languages() == ["*"]
    desc = CouplingCycles.describe()
    assert desc["question"] == "Which modules form cycles, and what layering avoids them?"
    assert Enum.map(desc["parameters"], & &1["name"]) == ["scope", "edge_kinds", "limit"]
    assert Enum.at(desc["parameters"], 2)["default"] == 100
  end
end
```

2. Run both test files; they fail with undefined modules. That is the
   red check.
3. Create `lib/gamio/analysis/coupling_hubs.ex` defining
   `Gamio.Analysis.CouplingHubs` with `@behaviour Gamio.Analysis`,
   `@moduledoc` and `@impl true` callbacks:
   - `id/0` returns `"coupling.hubs"`; `languages/0` returns `["*"]`;
     `describe/0` returns
     `%{"question" => "Which modules have the highest in and out degree?",
     "parameters" => [Params.scope_meta(),
     Params.edge_kinds_meta("Edge kinds to include; default: every kind
     the run declares."), Params.limit_meta(10)]}`.
   - `run/2`: validate keys `["scope", "edge_kinds", "limit"]`; parse
     scope; parse `edge_kinds` with the declared names
     `data["edge_kinds"] |> Enum.map(& &1["name"])`; parse limit default
     10. Vertices are all unit names from `data["units"]`. Keep edges
     whose `"kind"` is in the chosen kinds, whose `"from_unit"` and
     `"to_unit"` are both vertices, and whose endpoints differ. Call
     `Gamio.Centrality.degree_centrality(vertices, pairs)` where pairs
     are `{from_unit, to_unit}` from the kept edges. Keep vertices whose
     name is `Params.in_scope?(name, scope)` and whose `degree > 0`; sort
     by `{-degree, name}`; take `limit`. For each vertex, incident edges
     are the kept edges whose `"from_unit"` or `"to_unit"` equals the
     vertex; evidence is their `"file"`/`"line"` pairs through
     `Finding.new/7` (which sorts and dedupes). Build findings with id
     `"coupling.hubs:" <> name`, title `"Hub module"`, subject `name`,
     metrics `%{"in_degree" => in_degree, "out_degree" => out_degree,
     "degree" => degree}`, rationale `"#{in_degree} inbound and
     #{out_degree} outbound unit dependencies (#{degree} distinct
     edges)."`, severity `"high"` when `degree >= 10`, `"medium"` when
     `degree >= 5`, else `"low"`. Return `{:ok, findings}`.
4. Create `lib/gamio/analysis/coupling_cycles.ex` defining
   `Gamio.Analysis.CouplingCycles` with `@behaviour Gamio.Analysis`,
   `@moduledoc` and `@impl true` callbacks:
   - `id/0` returns `"coupling.cycles"`; `languages/0` returns `["*"]`;
     `describe/0` returns
     `%{"question" => "Which modules form cycles, and what layering avoids
     them?", "parameters" => [Params.scope_meta(),
     Params.edge_kinds_meta("Edge kinds to include; default: every kind
     the run declares."), Params.limit_meta(100)]}`.
   - `run/2`: validate keys `["scope", "edge_kinds", "limit"]`; parse
     scope, edge kinds against declared names, limit default 100. Vertices
     are all unit names; keep edges with chosen kind, both endpoints in
     vertices, endpoints distinct. Call
     `Gamio.DSM.triangularize(vertices, pairs)`. For each cyclic group in
     `groups` (already sorted): when any member satisfies
     `Params.in_scope?(member, scope)`, build a finding in group order.
     `members` is the group sorted ascending (the DSM result already
     sorts members); `layering` is `order` filtered to members of the
     group, preserving `order`. Evidence is every kept edge whose
     `"from_unit"` and `"to_unit"` are both in the group (all cycle
     edges, including closing ones), passed to `Finding.new/7`. Build id
     `"coupling.cycles:" <> Enum.join(members, ",")`, title
     `"Dependency cycle"`, subject `Enum.join(members, ", ")`, metrics
     `%{"size" => length(members), "members" => members, "layering" =>
     layering}`, rationale `"These #{length(members)} modules form a
     cycle. Suggested layering (dependencies first): #{Enum.join(layering,
     ", ")}; remove the references from an earlier module to a later
     one."`, severity `"high"` when size >= 5, `"medium"` when size >= 3,
     else `"low"`. Take `limit` cyclic groups and return `{:ok, findings}`.

**Red check:** before Do.3 and Do.4, both test files fail with undefined
modules.
**Validate:** `mix test test/gamio/analysis/coupling_hubs_test.exs test/gamio/analysis/coupling_cycles_test.exs`
**Expect:** exit 0, `0 failures`.
**If it fails:** if hub evidence is missing a duplicate edge line or has
unrelated edges, filter incident edges by the vertex before passing them
to `Finding.new/7`. If a cycle finding's layering differs from members,
filter the DSM `order` list for the group's members instead of re-sorting
the members.

### Step 10 — Compile-time chains and cross-application boundaries

**Covers:** AC5, AC6, AC7

**Files:**
- create `lib/gamio/analysis/coupling_compile_time_chains.ex`
- create `lib/gamio/analysis/boundaries_cross_app.ex`
- create `test/gamio/analysis/coupling_compile_time_chains_test.exs`
- create `test/gamio/analysis/boundaries_cross_app_test.exs`

**Do:**
1. Write the tests first:

```elixir
defmodule Gamio.Analysis.CouplingCompileTimeChainsTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.CouplingCompileTimeChains
  alias Gamio.Test.AnalysisData

  test "ranks modules by transitively affected dependents" do
    assert {:ok, findings} = CouplingCompileTimeChains.run(AnalysisData.sample(), %{})

    assert Enum.map(findings, & &1["subject"]) == ["Shop.Ledger", "Shop.Accounts"]

    assert hd(findings) == %{
             "id" => "coupling.compile_time_chains:Shop.Ledger",
             "severity" => "low",
             "title" => "Wide compile-time dependency",
             "subject" => "Shop.Ledger",
             "metrics" => %{"affected" => 3, "direct" => 1},
             "evidence" => [
               %{"file" => "lib/shop/accounts.ex", "line" => 9},
               %{"file" => "lib/shop/billing.ex", "line" => 7}
             ],
             "rationale" => "Changing Shop.Ledger forces 3 modules to recompile transitively (1 directly)."
           }

    assert Enum.at(findings, 1)["metrics"] == %{"affected" => 2, "direct" => 1}
  end

  test "edge_kinds is intersected with compile-time kinds and scope selects subjects" do
    assert CouplingCompileTimeChains.run(AnalysisData.sample(), %{"edge_kinds" => ["remote_call"]}) ==
             {:ok, []}

    assert {:ok, macro_findings} =
             CouplingCompileTimeChains.run(AnalysisData.sample(), %{"edge_kinds" => ["macro"]})

    assert Enum.map(macro_findings, & &1["subject"]) == ["Shop.Ledger", "Shop.Accounts"]

    assert {:ok, [only]} =
             CouplingCompileTimeChains.run(AnalysisData.sample(), %{"scope" => "Shop.Accounts"})

    assert only["subject"] == "Shop.Accounts"

    assert CouplingCompileTimeChains.run(AnalysisData.sample(), %{"scope" => "Shop.Billing"}) ==
             {:ok, []}
  end

  test "catalog metadata declares the question, parameters and languages" do
    assert CouplingCompileTimeChains.id() == "coupling.compile_time_chains"
    assert CouplingCompileTimeChains.languages() == ["elixir"]
    desc = CouplingCompileTimeChains.describe()
    assert desc["question"] == "Which modules cause wide recompilations?"
    assert Enum.map(desc["parameters"], & &1["name"]) == ["scope", "edge_kinds", "limit"]
    assert Enum.at(desc["parameters"], 1)["description"] =~
             "compile_time is true"
  end
end
```

```elixir
defmodule Gamio.Analysis.BoundariesCrossAppTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.BoundariesCrossApp
  alias Gamio.Test.AnalysisData

  test "flags group edges not allowed by the default rule" do
    assert {:ok, findings} = BoundariesCrossApp.run(AnalysisData.sample(), %{})

    assert findings == [
             %{
               "id" => "boundaries.cross_app:web->shop:dependency",
               "severity" => "high",
               "title" => "Cross-application dependency",
               "subject" => "web -> shop",
               "metrics" => %{
                 "from" => "web",
                 "to" => "shop",
                 "kind" => "dependency",
                 "language" => "elixir"
               },
               "evidence" => [],
               "rationale" =>
                 "Group web depends on shop (dependency), which is neither an external group nor listed in allowed."
             }
           ]
  end

  test "allowed edges and external targets pass, scope filters by from group" do
    assert BoundariesCrossApp.run(AnalysisData.sample(), %{
             "allowed" => %{"web" => ["shop"]}
           }) == {:ok, []}

    assert {:ok, [finding]} =
             BoundariesCrossApp.run(AnalysisData.sample(), %{"scope" => "web"})

    assert finding["subject"] == "web -> shop"

    assert BoundariesCrossApp.run(AnalysisData.sample(), %{"scope" => "shop"}) == {:ok, []}
  end

  test "invalid allowed settings are refused with exact messages" do
    assert BoundariesCrossApp.run(AnalysisData.sample(), %{
             "allowed" => %{"web" => ["bogus"]}
           }) ==
             {:error,
              ~s{Analysis "boundaries.cross_app" parameter "allowed" names unknown group "bogus". Known groups: dep, shop, web.}}

    assert BoundariesCrossApp.run(AnalysisData.sample(), %{"allowed" => []}) ==
             {:error,
              ~s{Analysis "boundaries.cross_app" parameter "allowed" needs an object mapping group names to arrays of group names.}}
  end

  test "catalog metadata declares the question, parameters and languages" do
    assert BoundariesCrossApp.id() == "boundaries.cross_app"
    assert BoundariesCrossApp.languages() == ["*"]
    desc = BoundariesCrossApp.describe()
    assert desc["question"] == "Which group edges break the allowed layering?"
    assert Enum.map(desc["parameters"], & &1["name"]) == ["scope", "allowed", "limit"]
    assert Enum.at(desc["parameters"], 2)["default"] == 100
  end
end
```

2. Run both test files; they fail with undefined modules. That is the
   red check.
3. Create `lib/gamio/analysis/coupling_compile_time_chains.ex` defining
   `Gamio.Analysis.CouplingCompileTimeChains` with
   `@behaviour Gamio.Analysis`, `@moduledoc` and `@impl true` callbacks:
   - `id/0` returns `"coupling.compile_time_chains"`; `languages/0`
     returns `["elixir"]`; `describe/0` returns
     `%{"question" => "Which modules cause wide recompilations?",
     "parameters" => [Params.scope_meta(),
     Params.edge_kinds_meta("Edge kinds to include; default: the declared
     kinds whose compile_time is true; an explicit list is intersected
     with them."), Params.limit_meta(10)]}`.
   - `run/2`: validate keys `["scope", "edge_kinds", "limit"]`; parse
     scope; parse `edge_kinds` against declared names; compute compile
     kinds as the sorted names of `data["edge_kinds"]` records whose
     `"compile_time"` equals `true`; selected kinds are the parsed list
     filtered to compile kinds; parse limit default 10. Vertices are all
     unit names; keep edges whose kind is selected and both endpoints are
     vertices and endpoints differ. Build incoming adjacency from
     `to_unit` to list of `from_unit` (dependents). For every vertex,
     compute the transitive set of dependents by repeatedly following
     incoming edges, starting with the vertex itself; `affected` is that
     set's size and `direct` is `length(incoming[vertex])`. Keep vertices
     with `affected > 1` and `Params.in_scope?(name, scope)`; sort by
     `{-affected, name}`; take `limit`. Evidence is every selected edge
     whose `"from_unit"` and `"to_unit"` are both in the vertex's affected
     set. Build id `"coupling.compile_time_chains:" <> name`, title
     `"Wide compile-time dependency"`, subject `name`, metrics
     `%{"affected" => affected, "direct" => direct}`, rationale
     `"Changing #{name} forces #{affected} modules to recompile
     transitively (#{direct} directly)."`, severity `"high"` when affected
     >= 10, `"medium"` when affected >= 5, else `"low"`. Return
     `{:ok, findings}`.
4. Create `lib/gamio/analysis/boundaries_cross_app.ex` defining
   `Gamio.Analysis.BoundariesCrossApp` with `@behaviour Gamio.Analysis`,
   `@moduledoc` and `@impl true` callbacks:
   - `id/0` returns `"boundaries.cross_app"`; `languages/0` returns
     `["*"]`; `describe/0` returns
     `%{"question" => "Which group edges break the allowed layering?",
     "parameters" => [Params.scope_meta(), Params.allowed_meta(),
     Params.limit_meta(100)]}`.
   - `run/2`: validate keys `["scope", "allowed", "limit"]`; parse scope;
     group names from `data["groups"]`; parse `allowed` with those group
     names; parse limit default 100. External group names are the names of
     groups whose `"external"` equals `true`. Keep group edges whose
     `"from"` is `Params.in_scope?(from, scope)`. An edge is allowed when
     its `"to"` is in external names or when `allowed[from]` is a list
     containing `"to"`. Build findings for the rest: id
     `"boundaries.cross_app:#{from}->#{to}:#{kind}"`, title
     `"Cross-application dependency"`, subject `"#{from} -> #{to}"`,
     metrics `%{"from" => from, "to" => to, "kind" => kind, "language" =>
     language}`, evidence `[]`, rationale `"Group #{from} depends on #{to}
     (#{kind}), which is neither an external group nor listed in
     allowed."`, severity `"high"`. Sort by
     `{from, to, kind, language}`; take `limit`; return `{:ok, findings}`.

**Red check:** before Do.3 and Do.4, both test files fail with undefined
modules.
**Validate:** `mix test test/gamio/analysis/coupling_compile_time_chains_test.exs test/gamio/analysis/boundaries_cross_app_test.exs`
**Expect:** exit 0, `0 failures`.
**If it fails:** if the compile-time test finds `Shop.Accounts` first, the
sort key dropped the negative `-affected` or the scope filter ran before
counting affected; compute the closure over the full graph, then filter
subjects by scope. If a cross-app edge to an external target is flagged,
the external-name check is missing.

### Step 11 — Namespace leak and undocumented-public analyses

**Covers:** AC5, AC6, AC7

**Files:**
- create `lib/gamio/analysis/boundaries_namespace_leaks.ex`
- create `lib/gamio/analysis/hygiene_undocumented_public.ex`
- create `test/gamio/analysis/boundaries_namespace_leaks_test.exs`
- create `test/gamio/analysis/hygiene_undocumented_public_test.exs`

**Do:**
1. Write the tests first:

```elixir
defmodule Gamio.Analysis.BoundariesNamespaceLeaksTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.BoundariesNamespaceLeaks
  alias Gamio.Test.AnalysisData

  test "reports inbound references to internal units from outside the namespace" do
    assert {:ok, findings} = BoundariesNamespaceLeaks.run(AnalysisData.sample(), %{})

    assert findings == [
             %{
               "id" => "boundaries.namespace_leaks:Shop.Accounts.Internal.Cache",
               "severity" => "low",
               "title" => "Namespace leak into internal module",
               "subject" => "Shop.Accounts.Internal.Cache",
               "metrics" => %{"leaks" => 1, "callers" => 1, "namespace" => "Shop.Accounts"},
               "evidence" => [%{"file" => "lib/shop/billing.ex", "line" => 10}],
               "rationale" =>
                 "1 reference(s) from outside Shop.Accounts reach Shop.Accounts.Internal.Cache."
             }
           ]
  end

  test "edge_kinds, scope and internal_segment change the findings" do
    sample = AnalysisData.sample()

    assert BoundariesNamespaceLeaks.run(sample, %{"edge_kinds" => ["macro"]}) == {:ok, []}

    assert {:ok, [_finding]} =
             BoundariesNamespaceLeaks.run(sample, %{"scope" => "Shop.Accounts"})

    assert BoundariesNamespaceLeaks.run(sample, %{"scope" => "Shop.Billing"}) == {:ok, []}

    unit = %{
      "language" => "elixir",
      "name" => "Foo.Secret.Bar",
      "kind" => "module",
      "group" => "shop",
      "file" => "lib/foo/secret/bar.ex",
      "line" => 1,
      "loc" => 5,
      "documented" => true
    }

    edge = %{
      "language" => "elixir",
      "kind" => "remote_call",
      "from_unit" => "Shop.Billing",
      "from_symbol" => nil,
      "to_unit" => "Foo.Secret.Bar",
      "to_symbol" => nil,
      "file" => "lib/shop/billing.ex",
      "line" => 12
    }

    data =
      sample
      |> Map.update!("units", &[unit | &1])
      |> Map.update!("edges", &[edge | &1])

    assert {:ok, [finding]} =
             BoundariesNamespaceLeaks.run(data, %{"internal_segment" => "Secret"})

    assert finding["subject"] == "Foo.Secret.Bar"
    assert finding["metrics"] == %{"leaks" => 1, "callers" => 1, "namespace" => "Foo"}
  end

  test "catalog metadata declares the question, parameters and languages" do
    assert BoundariesNamespaceLeaks.id() == "boundaries.namespace_leaks"
    assert BoundariesNamespaceLeaks.languages() == ["elixir"]
    desc = BoundariesNamespaceLeaks.describe()
    assert desc["question"] == "Where does outside code call into Foo.Internal.*?"
    assert Enum.map(desc["parameters"], & &1["name"]) ==
             ["scope", "edge_kinds", "internal_segment", "limit"]
    assert Enum.at(desc["parameters"], 2)["default"] == "Internal"
    assert Enum.at(desc["parameters"], 3)["default"] == 100
  end
end
```

```elixir
defmodule Gamio.Analysis.HygieneUndocumentedPublicTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.HygieneUndocumentedPublic
  alias Gamio.Test.AnalysisData

  test "lists public symbols missing documentation or a type spec" do
    assert {:ok, findings} = HygieneUndocumentedPublic.run(AnalysisData.sample(), %{})

    assert Enum.map(findings, & &1["subject"]) == [
             "Shop.Accounts.create_user/1",
             "Shop.Accounts.validate/1"
           ]

    assert hd(findings) == %{
             "id" => "hygiene.undocumented_public:Shop.Accounts.create_user/1",
             "severity" => "medium",
             "title" => "Undocumented public function",
             "subject" => "Shop.Accounts.create_user/1",
             "metrics" => %{
               "documented" => false,
               "specced" => false,
               "loc" => 17,
               "complexity" => 12
             },
             "evidence" => [%{"file" => "lib/shop/accounts.ex", "line" => 4}],
             "rationale" => "Public function has neither documentation nor a type spec."
           }

    second = Enum.at(findings, 1)
    assert second["severity"] == "low"
    assert second["rationale"] == "Public function has no type spec."
  end

  test "a nil specced value means the language always has one" do
    sample = AnalysisData.sample()

    symbol = %{
      "language" => "elixir",
      "unit" => "Shop.Accounts",
      "name" => "publish",
      "arity" => 0,
      "kind" => "def",
      "public" => true,
      "file" => "lib/shop/accounts.ex",
      "line_start" => 30,
      "line_end" => 32,
      "loc" => 3,
      "complexity" => nil,
      "documented" => true,
      "specced" => nil
    }

    assert HygieneUndocumentedPublic.run(Map.put(sample, "symbols", [symbol]), %{}) == {:ok, []}

    undocumented = Map.put(symbol, "documented", false)

    assert {:ok, [finding]} =
             HygieneUndocumentedPublic.run(Map.put(sample, "symbols", [undocumented]), %{})

    assert finding["rationale"] == "Public function has no documentation."
    assert finding["metrics"]["specced"] == nil
  end

  test "scope, limit and invalid parameters are enforced" do
    sample = AnalysisData.sample()

    assert {:ok, [_only]} =
             HygieneUndocumentedPublic.run(sample, %{"scope" => "Shop.Accounts"})

    assert HygieneUndocumentedPublic.run(sample, %{"scope" => "Shop.Billing"}) == {:ok, []}

    assert {:ok, [only]} = HygieneUndocumentedPublic.run(sample, %{"limit" => 1})
    assert only["subject"] == "Shop.Accounts.create_user/1"

    assert HygieneUndocumentedPublic.run(sample, %{"nope" => 1}) ==
             {:error,
              ~s{Unknown parameter "nope" for analysis "hygiene.undocumented_public".}}
  end

  test "catalog metadata declares the question, parameters and languages" do
    assert HygieneUndocumentedPublic.id() == "hygiene.undocumented_public"
    assert HygieneUndocumentedPublic.languages() == ["*"]
    desc = HygieneUndocumentedPublic.describe()
    assert desc["question"] == "Which public functions have no documentation or spec?"
    assert Enum.map(desc["parameters"], & &1["name"]) == ["scope", "limit"]
    assert Enum.at(desc["parameters"], 1)["default"] == 100
  end
end
```

2. Run both test files; they fail with undefined modules. That is the
   red check.
3. Create `lib/gamio/analysis/boundaries_namespace_leaks.ex` defining
   `Gamio.Analysis.BoundariesNamespaceLeaks` with `@behaviour
   Gamio.Analysis`, `@moduledoc` and `@impl true` callbacks:
   - `id/0` returns `"boundaries.namespace_leaks"`; `languages/0` returns
     `["elixir"]`; `describe/0` returns
     `%{"question" => "Where does outside code call into Foo.Internal.*?",
     "parameters" => [Params.scope_meta(),
     Params.edge_kinds_meta("Edge kinds to include; default: every kind
     the run declares."), Params.internal_segment_meta(),
     Params.limit_meta(100)]}`.
   - `run/2`: validate keys `["scope", "edge_kinds", "internal_segment",
     "limit"]`; parse scope; parse edge kinds against declared names;
     parse internal segment default `"Internal"`; parse limit default 100.
     For each unit, split its `"name"` on `"."`; find the first segment
     equal to the internal segment at an index greater than 0; an internal
     unit's namespace is the segments before that index joined with `"."`;
     units with an internal segment at index 0 and units without the
     segment are not internal. Keep internal units whose name satisfies
     `Params.in_scope?(name, scope)`. Keep edges whose kind is selected
     and whose `"to_unit"` is an internal unit and whose `"from_unit"` is
     not equal to the prefix or starting with `prefix <> "."`. Group
     leaking edges by target unit. For each target with at least one
     leaking edge: `leaks` is the count of leaking edges, `callers` is the
     number of distinct `"from_unit"` values, evidence is the leaking
     edges' file/line pairs, id
     `"boundaries.namespace_leaks:" <> target`, title
     `"Namespace leak into internal module"`, subject `target`, metrics
     `%{"leaks" => leaks, "callers" => callers, "namespace" => prefix}`,
     rationale `"#{leaks} reference(s) from outside #{prefix} reach
     #{target}."`, severity `"high"` when leaks >= 5, `"medium"` when
     leaks >= 2, else `"low"`. Sort targets by `{-leaks, target}`; take
     `limit`; return `{:ok, findings}`.
4. Create `lib/gamio/analysis/hygiene_undocumented_public.ex` defining
   `Gamio.Analysis.HygieneUndocumentedPublic` with `@behaviour
   Gamio.Analysis`, `@moduledoc` and `@impl true` callbacks:
   - `id/0` returns `"hygiene.undocumented_public"`; `languages/0` returns
     `["*"]`; `describe/0` returns
     `%{"question" => "Which public functions have no documentation or
     spec?", "parameters" => [Params.scope_meta(),
     Params.limit_meta(100)]}`.
   - `run/2`: validate keys `["scope", "limit"]`; parse scope and limit
     default 100. Keep symbols whose `"public"` is `true`, whose `"unit"`
     satisfies `Params.in_scope?(unit, scope)`, and where `"documented"`
     is `false` or `"specced"` is `false`. Sort by
     `{unit, file, line_start, name, arity_or_minus_one, kind}`; take
     `limit`. Build label with the same arity rule as complexity hotspots.
     Rationale: when both `documented` is `false` and `specced` is
     `false`, `"Public function has neither documentation nor a type
     spec."`; when only `documented` is `false`,
     `"Public function has no documentation."`; otherwise
     `"Public function has no type spec."`. Build id
     `"hygiene.undocumented_public:" <> label`, title
     `"Undocumented public function"`, subject label, metrics
     `%{"documented" => documented, "specced" => specced, "loc" => loc,
     "complexity" => complexity}`, evidence
     `[%{"file" => symbol["file"], "line" => symbol["line_start"]}]`,
     severity `"medium"` when `complexity` is an integer greater than or
     equal to 10, otherwise `"low"`. Return `{:ok, findings}`.

**Red check:** before Do.3 and Do.4, both test files fail with undefined
modules.
**Validate:** `mix test test/gamio/analysis/boundaries_namespace_leaks_test.exs test/gamio/analysis/hygiene_undocumented_public_test.exs`
**Expect:** exit 0, `0 failures`.
**If it fails:** if `Foo.Secret.Bar` is not internal, check the segment
search starts after index 0 and uses the parsed `internal_segment` rather
than the literal `"Internal"`. If a `specced` nil symbol appears in
findings, the filter tested `specced != true` instead of `specced == false`.

### Step 12 — Dead-candidate analysis

**Covers:** AC5, AC6, AC7

**Files:**
- create `lib/gamio/analysis/hygiene_dead_candidates.ex`
- create `test/gamio/analysis/hygiene_dead_candidates_test.exs`

**Do:**
1. Write the test file first:

```elixir
defmodule Gamio.Analysis.HygieneDeadCandidatesTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.HygieneDeadCandidates
  alias Gamio.Test.AnalysisData

  test "lists public symbols with no inbound reference from another unit" do
    assert {:ok, findings} = HygieneDeadCandidates.run(AnalysisData.sample(), %{})

    assert Enum.map(findings, & &1["subject"]) == [
             "Shop.Accounts.validate/1",
             "Shop.Billing.unused/0"
           ]

    assert hd(findings) == %{
             "id" => "hygiene.dead_candidates:Shop.Accounts.validate/1",
             "severity" => "low",
             "title" => "Public function with no inbound reference",
             "subject" => "Shop.Accounts.validate/1",
             "metrics" => %{"loc" => 4, "complexity" => 3},
             "evidence" => [%{"file" => "lib/shop/accounts.ex", "line" => 22}],
             "rationale" => "No recorded edge targets this public symbol from another unit."
           }
  end

  test "same-unit references are ignored and edge_kinds filters inbound references" do
    sample = AnalysisData.sample()

    macro_ref = %{
      "language" => "elixir",
      "kind" => "macro",
      "from_unit" => "Shop.Billing",
      "from_symbol" => nil,
      "to_unit" => "Shop.Accounts",
      "to_symbol" => %{"name" => "validate", "arity" => 1},
      "file" => "lib/shop/billing.ex",
      "line" => 20
    }

    self_ref = %{
      "language" => "elixir",
      "kind" => "remote_call",
      "from_unit" => "Shop.Accounts",
      "from_symbol" => nil,
      "to_unit" => "Shop.Accounts",
      "to_symbol" => %{"name" => "validate", "arity" => 1},
      "file" => "lib/shop/accounts.ex",
      "line" => 30
    }

    data_with_refs = Map.update!(sample, "edges", &[macro_ref, self_ref | &1])

    assert {:ok, [only]} = HygieneDeadCandidates.run(data_with_refs, %{})
    assert only["subject"] == "Shop.Billing.unused/0"

    assert {:ok, findings} =
             HygieneDeadCandidates.run(data_with_refs, %{"edge_kinds" => ["remote_call"]})

    assert Enum.map(findings, & &1["subject"]) == [
             "Shop.Accounts.validate/1",
             "Shop.Billing.unused/0"
           ]
  end

  test "scope and public flag filter the subjects and invalid parameters fail" do
    sample = AnalysisData.sample()

    assert {:ok, [only]} =
             HygieneDeadCandidates.run(sample, %{"scope" => "Shop.Accounts"})

    assert only["subject"] == "Shop.Accounts.validate/1"

    symbols =
      for symbol <- sample["symbols"] do
        Map.put(symbol, "public", false)
      end

    assert HygieneDeadCandidates.run(Map.put(sample, "symbols", symbols), %{}) == {:ok, []}

    assert HygieneDeadCandidates.run(sample, %{"edge_kinds" => ["bogus"]}) ==
             {:error,
              ~s{Unknown edge kind "bogus" for analysis "hygiene.dead_candidates". Declared edge kinds: macro, remote_call.}}
  end

  test "catalog metadata declares the question, parameters and languages" do
    assert HygieneDeadCandidates.id() == "hygiene.dead_candidates"
    assert HygieneDeadCandidates.languages() == ["*"]
    desc = HygieneDeadCandidates.describe()
    assert desc["question"] == "Which public functions have no inbound reference?"
    assert Enum.map(desc["parameters"], & &1["name"]) == ["scope", "edge_kinds", "limit"]
    assert Enum.at(desc["parameters"], 2)["default"] == 100
  end
end
```

2. Run the test file; it fails with an undefined module. That is the red
   check.
3. Create `lib/gamio/analysis/hygiene_dead_candidates.ex` defining
   `Gamio.Analysis.HygieneDeadCandidates` with `@behaviour Gamio.Analysis`,
   `@moduledoc` and `@impl true` callbacks:
   - `id/0` returns `"hygiene.dead_candidates"`; `languages/0` returns
     `["*"]`; `describe/0` returns
     `%{"question" => "Which public functions have no inbound reference?",
     "parameters" => [Params.scope_meta(),
     Params.edge_kinds_meta("Edge kinds to include; default: every kind
     the run declares."), Params.limit_meta(100)]}`.
   - `run/2`: validate keys `["scope", "edge_kinds", "limit"]`; parse
     scope; parse edge kinds against declared names; parse limit default
     100. Build the referenced-symbol set from selected edges whose
     `"from_unit"` differs from `"to_unit"` and whose `"to_symbol"` is a
     map: each entry is `{edge["to_unit"], to_symbol["name"],
     to_symbol["arity"]}`. Keep public symbols
     (`symbol["public"] == true`) whose `"unit"` satisfies
     `Params.in_scope?(unit, scope)` and whose
     `{unit, name, arity}` is not in the referenced set. Sort by
     `{unit, file, line_start, name, arity_or_minus_one, kind}`; take
     `limit`. Build label with the same arity rule as complexity hotspots;
     id `"hygiene.dead_candidates:" <> label`; severity `"low"`; title
     `"Public function with no inbound reference"`; subject label;
     metrics `%{"loc" => loc, "complexity" => complexity}`; evidence
     `[%{"file" => symbol["file"], "line" => symbol["line_start"]}]`;
     rationale `"No recorded edge targets this public symbol from another
     unit."`. Return `{:ok, findings}`.

**Red check:** before Do.3, the test file fails with an undefined module.
**Validate:** `mix test test/gamio/analysis/hygiene_dead_candidates_test.exs`
**Expect:** exit 0, `0 failures`.
**If it fails:** if `validate/1` disappears from dead candidates when the
self-reference is added, the `from_unit != to_unit` condition is missing.
If the `edge_kinds` filter does not change the result, the referenced set
was built from all edges instead of the selected edges.

### Step 13 — Populate the analysis catalog and update describe

**Covers:** AC9

**Files:**
- edit `lib/gamio/analysis/catalog.ex`
- edit `test/gamio/analysis/catalog_test.exs` — replace the feature-003 placeholder test
- edit `test/gamio/commands/describe_test.exs` — replace the empty-catalog assertions
- edit `test/golden/describe.json` — replace the `"analyses": []` array

**Do:**
1. Replace the entire contents of `test/gamio/analysis/catalog_test.exs`
   with:

```elixir
defmodule Gamio.Analysis.CatalogTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.Catalog
  alias Gamio.Test.AnalysisData

  @all_ids [
    "boundaries.cross_app",
    "boundaries.namespace_leaks",
    "complexity.hotspots",
    "coupling.compile_time_chains",
    "coupling.cycles",
    "coupling.hubs",
    "hygiene.dead_candidates",
    "hygiene.undocumented_public",
    "size.largest_modules"
  ]

  @universal_ids [
    "boundaries.cross_app",
    "complexity.hotspots",
    "coupling.cycles",
    "coupling.hubs",
    "hygiene.dead_candidates",
    "hygiene.undocumented_public",
    "size.largest_modules"
  ]

  @finding_keys [
    "evidence",
    "id",
    "metrics",
    "rationale",
    "severity",
    "subject",
    "title"
  ]

  test "list/1 returns the nine analyses for elixir sorted by id" do
    entries = Catalog.list(["elixir"])
    assert Enum.map(entries, & &1["id"]) == @all_ids

    for entry <- entries do
      assert Enum.sort(Map.keys(entry)) == ["id", "languages", "parameters", "question"]
      assert is_binary(entry["question"])
      assert is_list(entry["parameters"])
      assert is_list(entry["languages"])
    end

    cycles = Enum.find(entries, &(&1["id"] == "coupling.cycles"))
    assert cycles["question"] == "Which modules form cycles, and what layering avoids them?"
    assert Enum.map(cycles["parameters"], & &1["name"]) == ["scope", "edge_kinds", "limit"]
    assert cycles["languages"] == ["*"]
  end

  test "list/1 keeps only universal analyses for a language without elixir" do
    assert Enum.map(Catalog.list(["go"]), & &1["id"]) == @universal_ids
    assert Enum.map(Catalog.list([]), & &1["id"]) == @universal_ids
    assert Enum.map(Catalog.list(["go", "elixir"]), & &1["id"]) == @all_ids
  end

  test "fetch/1 finds an analysis by id and returns an error tuple for an unknown id" do
    assert {:ok, module} = Catalog.fetch("coupling.cycles")
    assert module.id() == "coupling.cycles"
    assert module.languages() == ["*"]
    assert Catalog.fetch("nope") == :error
  end

  test "each analysis returns findings with the seven required fields on the sample" do
    sample = AnalysisData.sample()

    for entry <- Catalog.list(["elixir"]) do
      {:ok, module} = Catalog.fetch(entry["id"])
      assert {:ok, findings} = module.run(sample, %{})
      assert findings != []

      for finding <- findings do
        assert Enum.sort(Map.keys(finding)) == @finding_keys
        assert finding["severity"] in ["low", "medium", "high"]
        assert is_binary(finding["id"])
        assert is_binary(finding["title"])
        assert is_binary(finding["subject"])
        assert is_map(finding["metrics"])
        assert is_list(finding["evidence"])
        assert is_binary(finding["rationale"])
      end
    end
  end

  test "each analysis returns identical findings when run twice on the sample" do
    sample = AnalysisData.sample()

    for entry <- Catalog.list(["elixir"]) do
      {:ok, module} = Catalog.fetch(entry["id"])
      assert module.run(sample, %{}) == module.run(sample, %{})
    end
  end
end
```

2. In `test/gamio/commands/describe_test.exs`:
   - rename the test `"plain describe lists every table, the run's edge kinds
     and an empty analyses list"` to
     `"plain describe lists every table, the run's edge kinds and the analysis catalog"`;
   - replace `assert data["analyses"] == []` with:

```elixir
    assert Enum.map(data["analyses"], & &1["id"]) == [
             "boundaries.cross_app",
             "boundaries.namespace_leaks",
             "complexity.hotspots",
             "coupling.compile_time_chains",
             "coupling.cycles",
             "coupling.hubs",
             "hygiene.dead_candidates",
             "hygiene.undocumented_public",
             "size.largest_modules"
           ]

    assert Enum.all?(data["analyses"], fn entry ->
             is_binary(entry["question"]) and is_list(entry["parameters"]) and
               is_list(entry["languages"])
           end)
```

   - in `"describe --topic returns one section or one table"`, replace
     `assert analyses["analyses"] == []` with
     `assert length(analyses["analyses"]) == 9`.
   - change nothing else in that file.
3. In `test/golden/describe.json`, replace the line
   `    "analyses": []` with the following JSON array assigned to the
   `"analyses"` key (keep the key and the surrounding JSON valid; the
   comparison is after decoding, so formatting of this array does not
   matter):

```json
    "analyses": [
      {
        "id": "boundaries.cross_app",
        "question": "Which group edges break the allowed layering?",
        "languages": ["*"],
        "parameters": [
          {"name": "scope", "type": "string", "required": false, "default": null, "description": "Restrict the analysis to names equal to this value or starting with it followed by a dot."},
          {"name": "allowed", "type": "object of arrays of strings", "required": false, "default": {}, "description": "Allowed group-to-group edges as {from: [to, ...]}; edges into external groups are always allowed."},
          {"name": "limit", "type": "integer", "required": false, "default": 100, "description": "Maximum number of findings to return (1 to 1000)."}
        ]
      },
      {
        "id": "boundaries.namespace_leaks",
        "question": "Where does outside code call into Foo.Internal.*?",
        "languages": ["elixir"],
        "parameters": [
          {"name": "scope", "type": "string", "required": false, "default": null, "description": "Restrict the analysis to names equal to this value or starting with it followed by a dot."},
          {"name": "edge_kinds", "type": "array of strings", "required": false, "default": null, "description": "Edge kinds to include; default: every kind the run declares."},
          {"name": "internal_segment", "type": "string", "required": false, "default": "Internal", "description": "Namespace segment that marks internal units."},
          {"name": "limit", "type": "integer", "required": false, "default": 100, "description": "Maximum number of findings to return (1 to 1000)."}
        ]
      },
      {
        "id": "complexity.hotspots",
        "question": "Which functions are the most complex?",
        "languages": ["*"],
        "parameters": [
          {"name": "scope", "type": "string", "required": false, "default": null, "description": "Restrict the analysis to names equal to this value or starting with it followed by a dot."},
          {"name": "limit", "type": "integer", "required": false, "default": 10, "description": "Maximum number of findings to return (1 to 1000)."}
        ]
      },
      {
        "id": "coupling.compile_time_chains",
        "question": "Which modules cause wide recompilations?",
        "languages": ["elixir"],
        "parameters": [
          {"name": "scope", "type": "string", "required": false, "default": null, "description": "Restrict the analysis to names equal to this value or starting with it followed by a dot."},
          {"name": "edge_kinds", "type": "array of strings", "required": false, "default": null, "description": "Edge kinds to include; default: the declared kinds whose compile_time is true; an explicit list is intersected with them."},
          {"name": "limit", "type": "integer", "required": false, "default": 10, "description": "Maximum number of findings to return (1 to 1000)."}
        ]
      },
      {
        "id": "coupling.cycles",
        "question": "Which modules form cycles, and what layering avoids them?",
        "languages": ["*"],
        "parameters": [
          {"name": "scope", "type": "string", "required": false, "default": null, "description": "Restrict the analysis to names equal to this value or starting with it followed by a dot."},
          {"name": "edge_kinds", "type": "array of strings", "required": false, "default": null, "description": "Edge kinds to include; default: every kind the run declares."},
          {"name": "limit", "type": "integer", "required": false, "default": 100, "description": "Maximum number of findings to return (1 to 1000)."}
        ]
      },
      {
        "id": "coupling.hubs",
        "question": "Which modules have the highest in and out degree?",
        "languages": ["*"],
        "parameters": [
          {"name": "scope", "type": "string", "required": false, "default": null, "description": "Restrict the analysis to names equal to this value or starting with it followed by a dot."},
          {"name": "edge_kinds", "type": "array of strings", "required": false, "default": null, "description": "Edge kinds to include; default: every kind the run declares."},
          {"name": "limit", "type": "integer", "required": false, "default": 10, "description": "Maximum number of findings to return (1 to 1000)."}
        ]
      },
      {
        "id": "hygiene.dead_candidates",
        "question": "Which public functions have no inbound reference?",
        "languages": ["*"],
        "parameters": [
          {"name": "scope", "type": "string", "required": false, "default": null, "description": "Restrict the analysis to names equal to this value or starting with it followed by a dot."},
          {"name": "edge_kinds", "type": "array of strings", "required": false, "default": null, "description": "Edge kinds to include; default: every kind the run declares."},
          {"name": "limit", "type": "integer", "required": false, "default": 100, "description": "Maximum number of findings to return (1 to 1000)."}
        ]
      },
      {
        "id": "hygiene.undocumented_public",
        "question": "Which public functions have no documentation or spec?",
        "languages": ["*"],
        "parameters": [
          {"name": "scope", "type": "string", "required": false, "default": null, "description": "Restrict the analysis to names equal to this value or starting with it followed by a dot."},
          {"name": "limit", "type": "integer", "required": false, "default": 100, "description": "Maximum number of findings to return (1 to 1000)."}
        ]
      },
      {
        "id": "size.largest_modules",
        "question": "Where is the bulk of the code?",
        "languages": ["*"],
        "parameters": [
          {"name": "scope", "type": "string", "required": false, "default": null, "description": "Restrict the analysis to names equal to this value or starting with it followed by a dot."},
          {"name": "limit", "type": "integer", "required": false, "default": 10, "description": "Maximum number of findings to return (1 to 1000)."}
        ]
      }
    ]
```

4. Edit `lib/gamio/analysis/catalog.ex` to alias the nine analysis
   modules under `Gamio.Analysis.*` in this fixed order:
   `BoundariesCrossApp`, `BoundariesNamespaceLeaks`, `ComplexityHotspots`,
   `CouplingCompileTimeChains`, `CouplingCycles`, `CouplingHubs`,
   `HygieneDeadCandidates`, `HygieneUndocumentedPublic`,
   `SizeLargestModules`. Store them in a module attribute `@analyses` in
   that order. Public functions, each with `@doc` and `@spec`:
   - `list(languages)` (`[String.t()]`) returns a list of entry maps sorted
     by `"id"`. A module is included when `"*" in module.languages()` or
     `Enum.any?(module.languages(), fn language -> language in languages
     end)`. An entry is
     `%{"id" => module.id(), "question" => module.describe()["question"],
     "parameters" => module.describe()["parameters"], "languages" =>
     module.languages()}`. Call `module.describe/0` once per module.
   - `fetch(id)` (`String.t()`) returns `{:ok, module}` for the first
     module in `@analyses` whose `module.id() == id`, otherwise `:error`.

**Red check:** before Do.4, the updated catalog tests and describe tests
fail because the catalog is still empty and the analysis modules are not
referenced.
**Validate:** `mix test test/gamio/analysis/catalog_test.exs test/gamio/commands/describe_test.exs`
**Expect:** exit 0, `0 failures`.
**If it fails:** a golden mismatch in one analysis entry means a
description or parameter order differs from Step 6's metadata helpers or
the step's module `describe/0`; compare the decoded diff and fix the
module/source, not the golden. If `Catalog.list(["go"])` includes an
elixir-only analysis, its `languages/0` must return `["elixir"]`.

### Step 14 — Store analysis-data snapshot callback

**Covers:** AC1, AC2, AC3, AC5, AC6, AC10 (data source), read-only store rule

**Files:**
- edit `lib/gamio/ports/fact_store.ex` — add the `analysis_data/2` callback
- edit `lib/gamio/store/sqlite.ex` — implement `analysis_data/2`
- edit `lib/gamio/store/sqlite/reader.ex` — add `analysis_data/2`
- edit `test/gamio/store/sqlite/reader_test.exs` — add the tests

**Do:**
1. Write the tests first by appending to `ReaderTest` (add
   `alias Gamio.Test.Sandbox` to the alias list if it is not already
   present):

```elixir
  test "analysis_data returns the run's sorted snapshot with decoded booleans and symbols" do
    {_dir, db_path} = fresh_db()
    Exploration.seed(db_path)

    assert {:ok, data} = Reader.analysis_data(db_path, 1)
    assert data["languages"] == ["elixir"]
    assert length(data["edge_kinds"]) == 2
    assert length(data["groups"]) == 2
    assert length(data["group_edges"]) == 1
    assert length(data["units"]) == 4
    assert length(data["symbols"]) == 6
    assert length(data["edges"]) == 5

    assert Enum.find(data["edge_kinds"], &(&1["name"] == "import")) == %{
             "language" => "elixir",
             "name" => "import",
             "compile_time" => true,
             "meaning" => "an imported module"
           }

    assert Enum.find(data["groups"], &(&1["name"] == "dep"))["external"] == true
    assert Enum.find(data["groups"], &(&1["name"] == "shop"))["external"] == false

    accounts = Enum.find(data["units"], &(&1["name"] == "Shop.Accounts"))
    assert accounts["documented"] == true
    assert accounts["loc"] == 20
    assert accounts["file"] == "lib/shop/accounts.ex"
    assert accounts["group"] == "shop"
    assert accounts["kind"] == "module"

    create = Enum.find(data["symbols"], &(&1["name"] == "create_user"))
    assert create["unit"] == "Shop.Accounts"
    assert create["public"] == true
    assert create["specced"] == false
    assert create["documented"] == true
    assert create["complexity"] == 3
    assert create["arity"] == 1
    assert create["line_start"] == 4
    assert create["line_end"] == 9

    validate = Enum.find(data["symbols"], &(&1["name"] == "validate"))
    assert validate["public"] == false
    assert validate["specced"] == nil

    edge =
      Enum.find(data["edges"], fn edge ->
        edge["kind"] == "remote_call" and edge["from_unit"] == "Shop.Accounts"
      end)

    assert edge["to_unit"] == "Shop.Billing"
    assert edge["from_symbol"] == %{"name" => "create_user", "arity" => 1}
    assert edge["to_symbol"] == %{"name" => "charge", "arity" => 2}
    assert edge["file"] == "lib/shop/accounts.ex"
    assert edge["line"] == 7

    assert {:ok, ^data} = Reader.analysis_data(db_path, 1)
  end

  test "analysis_data returns the missing-store error" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    missing = Path.join(dir, "missing.db")

    assert Reader.analysis_data(missing, 1) ==
             {:error, "No store at #{missing}. Run gamio collect first."}
  end
```

2. Run `mix test test/gamio/store/sqlite/reader_test.exs`; the new tests
   fail with `undef` for `Reader.analysis_data/2`. That is the red check.
3. In `lib/gamio/ports/fact_store.ex`, add:

```elixir
  @callback analysis_data(Gamio.Context.t(), pos_integer()) ::
              {:ok, %{String.t() => term()}} | {:error, String.t()}
```

4. In `lib/gamio/store/sqlite.ex`, add the
   `@impl true` implementation:

```elixir
  @impl true
  @spec analysis_data(Gamio.Context.t(), pos_integer()) ::
          {:ok, %{String.t() => term()}} | {:error, String.t()}
  def analysis_data(ctx, run_id) do
    Reader.analysis_data(ctx.db_path, run_id)
  end
```

5. In `lib/gamio/store/sqlite/reader.ex`, add
   `@spec analysis_data(String.t(), pos_integer()) :: {:ok, %{String.t() =>
   term()}} | {:error, String.t()}` and `@doc` describing the read-only run
   snapshot. Numbered behaviour:
   1. Open with `SQLite.open_readonly(db_path)` and close `conn` with
      `Exqlite.Sqlite3.close/1` after all queries on both success and
      query-error paths.
   2. Run these exact queries with `query(conn, sql, [run_id])` (the
      existing private helper), in this order, and map the rows:
      - `SELECT language FROM run_sources WHERE run_id = ? ORDER BY language`
        → `"languages"`: `Enum.map(rows, fn [language] -> language end)`.
      - `SELECT language, name, kind, group_name, file, line, loc, documented FROM units WHERE run_id = ? ORDER BY language, name`
        → `"units"`: maps with string keys `"language"`, `"name"`, `"kind"`,
        `"group"` (from `group_name`), `"file"`, `"line"`, `"loc"`, and
        `"documented"` as `documented == 1`.
      - `SELECT language, unit_name, name, arity, kind, public, file, line_start, line_end, loc, complexity, documented, specced FROM symbols WHERE run_id = ? ORDER BY language, unit_name, name, arity, kind`
        → `"symbols"`: maps with `"language"`, `"unit"` (from `unit_name`),
        `"name"`, `"arity"`, `"kind"`, `"public"` as `public == 1`,
        `"file"`, `"line_start"`, `"line_end"`, `"loc"`, `"complexity"`,
        `"documented"` as `documented == 1`, and `"specced"` as `1 ->
        true`, `0 -> false`, `nil -> nil`.
      - `SELECT language, kind, from_unit, from_symbol_name, from_symbol_arity, to_unit, to_symbol_name, to_symbol_arity, file, line FROM edges WHERE run_id = ? ORDER BY language, kind, from_unit, from_symbol_name, from_symbol_arity, to_unit, to_symbol_name, to_symbol_arity, file, line`
        → `"edges"`: maps with `"language"`, `"kind"`, `"from_unit"`,
        `"from_symbol"` (`nil` when the name is `nil`, else
        `%{"name" => name, "arity" => arity}`), `"to_unit"`,
        `"to_symbol"` by the same rule, `"file"`, `"line"`.
      - `SELECT language, name, compile_time, meaning FROM edge_kinds WHERE run_id = ? ORDER BY language, name`
        → `"edge_kinds"`: maps with `"language"`, `"name"`,
        `"compile_time"` as `compile_time == 1`, `"meaning"`.
      - `SELECT language, name, kind, path, external FROM groups WHERE run_id = ? ORDER BY language, name`
        → `"groups"`: maps with `"language"`, `"name"`, `"kind"`,
        `"path"`, `"external"` as `external == 1`.
      - `SELECT language, from_group, to_group, kind FROM group_edges WHERE run_id = ? ORDER BY language, from_group, to_group, kind`
        → `"group_edges"`: maps with `"language"`, `"from"` (from
        `from_group`), `"to"` (from `to_group`), `"kind"`.
   3. Return `{:ok, %{"languages" => ..., "units" => ..., "symbols" =>
      ..., "edges" => ..., "edge_kinds" => ..., "groups" =>
      ..., "group_edges" => ...}}` when every query succeeds. When any
      query returns `{:error, reason}` close the connection and return
      `{:error, "The query failed: #{format(reason)}."}` where
      `format(reason)` is the binary reason as-is or `inspect(reason)` for
      other terms.

**Red check:** before Do.3–Do.5, the new reader tests fail with `undef`.
**Validate:** `mix test test/gamio/store/sqlite/reader_test.exs`
**Expect:** exit 0, `0 failures`.
**If it fails:** a `%{"arity" => nil}` mismatch on `from_symbol` means the
nil-name rule built a map instead of returning `nil`; a false `"specced"`
for `nil` means the three-case mapping collapsed `nil` into `false`.
Check the exact `ORDER BY` clauses if the second `analysis_data/2` call is
unequal to the first.

### Step 15 — The analyze command, Go fixture and coupling-cycles golden

**Covers:** AC1, AC2, AC3, AC4, AC5, AC6, AC9 (output), AC10

**Files:**
- create `lib/gamio/commands/analyze.ex`
- edit `lib/gamio/api.ex` — alias, dispatch clause and moduledoc command list
- create `test/gamio/commands/analyze_test.exs`
- create `test/fixtures/facts/go_v1.jsonl`
- create `test/golden/analyze_coupling_cycles.json`

**Do:**
1. Write the test file and fixtures first. Create
   `test/fixtures/facts/go_v1.jsonl` with these four lines:

```jsonl
{"record":"header","schema_version":1,"language":"go","extractor":"gamio-extract-go","extractor_version":"0.1.0","toolchain":{"go":"1.23"},"root":"/tmp/gamio-go-root","created_at":"2026-12-21T10:00:00Z"}
{"record":"phase","name":"source","status":"ok","message":null,"counts":{"group":1,"unit":1}}
{"record":"group","name":"example.com/shop","kind":"go_module","path":".","external":false}
{"record":"unit","name":"example.com/shop/cart","kind":"package","group":"example.com/shop","file":null,"line":null,"loc":10,"documented":true,"attributes":{}}
```

2. Create `test/golden/analyze_coupling_cycles.json` with exactly this
   content:

```json
{
  "ok": true,
  "data": {
    "run_id": 1,
    "analysis": "coupling.cycles",
    "findings": [
      {
        "id": "coupling.cycles:SampleA,SampleB",
        "severity": "low",
        "title": "Dependency cycle",
        "subject": "SampleA, SampleB",
        "metrics": {
          "size": 2,
          "members": ["SampleA", "SampleB"],
          "layering": ["SampleA", "SampleB"]
        },
        "evidence": [
          {"file": "apps/sample_a/lib/sample_a.ex", "line": 5},
          {"file": "apps/sample_b/lib/sample_b.ex", "line": 5}
        ],
        "rationale": "These 2 modules form a cycle. Suggested layering (dependencies first): SampleA, SampleB; remove the references from an earlier module to a later one."
      }
    ]
  }
}
```

3. Create `test/gamio/commands/analyze_test.exs` with exactly these tests:

```elixir
defmodule Gamio.Commands.AnalyzeTest do
  use ExUnit.Case

  alias Gamio.Interface.CLI
  alias Gamio.Store.SQLite.Writer
  alias Gamio.Test.{ElixirProject, Exploration, Sandbox}

  defp seed do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "facts.db")
    :ok = Exploration.seed(db)
    {dir, db}
  end

  defp call(db, dir, args, extra \\ %{}) do
    Gamio.API.run("analyze", args, Map.merge(%{"cwd" => dir, "db" => db}, extra))
  end

  defp snapshot(db, dir), do: {File.read!(db), dir |> File.ls!() |> Enum.sort()}

  defp seed_go(db) do
    lines = File.read!("test/fixtures/facts/go_v1.jsonl") |> String.split("\n")
    {:ok, file} = Gamio.Facts.parse(lines)

    {:ok, %{run_id: 1}} =
      Writer.write_run(
        db,
        %{
          root: "/tmp/gamio-go-root",
          git_sha: "abc123",
          started_at: "2026-12-21T10:00:00Z",
          finished_at: "2026-12-21T10:00:01Z"
        },
        [file]
      )

    :ok
  end

  test "collect then analyze coupling.cycles succeeds on a generated app and an umbrella without Gamio" do
    for kind <- [:single, :umbrella] do
      root = Sandbox.tmp_dir()
      on_exit(fn -> File.rm_rf!(root) end)

      case kind do
        :single -> ElixirProject.single_project(root)
        :umbrella -> ElixirProject.umbrella_project(root)
      end

      ElixirProject.track(root)
      refute File.read!(Path.join(root, "mix.exs")) =~ "gamio"
      db = Path.join(root, ".gamio/facts.db")

      {collect_json, collect_status} = CLI.run(["collect", "--root", root, "--db", db])
      assert collect_status == 0

      assert %{"ok" => true, "data" => %{"run_id" => 1}} = Jason.decode!(collect_json)

      {json, status} = CLI.run(["analyze", "coupling.cycles", "--format", "json", "--db", db])

      assert status == 0

      assert %{
               "ok" => true,
               "data" => %{
                 "run_id" => 1,
                 "analysis" => "coupling.cycles",
                 "findings" => findings
               }
             } = Jason.decode!(json)

      assert is_list(findings)
    end
  end

  test "umbrella fixture coupling.cycles matches the golden file" do
    root = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(root) end)
    ElixirProject.umbrella_project(root)
    ElixirProject.track(root)
    db = Path.join(root, ".gamio/facts.db")
    assert {:ok, _collect} = Gamio.API.run("collect", [], %{"cwd" => root})

    {json, status} =
      CLI.run(["analyze", "coupling.cycles", "--format", "json", "--db", db, "--run", "1"])

    assert status == 0
    assert Jason.decode!(json) == Exploration.golden("analyze_coupling_cycles")
  end

  test "coupling.cycles returns cycle findings with evidence on the exploration store" do
    {dir, db} = seed()
    assert {:ok, %{data: data, warnings: []}} = call(db, dir, ["coupling.cycles"], %{"run" => "1"})
    assert data["run_id"] == 1
    assert data["analysis"] == "coupling.cycles"

    assert data["findings"] == [
             %{
               "id" => "coupling.cycles:Shop.Accounts,Shop.Billing,Shop.Inventory",
               "severity" => "medium",
               "title" => "Dependency cycle",
               "subject" => "Shop.Accounts, Shop.Billing, Shop.Inventory",
               "metrics" => %{
                 "size" => 3,
                 "members" => ["Shop.Accounts", "Shop.Billing", "Shop.Inventory"],
                 "layering" => ["Shop.Accounts", "Shop.Billing", "Shop.Inventory"]
               },
               "evidence" => [
                 %{"file" => "lib/shop/accounts.ex", "line" => 7},
                 %{"file" => "lib/shop/billing.ex", "line" => 1},
                 %{"file" => "lib/shop/billing.ex", "line" => 6},
                 %{"file" => "lib/shop/inventory.ex", "line" => 5}
               ],
               "rationale" =>
                 "These 3 modules form a cycle. Suggested layering (dependencies first): Shop.Accounts, Shop.Billing, Shop.Inventory; remove the references from an earlier module to a later one."
             }
           ]
  end

  test "an unknown analysis id names the id and the valid analyses" do
    {dir, db} = seed()

    assert call(db, dir, ["nope"]) ==
             {:error,
              ~s{Unknown analysis "nope". Valid analyses: boundaries.cross_app, boundaries.namespace_leaks, complexity.hotspots, coupling.compile_time_chains, coupling.cycles, coupling.hubs, hygiene.dead_candidates, hygiene.undocumented_public, size.largest_modules.}}
  end

  test "success answers contain only run_id, analysis and findings with the seven fields" do
    {dir, db} = seed()
    assert {:ok, %{data: data, warnings: []}} = call(db, dir, ["size.largest_modules"], %{"run" => "1"})
    assert Enum.sort(Map.keys(data)) == ["analysis", "findings", "run_id"]
    assert data["findings"] != []

    for finding <- data["findings"] do
      assert Enum.sort(Map.keys(finding)) ==
               ["evidence", "id", "metrics", "rationale", "severity", "subject", "title"]
    end
  end

  test "input errors name the offending option, parameter, format or group" do
    {dir, db} = seed()

    assert call(db, dir, []) ==
             {:error, ~s{Command "analyze" takes one argument: the analysis id.}}

    assert call(db, dir, ["a", "b"]) ==
             {:error, ~s{Command "analyze" takes one argument: the analysis id.}}

    assert call(db, dir, ["coupling.cycles"], %{"format" => "md"}) ==
             {:error, "Option --format expects json."}

    assert call(db, dir, ["coupling.cycles"], %{"params" => "{bad"}) ==
             {:error, "Option --params needs a JSON object."}

    assert call(db, dir, ["coupling.cycles"], %{"params" => "[]"}) ==
             {:error, "Option --params needs a JSON object."}

    assert call(db, dir, ["size.largest_modules"], %{"params" => ~s({"nope":1})}) ==
             {:error, ~s{Unknown parameter "nope" for analysis "size.largest_modules".}}

    assert call(db, dir, ["size.largest_modules"], %{"params" => ~s({"limit":0})}) ==
             {:error,
              ~s{Analysis "size.largest_modules" parameter "limit" needs a positive integer no larger than 1000.}}

    assert call(db, dir, ["boundaries.cross_app"], %{"params" => ~s({"allowed":{"bogus":[]}})}) ==
             {:error,
              ~s{Analysis "boundaries.cross_app" parameter "allowed" names unknown group "bogus". Known groups: dep, shop.}}

    assert call(db, dir, ["size.largest_modules"], %{"bogus" => "1"}) ==
             {:error, ~s{Unknown option --bogus for command "analyze".}}
  end

  test "a language-specific analysis fails on a run of another language naming its languages" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "go.db")
    :ok = seed_go(db)

    assert call(db, dir, ["coupling.compile_time_chains"], %{"run" => "1"}) ==
             {:error,
              ~s{Analysis "coupling.compile_time_chains" supports languages: elixir; the run has languages: go.}}

    assert call(db, dir, ["boundaries.namespace_leaks"], %{"run" => "1"}) ==
             {:error,
              ~s{Analysis "boundaries.namespace_leaks" supports languages: elixir; the run has languages: go.}}

    assert {:ok, %{data: cycles}} = call(db, dir, ["coupling.cycles"], %{"run" => "1"})
    assert cycles["findings"] == []

    assert {:ok, %{data: size}} = call(db, dir, ["size.largest_modules"], %{"run" => "1"})
    assert Enum.map(size["findings"], & &1["subject"]) == ["example.com/shop/cart"]
  end

  test "analyze reads the newest run, honors --run and reports run errors" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "facts.db")
    :ok = Exploration.seed(db)
    :ok = Exploration.seed_minimal(db)

    assert {:ok, %{data: newest}} = call(db, dir, ["size.largest_modules"])
    assert newest["run_id"] == 2
    assert Enum.map(newest["findings"], & &1["subject"]) == ["Solo.Mod"]

    assert {:ok, %{data: older}} =
             call(db, dir, ["size.largest_modules"], %{"run" => "1"})

    assert older["run_id"] == 1

    assert call(db, dir, ["size.largest_modules"], %{"run" => "9"}) ==
             {:error, "The store at #{db} has no run 9. Run gamio runs to list them."}

    empty = Path.join(dir, "empty.db")
    File.touch!(empty)

    assert call(empty, dir, ["size.largest_modules"]) ==
             {:error, "No runs in the store at #{empty}. Run gamio collect first."}
  end

  test "analyze leaves the store unchanged" do
    {dir, db} = seed()
    before = snapshot(db, dir)
    assert {:ok, _result} = call(db, dir, ["coupling.cycles"], %{"run" => "1"})
    assert snapshot(db, dir) == before
  end
end
```

4. Run `mix test test/gamio/commands/analyze_test.exs`; it fails with an
   undefined request (unknown command `"analyze"`). That is the red check.
5. Create `lib/gamio/commands/analyze.ex` defining
   `Gamio.Commands.Analyze` with `@moduledoc` and one public function:
   `@spec run([String.t()], map(), keyword()) :: {:ok, map()} | {:error,
   String.t()}`. Numbered behaviour:
   1. Validate options with
      `Options.validate(opts, "analyze", ["params", "format", "run", "db"])`.
   2. Read exactly one positional argument with
      `Read.one_arg(args, "analyze", "the analysis id")`.
   3. Format: absent or `"json"` is accepted; any other value returns
      `{:error, "Option --format expects json."}`.
   4. Decode parameters with `Gamio.Analysis.Params.decode(opts["params"])`;
      on error return it.
   5. Build the context with `Read.context(opts, adapters)`, resolve the
      run with `Read.resolve_run(opts, adapters, context)`, and fetch the
      analysis module with `Gamio.Analysis.Catalog.fetch(id)`.
   6. When `fetch` returns `:error`, build valid ids as
      `Catalog.list(run["languages"]) |> Enum.map(& &1["id"])`; return
      `{:error, "Unknown analysis \"#{id}\". Valid analyses: #{ids}."}`
      where `ids` is `Enum.join(valid, ", ")` or `"none"` when the list is
      empty (AN2).
   7. Check languages: `supported = module.languages()`; the analysis is
      applicable when `"*" in supported` or any supported language is in
      `run["languages"]`. When not applicable return AN3 with
      `Enum.join(supported, ", ")` for LANGS and
      `Enum.join(run["languages"], ", ")` (or `"none"` when the run list is
      empty) for RUNLANGS.
   8. Load the snapshot with `adapters[:store].analysis_data(context,
      run["id"])`. Call `module.run(data, params)`; map its result:
      `{:ok, findings}` → `{:ok, %{data: %{"run_id" => run["id"],
      "analysis" => id, "findings" => findings}, warnings: []}}`;
      `{:error, message}` → `{:error, message}`.
6. Edit `lib/gamio/api.ex`: add `Analyze` to the command alias list; add a
   `"analyze"` dispatch clause with the same `cwd` check and
   `Analyze.run(args, opts, @adapters)` call as the existing `"describe"`
   clause; update the `@moduledoc` sentence that lists registered commands
   to mention the read-only exploration commands and `analyze`.
7. Format every edited file.

**Red check:** before Do.5, `mix test test/gamio/commands/analyze_test.exs`
fails because `Gamio.API` returns `Unknown command: "analyze".`
**Validate:** `mix test test/gamio/commands/analyze_test.exs`
**Expect:** exit 0, `9 tests, 0 failures`.
**If it fails:** a golden mismatch on the umbrella run means the fixture
edit of Step 3 or the tracer edges are missing; print the decoded actual
JSON and compare it with the golden's finding count, evidence lines and
rationale before changing anything. A valid-analyses message mismatch
means the list was not taken from `Catalog.list(run["languages"])` sorted
by id. An `analysis_data` function-clause error means Step 14 did not add
the callback implementation to `Gamio.Store.SQLite`.

### Step 16 — Format and lint all changed code

**Covers:** setup (quality gates)

**Files:**
- edit every file created or edited in Steps 1–15 — formatting and lint
  fixes only

**Do:**
1. Run the test suite and note the new test count from the summary line.
2. Run `mix format` on the repository; it formats only the new and changed
   files because the rest is already formatted by the base.
3. Run `mix credo --strict`. Fix every violation by editing code in the
   files created or edited in Steps 1–15. Do not edit `.credo.exs`, disable
   a check inline, delete a test or weaken an assertion. When a violation
   cannot be fixed under these rules, stop and report the violation text
   and file.
4. Re-run all tests after any edit.

**Validate:** `mix format --check-formatted && mix credo --strict && mix compile --warnings-as-errors && mix test`
**Expect:** exit 0 on every command; `mix test` reports `0 failures`.
**If it fails:** a Credo violation in a private extractor file is fixed by
restructuring that file's helper functions while keeping its public
functions and file name; a Credo complexity violation in an analysis
function is fixed by extracting the small private helpers the step
behaviour describes, without changing messages or orders.

### Step 17 — Update architecture.md

**Covers:** docs

**Files:**
- edit `.opencode/docs/architecture.md`

**Do:**
1. Run `mix test` and note the number `NNN` of tests in the summary line;
   run `mix test --cover` and note the `Total` percentage `NN.NN` for the
   substitutions below.
2. In §1's current-state table:
   - replace
     `| Elixir extractor (source, BEAM and app phases) | built |`
     with
     `| Elixir extractor (source, BEAM, app and cross-reference phases) | built |`;
   - replace
     `| Cross-references and coupling analyses (\`analyze\`) | not started |`
     with
     `| Cross-references and coupling analyses (\`analyze\`) | built |`.
3. In §1, replace the "Last reconciled" bullet (the line starting
   `- Last reconciled: 2026-12-21, at commit \`07b46ad\` plus features 002 and 003`)
   with exactly:

```
- Last reconciled: 2026-12-21, at commit `ed593ce` plus features 002, 003 and 004 (the Elixir extractor, the read-only exploration commands and the coupling analyses).
```

4. In §3 "Domain", replace the command bullet that starts with
   `- \`Gamio.Commands.Collect\`, \`Gamio.Commands.Ingest\`` and the
   read-commands bullet, keeping its existing list, so that the command
   list includes `Gamio.Commands.Analyze`: change the class list to end with
   `\`Gamio.Commands.Graph\`, \`Gamio.Commands.Analyze\`` (one module per
   command, under `lib/gamio/commands/`).
5. In §3 "Domain", after the `Gamio.Analysis` behaviour bullet, add these
   two bullets:

```
- `Gamio.Analysis.Finding` and `Gamio.Analysis.Params` — pure helpers under
  `lib/gamio/analysis/`: the finding builder with required fields and sorted
  evidence, and analysis parameter decoding, validation and namespace scope
  matching (feature 004).
- `Gamio.Analysis.SizeLargestModules`, `ComplexityHotspots`, `CouplingHubs`,
  `CouplingCycles`, `CouplingCompileTimeChains`, `BoundariesCrossApp`,
  `BoundariesNamespaceLeaks`, `HygieneUndocumentedPublic` and
  `HygieneDeadCandidates` — the nine catalog analyses under
  `lib/gamio/analysis/`, each implementing `Gamio.Analysis` (feature 004).
```

   Then replace the feature-003 `Gamio.Analysis.Catalog` bullet (the one
   saying it `returns \`[]\` until feature 004 fills it`) with exactly:

```
- `Gamio.Analysis.Catalog` — lists the analyses applicable to a run's
  languages (the nine for an elixir run; entries carry id, question,
  parameters and languages) and fetches one analysis module by id. File:
  `lib/gamio/analysis/catalog.ex` (feature 004).
```
6. In §3 "Ports", replace the `Gamio.FactStore` bullet text
   `writes runs and serves the read-only exploration reads (run resolution, describe data, run-scoped queries, module dossiers and graph views).`
   with
   `writes runs and serves the read-only exploration reads (run resolution, describe data, run-scoped queries, module dossiers, graph views and analysis data snapshots).`
7. In §5 "Elixir specifics", replace the Jason bullet beginning
   `- Jason is called in exactly six modules:` through its end sentence
   `compared after decoding (section 7).` with:

```
- Jason is called in exactly seven modules: `Gamio.Facts` decodes
  facts-file lines, `Gamio.Store.SQLite.Writer` encodes the JSON rows of
  `unit_attributes`, `Gamio.Store.SQLite.Reader` decodes those JSON rows
  back into unit attributes, `Gamio.Query.Params` decodes `--params`,
  `Gamio.Query.Builder` decodes `--where`, `--fields` and `--order`,
  `Gamio.Analysis.Params` decodes analysis `--params`, and the interface
  edge encodes the output document (decision D-9). No other module calls
  `Jason`. Do not use Elixir's built-in `JSON` module: it does not exist on
  Elixir 1.17 (decision D-5). Test code may decode with `Jason.decode!/1`,
  because golden outputs are compared after decoding (section 7).
```

8. In §6's command-surface table:
   - in the `collect` row, replace the key-parameters cell
     `` `phases` (default `source,beam,groups`), `include_deps` (default `false`); both apply to elixir only ``
     with
     `` `phases` (default `source,beam,groups,xref`), `include_deps` (default `false`); both apply to elixir only ``;
   - in the `analyze` row, replace the key-parameters cell
     `` `id`, `params` `` with
     `` `id`, `params` (JSON object), `format` (json), `run`, `db` ``.
9. In §7, replace the existing coverage percentage in the
   `<number>% on 2026-12-21` phrase (the value written by feature 003)
   with `NN.NN% on 2026-12-21` using the `Total` percentage read in Do.1.
   Replace the `Today's suite:` line with:

```
Today's suite: NNN tests under `test/gamio/` and `test/support/`, plus the
golden files `test/golden/cli_unknown_command.json`, `test/golden/describe.json`, `test/golden/find.json`, `test/golden/graph.json`, `test/golden/module.json`, `test/golden/query.json`, `test/golden/elixir_single.jsonl` and `test/golden/analyze_coupling_cycles.json`, compared after decoding;
```

   where `NNN` is the test count read in Do.1. Keep the rest of that
   paragraph after the golden-file list unchanged.
10. In §8, in the "Running the target's build" bullet, after the sentence
    ending `says so in its \`phase\` records.`, add on the same paragraph:
    `The xref phase recompiles the project with the public compiler tracer and records that in its phase message.`

**Validate:** `grep -n "Cross-references and coupling analyses.*built" .opencode/docs/architecture.md && grep -n "Elixir extractor (source, BEAM, app and cross-reference phases) | built" .opencode/docs/architecture.md && grep -n "Gamio.Commands.Analyze" .opencode/docs/architecture.md && grep -n "Gamio.Analysis.Finding" .opencode/docs/architecture.md && grep -n "analysis data snapshots" .opencode/docs/architecture.md && grep -n "Jason is called in exactly seven modules" .opencode/docs/architecture.md && grep -n "source,beam,groups,xref" .opencode/docs/architecture.md && grep -n "analyze_coupling_cycles.json" .opencode/docs/architecture.md && grep -n "xref phase recompiles the project" .opencode/docs/architecture.md`
**Expect:** every grep prints at least one line and the command exits 0.
**If it fails:** stop and report the surrounding lines that differ; do not
reword architecture beyond the edits above.

## 5. Final validation

Run every check in order after the last step. All must pass. Paste the
summary line of each.

| # | Command | Expect |
| --- | --- | --- |
| 1 | `mix format --check-formatted` | exit 0 |
| 2 | `mix credo --strict` | exit 0, no violations |
| 3 | `mix compile --warnings-as-errors` | exit 0 |
| 4 | `mix test` | exit 0, `0 failures` |
| 5 | `mix test --cover` | prints a `Total` line at least the baseline recorded in Preconditions (read the `Total` line; the exit status follows ExUnit's 90% threshold rule in architecture §7) |
| 6 | `mix escript.build` | exit 0, `./gamio` exists |
| 7 | `./gamio __no_such_command__` | exit 1, one JSON document with `"ok":false` and `"error"` |
| 8 | `mix docs` | exit 0 |
| 9 | `grep -rln "Jason" lib/gamio --include='*.ex' \| sort` | exactly seven lines: `lib/gamio/analysis/params.ex`, `lib/gamio/facts.ex`, `lib/gamio/interface/cli.ex`, `lib/gamio/query/builder.ex`, `lib/gamio/query/params.ex`, `lib/gamio/store/sqlite/reader.ex` and `lib/gamio/store/sqlite/writer.ex` |
| 10 | `grep -rn "Exqlite" lib/gamio/commands lib/gamio/domain lib/gamio/analysis lib/gamio/query lib/gamio/render lib/gamio/ports lib/gamio/facts.ex lib/gamio/api.ex` | no lines |
| 11 | `grep -rn "Mix\.\|Exqlite\|System\.cmd\|Code.eval_string\|File\." lib/gamio/domain lib/gamio/analysis lib/gamio/query lib/gamio/render` | no lines |
| 12 | `grep -rn "to_atom" lib priv test/support` | no lines |
| 13 | `grep -rn "Mix.Dep\|String.to_atom\|List.to_atom" lib priv` | no lines |
| 14 | `grep -rn "try do" lib/gamio/domain lib/gamio/analysis lib/gamio/commands/analyze.ex` | no lines |
| 15 | `grep -rn "IO.puts\|IO.write" lib/gamio/commands lib/gamio/analysis lib/gamio/domain priv/extractors` | no lines |
| 16 | `grep -n "Cross-references and coupling analyses.*built" .opencode/docs/architecture.md` | one line printing |

Acceptance criteria. Each one must be proven by a check that passed. Same
mapping as the product doc §3, with the exact commands.

| AC | Proven by | Command | Expect |
| --- | --- | --- | --- |
| AC1 | `Gamio.Commands.AnalyzeTest` "collect then analyze coupling.cycles succeeds on a generated app and an umbrella without Gamio" | `mix test test/gamio/commands/analyze_test.exs` | exit 0 |
| AC2 | `Gamio.Analysis.CouplingCyclesTest` "lists each cyclic group with members, suggested layering and closing edge evidence" and `Gamio.Commands.AnalyzeTest` "coupling.cycles returns cycle findings with evidence on the exploration store" | `mix test test/gamio/analysis/coupling_cycles_test.exs test/gamio/commands/analyze_test.exs` | exit 0 |
| AC3 | `Gamio.Commands.AnalyzeTest` "umbrella fixture coupling.cycles matches the golden file" | `mix test test/gamio/commands/analyze_test.exs` | exit 0 |
| AC4 | `Gamio.Commands.AnalyzeTest` "an unknown analysis id names the id and the valid analyses" | `mix test test/gamio/commands/analyze_test.exs` | exit 0 |
| AC5 | `Gamio.Analysis.CatalogTest` "each analysis returns findings with the seven required fields on the sample" and `Gamio.Analysis.FindingTest` "new/7 builds the seven required fields and sorts unique evidence" | `mix test test/gamio/analysis/catalog_test.exs test/gamio/analysis/finding_test.exs` | exit 0 |
| AC6 | `Gamio.Analysis.CatalogTest` "each analysis returns identical findings when run twice on the sample" and the ordering assertions in the nine analysis test files | `mix test test/gamio/analysis` | exit 0 |
| AC7 | `Gamio.Analysis.ParamsTest` "in_scope?/2 matches a namespace and its dotted children only" and scope tests in the analysis test files | `mix test test/gamio/analysis/params_test.exs test/gamio/analysis` | exit 0 |
| AC8 | `Gamio.DSMTest` and `Gamio.CentralityTest` (each calling `doctest`) | `mix test test/gamio/domain/dsm_test.exs test/gamio/domain/centrality_test.exs` | exit 0 |
| AC9 | `Gamio.Commands.DescribeTest` "plain describe lists every table, the run's edge kinds and the analysis catalog", its topic test and golden; `Gamio.Analysis.CatalogTest` list/fetch tests | `mix test test/gamio/commands/describe_test.exs test/gamio/analysis/catalog_test.exs` | exit 0 |
| AC10 | `Gamio.Commands.AnalyzeTest` "a language-specific analysis fails on a run of another language naming its languages" | `mix test test/gamio/commands/analyze_test.exs` | exit 0 |

