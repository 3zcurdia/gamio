# Build: 004 — Cross-references and coupling analyses

**Product doc:** `.opencode/docs/features/004-cross-references-and-coupling-analyses.md`
**Planned:** 2026-12-21 at commit ed593ce; revised 2026-12-22 after the plan audit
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
   dependency it does not list; a test this doc writes out contradicts the
   spec it tests; a validation fails 3 times; a step asks for a human check.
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
- `priv/extractors/elixir/facts.ex` — feature 002's `FactsExtractor.Facts`:
  `header/2`, `phase/4`, `counts/1` (keeps only numbers greater than 0)
  and `write/8`, which Step 1 replaces with `write/3`.
- `priv/extractors/elixir/extractor.exs` — `FactsExtractor.Main`, exactly
  as §6 of `.opencode/docs/builds/002-source-beam-and-app-collectors.md`
  prints it: one `run_<phase>` function per phase, each with a `rescue`
  that records a failed phase. Step 2 replaces the whole file.
- `priv/extractors/elixir/groups.ex`, `source.ex` and `beam.ex` — the record
  maps (string keys), the internal group map (`internal["groups"]`, each
  with `"name"`), `Beam.beam_files/1` reading
  `Mix.Project.build_path/0`, and the `units`/`symbols` lists.
- `lib/gamio/extract/builtin_elixir.ex` — `Gamio.Extract.BuiltinElixir`:
  `@default_phases`, the `@files` list that embeds the extractor sources,
  and `run/3`, which runs `mix run --no-start --no-compile` in the target.
- `lib/gamio/commands/collect.ex` — `@phases`, `parse_phases/1`, `o8/1`
  (the message that names the valid phases) and the built-in branch that
  calls `BuiltinElixir.run/3`.
- `test/gamio/extract/builtin_elixir_test.exs` —
  `Gamio.Extract.BuiltinElixirTest` and its helpers `decode_records/1`,
  `records_named/2`, `phase_view/1`, `project/2`, `extract/3`,
  `hash_files/2`, `units_by_name/1`, `normalize/1`, `delete_created_at/1`
  and `expected_default_phases/0`, plus the golden test.
- `test/golden/elixir_single.jsonl` — the 20-line default-extraction golden
  that Step 2 replaces with 28 lines.
- `test/support/elixir_project.ex` — `Gamio.Test.ElixirProject`: the
  single-app, umbrella, path-dependency and runtime-config projects;
  Step 3 changes one umbrella file so the two apps call each other.
- `test/gamio/commands/collect_test.exs` — its helpers `call/2`,
  `generated/2` and `db_path/1` and the count maps Step 3 updates.
- `test/gamio/git/cli_test.exs` and `test/support/sandbox.ex` — the
  hermetic PATH rule and temporary directory helpers; new tests use
  `Sandbox.tmp_dir/0`, `ElixirProject.track/1`, and `on_exit` removal.
- `lib/gamio/api.ex` (`commands/0`) and `test/golden/help.json` — the
  command list that `gamio help` prints, built by feature 003 with the
  private helpers `command/4`, `option/4`, `db_option/0` and
  `run_option/0`; this build changes the `collect` entry's `phases`
  default (Step 3) and adds the `analyze` entry (Step 15).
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
   only on `Gamio.Ports.FactStore`, `Gamio.Commands.Read`, `Gamio.Analysis.Catalog`,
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
10. **Extractor protocol and Elixir 1.18 (decisions D-14 and D-15).** Extractor files
    under `priv/extractors/elixir/` are plain Elixir, no dependencies, no
    atoms created from strings, no private `Mix.Dep` APIs, and public Mix
    APIs only (`Mix.Task.run/2` with the public `--tracer` flag,
    `Mix.Project` reads). They compile on Elixir 1.18.6 to 1.20.5; no
    function or option newer than Elixir 1.18 is used. Every path the
    extractor writes is relative to `File.cwd!()` (the launcher runs it
    with `cd: root`), never to the `--root` string, because on macOS
    `/var/...` is `/private/var/...` inside the target. Tell:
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
13. **Credo on every step.** Every step's **Validate** ends with
    `&& mix credo --strict`; Credo's last line must read `found no issues.`
14. **Bounded, agent-readable output.** `Gamio.Analysis.Finding.new/7`
    keeps at most 20 evidence entries in (file, line) order and always
    adds `metrics["evidence_total"]` (the count before the cap). The
    `analyze` answer always carries `total` (findings before the limit)
    and `truncated`. `analyze` prints JSON only; `--format` accepts only
    `json` in this feature. An unknown-parameter message names the valid
    parameters.

### 2.5 Pull requests

Each pull request ends on a step whose **Validate** runs the full gate set,
so every pull request is green on its own. Net new lib/ and priv/ code per
pull request is about 300 lines or less (tests excluded).

- PR 1 — steps 1–3: the facts writer, the compiler tracer, the xref phase
  and its `collect` integration (about 280 lines in `priv/` and `lib/`).
- PR 2 — steps 4–7: `Gamio.DSM`, `Gamio.Centrality`, the `Gamio.Analysis`
  behaviour, `Gamio.Analysis.Finding`, `Gamio.Analysis.Params` and the
  test snapshot helper (about 300 lines).
- PR 3 — steps 8–9: size, complexity, hub and cycle analyses (about 240
  lines).
- PR 4 — steps 10–12: compile-time chains, cross-application boundaries,
  namespace leaks, undocumented public functions and dead candidates
  (about 300 lines).
- PR 5 — steps 13–17: the catalog, the store snapshot callback, the
  `analyze` command, the help entry, the lint pass and `architecture.md`
  (about 230 lines).

### 2.6 Message catalog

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
- PA11 `Unknown parameter "NAME" for analysis "ID". Valid parameters: PARAMS.`
  (PARAMS is the analysis's accepted parameter names joined with `", "` in
  the order the analysis lists them.)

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
| Expected files exist | `grep -n "def write(path, header, phases, groups, group_edges, units, symbols, unresolved)" priv/extractors/elixir/facts.ex && grep -n '@default_phases \["source", "beam", "groups"\]' lib/gamio/extract/builtin_elixir.ex && grep -n '"source,beam,groups",' lib/gamio/api.ex && test -f test/gamio/extract/builtin_elixir_test.exs && test -f test/golden/elixir_single.jsonl && test -f test/golden/describe.json && test -f test/golden/help.json` | the three grep lines print and the four files exist (exit 0) |
| Elixir 1.18 or newer | `elixir --version \| tail -1` | prints `Elixir 1.18` or a newer version |
| Elixir and git present | `mix --version && git --version` | both exit 0 and print versions |

## 4. Steps

### Step 1 — Facts writer support for edge kinds and edges

**Covers:** setup (data path for AC1, AC2, AC3)

**Files:**
- edit `priv/extractors/elixir/facts.ex` — replace the whole file
- edit `priv/extractors/elixir/extractor.exs` — the `Facts.write(...)` call only

**Do:**
1. Replace the whole content of `priv/extractors/elixir/facts.ex` with the
   block below. `write/3` replaces 002's `write/8`: its third argument is
   one map from record-list name to list, and a missing name counts as
   `[]`. Records are written in facts-format order: header, phases,
   edge kinds, groups, group edges, units, symbols, edges, unresolved.
   `references/1` sorts edges and keeps one edge per natural key (every
   field except `line`), with the smallest integer line; Step 2's
   `xref.ex` calls it too. `header/2`, `phase/4` and `counts/1` do not
   change.

```elixir
defmodule FactsExtractor.Facts do
  @moduledoc false

  def header(root, version) do
    %{
      "record" => "header",
      "schema_version" => 1,
      "language" => "elixir",
      "extractor" => "gamio-extract-elixir",
      "extractor_version" => version,
      "toolchain" => %{
        "elixir" => System.version(),
        "otp" => List.to_string(:erlang.system_info(:otp_release))
      },
      "root" => root,
      "created_at" => DateTime.to_iso8601(DateTime.utc_now())
    }
  end

  def phase(name, status, message, counts) do
    %{
      "record" => "phase",
      "name" => name,
      "status" => status,
      "message" => message,
      "counts" => counts
    }
  end

  def counts(pairs) do
    for {key, number} <- pairs, number > 0, into: %{}, do: {key, number}
  end

  def write(path, header, facts) do
    records =
      [header] ++
        unique(Map.get(facts, "phases", []), &name_key/1) ++
        unique(Map.get(facts, "edge_kinds", []), &name_key/1) ++
        unique(Map.get(facts, "groups", []), &name_key/1) ++
        unique(Map.get(facts, "group_edges", []), &group_edge_key/1) ++
        unique(Map.get(facts, "units", []), &name_key/1) ++
        unique(Map.get(facts, "symbols", []), &symbol_key/1) ++
        references(Map.get(facts, "edges", [])) ++
        unique(Map.get(facts, "unresolved", []), &unresolved_key/1)

    File.write!(path, Enum.map_join(records, "\n", &JSON.encode!(clean(&1))) <> "\n")
  end

  def references(edges) do
    edges
    |> Enum.sort_by(&{reference_key(&1), line_sort(&1["line"])})
    |> Enum.uniq_by(&reference_key/1)
  end

  defp clean(value) when is_binary(value), do: String.replace_invalid(value)
  defp clean(value) when is_list(value), do: Enum.map(value, &clean/1)
  defp clean(value) when is_map(value), do: Map.new(value, fn {k, v} -> {k, clean(v)} end)
  defp clean(value), do: value

  defp unique(records, key_fun) do
    records
    |> Enum.sort_by(key_fun)
    |> Enum.uniq_by(key_fun)
  end

  defp name_key(record), do: record["name"]
  defp group_edge_key(record), do: {record["from"], record["to"], record["kind"]}

  defp symbol_key(record) do
    {record["unit"], record["name"], record["arity"] || -1, record["kind"]}
  end

  defp reference_key(record) do
    {record["kind"], record["from_unit"], symbol_part(record["from_symbol"]), record["to_unit"],
     symbol_part(record["to_symbol"]), record["file"]}
  end

  defp symbol_part(nil), do: {"", -1}
  defp symbol_part(symbol), do: {symbol["name"], symbol["arity"] || -1}

  defp line_sort(line) when is_integer(line), do: {0, line}
  defp line_sort(_line), do: {1, 0}

  defp unresolved_key(record) do
    {record["phase"], record["file"] || "", record["line"] || 0, record["ref"]}
  end
end
```

2. In `priv/extractors/elixir/extractor.exs`, replace the whole
   `Facts.write(` call (from the line `    Facts.write(` to its closing
   `    )`) with exactly this block, and change nothing else in the file:

```elixir
    Facts.write(args["out"], Facts.header(args["root"], args["extractor-version"]), %{
      "phases" => [groups_phase, source_phase, beam_phase],
      "groups" => groups,
      "group_edges" => edges,
      "units" => units,
      "symbols" => symbols,
      "unresolved" => groups_unresolved ++ source_unresolved ++ beam_unresolved
    })
```

3. Both blocks are already formatted, and `priv/extractors/` is in the
   formatter inputs (feature 002, Step 1), so copy them exactly; `mix format
   --check-formatted` must stay clean. This step has no new Gamio test: the
   golden test of `test/gamio/extract/builtin_elixir_test.exs` proves the
   record order is unchanged, and the probe in **Validate** checks the
   edge rules.

**Validate:** `elixir -e 'Code.require_file("priv/extractors/elixir/facts.ex"); e = fn line -> %{"record" => "edge", "kind" => "remote_call", "from_unit" => "A", "from_symbol" => nil, "to_unit" => "B", "to_symbol" => %{"name" => "f", "arity" => 0}, "file" => "lib/a.ex", "line" => line} end; k = %{"record" => "edge_kind", "name" => "remote_call", "compile_time" => false, "meaning" => "m"}; path = Path.join(System.tmp_dir!(), "gamio_facts_probe.jsonl"); FactsExtractor.Facts.write(path, %{"record" => "header"}, %{"edges" => [e.(9), e.(nil), e.(4)], "edge_kinds" => [k, k]}); IO.write(File.read!(path)); File.rm!(path)' && mix test test/gamio/extract/builtin_elixir_test.exs && mix format --check-formatted && mix credo --strict`
**Expect:** exit 0. The probe prints exactly three lines:
`{"record":"header"}`,
`{"compile_time":false,"meaning":"m","name":"remote_call","record":"edge_kind"}` and
`{"file":"lib/a.ex","from_symbol":null,"from_unit":"A","kind":"remote_call","line":4,"record":"edge","to_symbol":{"arity":0,"name":"f"},"to_unit":"B"}`.
The extractor tests report `11 tests, 0 failures` (the golden file does
not change in this step). Credo's last line reads `found no issues.`
**If it fails:** an `UndefinedFunctionError` for `FactsExtractor.Facts.write/8`
means Do.2 was not applied. Two edge lines, or a line other than 4, means
`references/1` differs from the block in Do.1. A golden mismatch means a
record list name in Do.2 is misspelt (compare with the keys `write/3`
reads). Fix only the two files of this step.

### Step 2 — Compiler tracer and the xref phase in the extractor

**Covers:** AC1, AC2, AC3 (cross-reference data, extractor side)

After this step every extractor run writes a fourth phase record, `xref`,
and the default run recompiles the target. `test/gamio/commands/collect_test.exs`
fails from this step until Step 3 updates it; do not edit it here. PR 1
ends after Step 3.

**Files:**
- create `priv/extractors/elixir/tracer.ex`
- create `priv/extractors/elixir/xref.ex`
- edit `priv/extractors/elixir/extractor.exs` — replace the whole file
- edit `lib/gamio/extract/builtin_elixir.ex` — the `@default_phases` line, the `@files` line and one `@doc` phrase
- edit `test/gamio/extract/builtin_elixir_test.exs` — one helper, the body of `expected_default_phases/0`, one assertion, three new tests
- edit `test/golden/elixir_single.jsonl` — replace the whole file

**Do:**
1. Tests first. In `test/gamio/extract/builtin_elixir_test.exs`:
   1. Add this helper directly after `delete_created_at/1`:

```elixir
  defp write_extra(root, relative, content) do
    path = Path.join(root, relative)
    File.mkdir_p!(Path.dirname(path))
    File.write!(path, content)
  end
```

   2. Replace the whole `expected_default_phases/0` function with the
      block below. The default run now includes `xref`, which compiles
      the uncompiled project, so the beam phase that follows finds the
      compiled files:

```elixir
  defp expected_default_phases do
    %{
      "groups" => %{"status" => "ok", "message" => nil, "counts" => %{"group" => 1}},
      "source" => %{"status" => "ok", "message" => nil, "counts" => %{"symbol" => 9, "unit" => 6}},
      "xref" => %{
        "status" => "ok",
        "message" => "recompiled the project",
        "counts" => %{"edge_kind" => 7}
      },
      "beam" => %{"status" => "ok", "message" => nil, "counts" => %{"unit" => 6}}
    }
  end
```

   3. In the test `"groups phase records the single application and no edges"`,
      replace the `assert phase_view(records) == %{...}` assertion (all its
      lines) with:

```elixir
    assert phase_view(records) == %{
             "groups" => %{"status" => "ok", "message" => nil, "counts" => %{"group" => 1}},
             "source" => %{"status" => "skipped", "message" => "not requested", "counts" => %{}},
             "xref" => %{"status" => "skipped", "message" => "not requested", "counts" => %{}},
             "beam" => %{"status" => "skipped", "message" => "not requested", "counts" => %{}}
           }
```

   4. Add these three tests at the end of the module (before its final
      `end`):

```elixir

  test "xref phase records the edge kinds and each kind of cross-reference with file and line" do
    root = project(:single_project, false)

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

    records = extract(root, "out.jsonl", phases: ["xref"])
    support = "recorded to support the requested phases"

    assert phase_view(records) == %{
             "groups" => %{"status" => "ok", "message" => support, "counts" => %{"group" => 1}},
             "source" => %{
               "status" => "ok",
               "message" => support,
               "counts" => %{"symbol" => 11, "unit" => 8}
             },
             "xref" => %{
               "status" => "ok",
               "message" => "recompiled the project",
               "counts" => %{"edge" => 7, "edge_kind" => 7}
             },
             "beam" => %{"status" => "skipped", "message" => "not requested", "counts" => %{}}
           }

    assert Map.new(records_named(records, "edge_kind"), &{&1["name"], &1["compile_time"]}) == %{
             "alias" => false,
             "behaviour" => true,
             "import" => true,
             "macro" => true,
             "remote_call" => false,
             "require" => true,
             "struct" => true
           }

    edge = fn kind, to_unit, line, to_symbol ->
      %{
        "record" => "edge",
        "kind" => kind,
        "from_unit" => "SampleApp.Caller",
        "from_symbol" => nil,
        "to_unit" => to_unit,
        "to_symbol" => to_symbol,
        "file" => "lib/sample_app/caller.ex",
        "line" => line
      }
    end

    assert records_named(records, "edge") == [
             edge.("alias", "SampleApp.Repo", 4, nil),
             edge.("behaviour", "SampleApp.Contract", 1, nil),
             edge.("import", "SampleApp.Macros", 6, nil),
             edge.("macro", "SampleApp.Macros", 15, %{"name" => "twice", "arity" => 1}),
             edge.("remote_call", "SampleApp.Accounts", 17, %{
               "name" => "create_user",
               "arity" => 1
             }),
             edge.("require", "SampleApp.Macros", 5, nil),
             edge.("struct", "SampleApp.Repo", 14, nil)
           ]

    assert records_named(records, "unresolved") == []
  end

  test "a source-only run records no cross-reference records" do
    root = project(:single_project, false)
    records = extract(root, "out.jsonl", phases: ["source"])

    assert phase_view(records)["xref"] == %{
             "status" => "skipped",
             "message" => "not requested",
             "counts" => %{}
           }

    assert records_named(records, "edge_kind") == []
    assert records_named(records, "edge") == []
  end

  test "a compile error fails the xref phase and keeps the source facts" do
    root = project(:single_project, false)

    write_extra(root, "lib/sample_app/broken.ex", """
    defmodule SampleApp.Broken do
      def broken, do: undefined_fun()
    end
    """)

    records = extract(root, "out.jsonl", phases: ["xref"])
    view = phase_view(records)

    assert view["xref"]["status"] == "failed"
    assert view["xref"]["counts"] == %{}
    assert String.starts_with?(view["xref"]["message"], "Recompiling the project failed: ")
    assert String.contains?(view["xref"]["message"], "undefined_fun")
    assert view["source"]["status"] == "ok"
    assert records_named(records, "edge_kind") == []
    assert records_named(records, "edge") == []
  end
```

   5. Replace the whole content of `test/golden/elixir_single.jsonl` with
      exactly these 28 lines (the file ends with one newline). They are
      002's 20 lines plus the `xref` phase record after the `source`
      phase record and the seven `edge_kind` records after it. The single
      project has no reference between its own modules, so it has no
      `edge` record; `GenServer` is outside the project and is not
      recorded. Generated from the code of this step on Elixir 1.19 and
      1.20; both gave the same lines.

```json
{"created_at":"2000-01-01T00:00:00Z","extractor":"gamio-extract-elixir","extractor_version":"0.1.0","language":"elixir","record":"header","root":"/fixture/root","schema_version":1,"toolchain":{"elixir":"0.0.0","otp":"0"}}
{"counts":{"unit":6},"message":null,"name":"beam","record":"phase","status":"ok"}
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

2. Run `mix test test/gamio/extract/builtin_elixir_test.exs`; the three
   new tests, the golden test, the groups test and the first test fail
   (no `xref` phase yet). That is the red check.
3. Create `priv/extractors/elixir/tracer.ex` with exactly this content.
   The compiler calls `trace/2` for every event; the module sends the
   events it maps to the collecting process. A `@behaviour` line shows
   up as a call to `behaviour_info/1` with empty metadata, made while the
   compiler builds `__info__/1`, so its line is the module's `env.line`
   (the `defmodule` line).

```elixir
defmodule FactsExtractor.Xref.Tracer do
  @moduledoc false

  def trace(event, env) do
    with pid when is_pid(pid) <- :persistent_term.get({FactsExtractor.Xref, :collector}, nil),
         true <- env.module != nil and is_atom(env.module),
         {kind, meta, module, symbol} when is_atom(module) <- classify(event, env) do
      send(pid, {:gamio_xref_event, event_map(kind, meta, module, symbol, env)})
    end

    :ok
  end

  defp event_map(kind, meta, module, symbol, env) do
    %{
      kind: kind,
      from_unit: name(env.module),
      to_unit: name(module),
      to_symbol: symbol,
      file: to_string(env.file),
      line: line(meta) || env.line || 1
    }
  end

  defp classify({:remote_function, meta, module, :behaviour_info, 1}, %{function: function})
       when meta == [] or function == {:__info__, 1},
       do: {"behaviour", meta, module, nil}

  defp classify({:remote_function, meta, module, name, arity}, _env),
    do: {"remote_call", meta, module, symbol(name, arity)}

  defp classify({:imported_function, meta, module, name, arity}, _env),
    do: {"remote_call", meta, module, symbol(name, arity)}

  defp classify({:remote_macro, meta, module, name, arity}, _env),
    do: {"macro", meta, module, symbol(name, arity)}

  defp classify({:imported_macro, meta, module, name, arity}, _env),
    do: {"macro", meta, module, symbol(name, arity)}

  defp classify({:import, meta, module, _opts}, _env), do: {"import", meta, module, nil}
  defp classify({:alias, meta, module, _as, _opts}, _env), do: {"alias", meta, module, nil}
  defp classify({:require, meta, module, _opts}, _env), do: {"require", meta, module, nil}
  defp classify({:struct_expansion, meta, module, _keys}, _env), do: {"struct", meta, module, nil}
  defp classify(_event, _env), do: :ignore

  defp symbol(name, arity), do: %{"name" => Atom.to_string(name), "arity" => arity}

  defp name(module), do: module |> Atom.to_string() |> String.replace_prefix("Elixir.", "")

  defp line(meta) do
    if Keyword.keyword?(meta), do: Keyword.get(meta, :line), else: nil
  end
end
```

4. Create `priv/extractors/elixir/xref.ex` with exactly this content.
   `collect/2` puts the current process in `:persistent_term` so the
   tracer can find it, recompiles the target with the public `--tracer`
   flag of `mix compile` (every argument a string; Mix turns the tracer
   name into the module), and keeps only edges whose two ends are modules
   compiled into the recorded groups under `Mix.Project.build_path/0`.
   Paths are made relative to `File.cwd!()`, never to `--root`: on
   macOS the compiler reports `/private/var/...` for a `/var/...` root.
   `keep_recorded/2` runs after the beam phase: an edge whose end is not
   a written unit becomes an `unresolved` record (XC4), so every stored
   edge points at a stored unit.

```elixir
defmodule FactsExtractor.Xref do
  @moduledoc false

  alias FactsExtractor.Facts

  @kinds [
    {"alias", false, "an alias of another module; an alias alone creates no dependency"},
    {"behaviour", true, "a behaviour implemented by a module"},
    {"import", true, "an imported module"},
    {"macro", true, "a macro call from another module"},
    {"remote_call", false, "a call to a function in another module"},
    {"require", true, "a required module"},
    {"struct", true, "a struct expansion of another module"}
  ]

  @collector {__MODULE__, :collector}
  @compile_args ["--force", "--return-errors", "--tracer", "FactsExtractor.Xref.Tracer"]

  def edge_kinds do
    for {name, compile_time, meaning} <- @kinds do
      %{
        "record" => "edge_kind",
        "name" => name,
        "compile_time" => compile_time,
        "meaning" => meaning
      }
    end
  end

  def collect(cwd, internal) do
    :persistent_term.put(@collector, self())
    result = Mix.Task.run("compile", @compile_args)
    events = drain([])
    :persistent_term.erase(@collector)

    if compiled?(result) do
      project = project_modules(internal)
      {:ok, events |> Enum.flat_map(&edge(&1, cwd, project)) |> Facts.references()}
    else
      {:error, failure(result)}
    end
  end

  def keep_recorded(edges, units) do
    names = MapSet.new(units, & &1["name"])

    {kept, dropped} =
      Enum.split_with(edges, fn edge ->
        MapSet.member?(names, edge["from_unit"]) and MapSet.member?(names, edge["to_unit"])
      end)

    {kept, Enum.map(dropped, &unresolved(&1, names))}
  end

  defp drain(events) do
    receive do
      {:gamio_xref_event, event} -> drain([event | events])
    after
      0 -> Enum.reverse(events)
    end
  end

  defp compiled?(result) when result in [:ok, :noop], do: true
  defp compiled?({status, _diagnostics}) when status in [:ok, :noop], do: true
  defp compiled?(_result), do: false

  defp failure({:error, diagnostics}) when is_list(diagnostics) do
    "Recompiling the project failed: " <> Enum.map_join(diagnostics, "; ", &message/1) <> "."
  end

  defp failure(result), do: "Recompiling the project failed: " <> inspect(result) <> "."

  defp message(%{message: text}), do: text |> IO.chardata_to_string() |> String.trim()
  defp message(other), do: inspect(other)

  defp edge(%{from_unit: same, to_unit: same}, _cwd, _project), do: []

  defp edge(event, cwd, project) do
    if MapSet.member?(project, event.from_unit) and MapSet.member?(project, event.to_unit) do
      [
        %{
          "record" => "edge",
          "kind" => event.kind,
          "from_unit" => event.from_unit,
          "from_symbol" => nil,
          "to_unit" => event.to_unit,
          "to_symbol" => event.to_symbol,
          "file" => Path.relative_to(event.file, cwd),
          "line" => event.line
        }
      ]
    else
      []
    end
  end

  defp unresolved(edge, names) do
    ref = if MapSet.member?(names, edge["to_unit"]), do: edge["from_unit"], else: edge["to_unit"]

    %{
      "record" => "unresolved",
      "phase" => "xref",
      "ref" => ref,
      "reason" => "module not found in the recorded units",
      "file" => edge["file"],
      "line" => edge["line"]
    }
  end

  defp project_modules(internal) do
    build = Mix.Project.build_path()

    internal["groups"]
    |> Enum.flat_map(&Path.wildcard(Path.join([build, "lib", &1["name"], "ebin", "*.beam"])))
    |> MapSet.new(&(&1 |> Path.basename(".beam") |> String.replace_prefix("Elixir.", "")))
  end
end
```

5. Replace the whole content of `priv/extractors/elixir/extractor.exs`
   with the block below. Compared with 002 (its §6): the require list and
   the alias gain `tracer.ex`/`xref.ex` and `Xref`; the source phase
   also runs when only `xref` is requested (message XC5); `run_xref/4`
   runs after source and before beam, so a fresh target gains beam facts
   from the same compile; `xref_counts/4` fills the xref counts after
   `Xref.keep_recorded/2`; `Facts.write/3` gets the two new lists.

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

    Facts.write(args["out"], Facts.header(args["root"], args["extractor-version"]), %{
      "phases" => [
        groups_phase,
        source_phase,
        xref_counts(xref_phase, edge_kinds, edges, xref_unresolved),
        beam_phase
      ],
      "edge_kinds" => edge_kinds,
      "groups" => groups,
      "group_edges" => group_edges,
      "units" => units,
      "symbols" => symbols,
      "edges" => edges,
      "unresolved" => groups_unresolved ++ source_unresolved ++ xref_unresolved ++ beam_unresolved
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
    if "source" in requested or "xref" in requested do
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
end

FactsExtractor.Main.run(System.argv())
```

6. In `lib/gamio/extract/builtin_elixir.ex` make exactly these three
   changes:
   1. replace `  @default_phases ["source", "beam", "groups"]` with
      `  @default_phases ["source", "beam", "groups", "xref"]`;
   2. replace the `@files` line with:

```elixir
  @files [
    "extractor.exs",
    "facts.ex",
    "groups.ex",
    "source.ex",
    "beam.ex",
    "tracer.ex",
    "xref.ex"
  ]
```

   3. in the `@doc` of `run/3`, replace `(list of phase names, default all three)`
      with `(list of phase names, default all four)`.

**Red check:** Do.2 — before Do.3, six tests of
`test/gamio/extract/builtin_elixir_test.exs` fail.
**Validate:** `mix test test/gamio/extract/builtin_elixir_test.exs && mix compile --warnings-as-errors && mix format --check-formatted && mix credo --strict`
**Expect:** exit 0; `14 tests, 0 failures`; Credo's last line reads
`found no issues.` Do not run the full suite here: `collect_test.exs`
fails until Step 3.
**If it fails:** a message starting `The extractor for "elixir" (mix) exited with status`
carries the whole Mix output: read it for the failing extractor file and
line, and compare that file with its block in this step. An edge missing
from the xref test: print `records_named(records, "edge")` in a scratch
copy of the test and stop and report the actual list; do not invent a
tracer event. An edge `file` that starts with `/` means `xref.ex` differs
from Do.4. A golden difference only in an `exports` list (another
toolchain): stop and report both lists. Any other golden difference:
compare the file with the block in Do.1.5 first, then stop and report.

### Step 3 — Collect integration: the xref phase in collect and help

**Covers:** AC1, AC3 (collection side)

**Files:**
- edit `lib/gamio/commands/collect.ex` — the `@phases` line and `o8/1` only
- edit `lib/gamio/api.ex` — the `phases` option of the `collect` entry in `commands/0`
- edit `test/golden/help.json` — the same `phases` option
- edit `test/support/elixir_project.ex` — the umbrella `apps/sample_a/lib/sample_a.ex` content
- edit `test/gamio/commands/collect_test.exs` — four edits and one new test

**Do:**
1. Tests first.
   1. In `test/support/elixir_project.ex`, inside `@umbrella_files`,
      replace the value of `"apps/sample_a/lib/sample_a.ex"` with:

```elixir
    "apps/sample_a/lib/sample_a.ex" => ~S"""
    defmodule SampleA do
      @moduledoc "Sample A."

      def hello do
        SampleB.hello()
      end
    end
    """,
```

      `SampleB` already calls `SampleA.hello()`, so the two apps now call
      each other: one `remote_call` edge each way, both on line 5. The
      file still has seven lines; `mix compile` prints a warning for
      `SampleB.hello/0` (sample_a compiles first) and exits 0.
   2. In `test/gamio/commands/collect_test.exs`, in the test
      `"collect runs the built-in elixir extractor on a generated project and stores the run"`,
      replace the `assert data["counts"] == %{...}` assertion and the
      `Enum.map(source["phases"], ...)` assertion with:

```elixir
    assert data["counts"] == %{
             "phase" => 4,
             "edge_kind" => 7,
             "group" => 1,
             "group_edge" => 0,
             "unit" => 6,
             "symbol" => 9,
             "edge" => 0,
             "unresolved" => 0
           }

    [source] = data["sources"]
    assert Enum.map(source["phases"], & &1["status"]) == ["ok", "ok", "ok", "ok"]
```

   3. In the test `"phases source records the other phases skipped and stores the run"`,
      replace the `Map.new(source["phases"], ...)` assertion with:

```elixir
    assert Map.new(source["phases"], &{&1["name"], {&1["status"], &1["message"]}}) == %{
             "groups" => {"ok", "recorded to support the requested phases"},
             "source" => {"ok", nil},
             "xref" => {"skipped", "not requested"},
             "beam" => {"skipped", "not requested"}
           }
```

   4. In the test `"an unknown or duplicate phase fails naming the valid phases"`,
      replace the `for` line and the expected message so the loop reads
      (`xref` is a valid phase now, so `bogus` takes its place):

```elixir
    for value <- ["bogus", "source,source", ""] do
      assert call(root, %{"phases" => value}) ==
               {:error,
                ~s(Option --phases needs a comma-separated subset of source, beam, groups, xref, got "#{value}".)}
    end
```

   5. Add this test at the end of the module (before its final `end`):

```elixir

  test "phases xref implies source and groups and stores the umbrella's cross-app edges" do
    root = generated(:umbrella_project, false)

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

    [source] = data["sources"]

    assert Map.new(source["phases"], &{&1["name"], {&1["status"], &1["message"]}}) == %{
             "groups" => {"ok", "recorded to support the requested phases"},
             "source" => {"ok", "recorded to support the requested phases"},
             "xref" => {"ok", "recompiled the project"},
             "beam" => {"skipped", "not requested"}
           }
  end
```

   6. Change no other test. The umbrella test
      `"collect stores an umbrella project's groups"` keeps its four
      assertions; the dependency test keeps its counts (the path
      dependency calls nothing in the project).
2. In `test/golden/help.json`, in the `collect` object, replace
   `"default": "source,beam,groups"` with
   `"default": "source,beam,groups,xref"` (the `phases` option; nothing
   else changes).
3. Run `mix test test/gamio/commands/collect_test.exs test/gamio/interface/cli_test.exs`;
   the edited and new collect tests and the help golden test fail. That
   is the red check.
4. In `lib/gamio/commands/collect.ex`:
   1. replace `  @phases ["source", "beam", "groups"]` with
      `  @phases ["source", "beam", "groups", "xref"]`;
   2. replace the whole `o8/1` function with (message XC2):

```elixir
  defp o8(value) do
    ~s(Option --phases needs a comma-separated subset of source, beam, groups, xref, got "#{value}".)
  end
```

5. In `lib/gamio/api.ex`, in the `collect` entry of `commands/0`, the
   `option(` call whose first argument is `"phases"` spans several lines;
   replace its line `"source,beam,groups",` with `"source,beam,groups,xref",`
   (same indentation). `grep -n '"source,beam,groups",' lib/gamio/api.ex`
   must print exactly one line before the edit and none after it; if not,
   stop and report the entry.
6. Run `mix format` on the three edited `.ex`/`.exs` files.

**Red check:** Do.3 — before Do.4, the edited and new collect tests and
the help golden test fail.
**Validate:** `mix format --check-formatted && mix compile --warnings-as-errors && mix test && mix credo --strict`
**Expect:** exit 0; `mix test` reports `0 failures`; Credo's last line
reads `found no issues.` This is the last step of PR 1.
**If it fails:** an umbrella `edge` count other than 2: check Do.1.1
(`sample_a.ex` line 5 is `SampleB.hello()`), then stop and report the
decoded `edge` records. A help golden mismatch: compare the `collect`
entry of `commands/0` with `help.json` option by option. A `phase`
count of 3: Step 2's `extractor.exs` is not in place.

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

  test "triangularize/2 orders the members of a cycle by in-group out-degree minus in-degree" do
    assert DSM.triangularize(
             ["A", "B", "C"],
             [{"A", "B"}, {"B", "A"}, {"B", "C"}, {"C", "A"}]
           ) == %{order: ["A", "C", "B"], groups: [["A", "B", "C"]]}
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
3. Create `lib/gamio/domain/dsm.ex` with exactly this code (Tarjan's
   strongly connected components, then Kahn's order over the
   condensation; inside a cyclic group, members are ordered by in-group
   out-degree minus in-group in-degree, smallest first, then by name, so
   the modules the others depend on come first):

```elixir
defmodule Gamio.DSM do
  @moduledoc """
  DSM triangularization of a directed graph whose vertices are strings.

  An edge `{from, to}` means `from` depends on `to`. The result orders
  dependencies before their dependents and lists the cyclic groups. It is
  a pure function: the same graph, in any input order, gives the same
  result.
  """

  @doc """
  Orders `vertices` so that dependencies come before dependents, and
  returns every strongly connected component with more than one member as
  a sorted list in `groups` (sorted by first member).

  Self-edges, duplicate edges and edges to unknown vertices are ignored.
  Inside a cyclic group, `order` lists the members by in-group out-degree
  minus in-group in-degree (smallest first), then by name.

  ## Examples

      iex> Gamio.DSM.triangularize(["A", "B", "C"], [{"A", "B"}, {"B", "C"}])
      %{order: ["C", "B", "A"], groups: []}

      iex> Gamio.DSM.triangularize(["B", "A"], [{"A", "B"}, {"B", "A"}, {"A", "A"}])
      %{order: ["A", "B"], groups: [["A", "B"]]}
  """
  @spec triangularize([String.t()], [{String.t(), String.t()}]) ::
          %{order: [String.t()], groups: [[String.t()]]}
  def triangularize(vertices, edges) do
    vertices = vertices |> Enum.uniq() |> Enum.sort()
    known = MapSet.new(vertices)

    edges =
      edges
      |> Enum.filter(fn {from, to} ->
        from != to and MapSet.member?(known, from) and MapSet.member?(known, to)
      end)
      |> Enum.uniq()
      |> Enum.sort()

    components =
      vertices
      |> strong_components(adjacency(vertices, edges))
      |> Enum.map(&Enum.sort/1)
      |> Enum.sort()

    groups = Enum.filter(components, &match?([_, _ | _], &1))
    order = components |> condensation_order(edges) |> Enum.flat_map(&layer(&1, edges))
    %{order: order, groups: groups}
  end

  defp adjacency(vertices, edges) do
    empty = Map.new(vertices, &{&1, []})

    edges
    |> Enum.reduce(empty, fn {from, to}, acc -> Map.update!(acc, from, &[to | &1]) end)
    |> Map.new(fn {vertex, targets} -> {vertex, Enum.sort(targets)} end)
  end

  defp strong_components(vertices, adjacency) do
    state = %{
      index: 0,
      indices: %{},
      lowlinks: %{},
      stack: [],
      on_stack: MapSet.new(),
      components: []
    }

    vertices
    |> Enum.reduce(state, fn vertex, acc ->
      if Map.has_key?(acc.indices, vertex), do: acc, else: connect(vertex, adjacency, acc)
    end)
    |> Map.fetch!(:components)
  end

  defp connect(vertex, adjacency, state) do
    state = %{
      state
      | index: state.index + 1,
        indices: Map.put(state.indices, vertex, state.index),
        lowlinks: Map.put(state.lowlinks, vertex, state.index),
        stack: [vertex | state.stack],
        on_stack: MapSet.put(state.on_stack, vertex)
    }

    state = Enum.reduce(Map.fetch!(adjacency, vertex), state, &visit(vertex, &1, adjacency, &2))

    if Map.fetch!(state.lowlinks, vertex) == Map.fetch!(state.indices, vertex) do
      pop_component(vertex, state, [])
    else
      state
    end
  end

  defp visit(vertex, next, adjacency, state) do
    cond do
      not Map.has_key?(state.indices, next) ->
        state = connect(next, adjacency, state)
        lower(state, vertex, Map.fetch!(state.lowlinks, next))

      MapSet.member?(state.on_stack, next) ->
        lower(state, vertex, Map.fetch!(state.indices, next))

      true ->
        state
    end
  end

  defp lower(state, vertex, value) do
    %{state | lowlinks: Map.update!(state.lowlinks, vertex, &min(&1, value))}
  end

  defp pop_component(root, %{stack: [top | rest]} = state, members) do
    state = %{state | stack: rest, on_stack: MapSet.delete(state.on_stack, top)}

    if top == root do
      %{state | components: [[top | members] | state.components]}
    else
      pop_component(root, state, [top | members])
    end
  end

  defp condensation_order(components, edges) do
    owner = for component <- components, member <- component, into: %{}, do: {member, component}

    dependencies =
      edges
      |> Enum.map(fn {from, to} -> {Map.fetch!(owner, from), Map.fetch!(owner, to)} end)
      |> Enum.reject(fn {from, to} -> from == to end)
      |> Enum.uniq()

    remaining =
      Map.new(components, fn component ->
        {component, Enum.count(dependencies, fn {from, _to} -> from == component end)}
      end)

    dependents = Enum.group_by(dependencies, fn {_from, to} -> to end, fn {from, _to} -> from end)
    ready = for {component, 0} <- remaining, do: component
    kahn(Enum.sort(ready), remaining, dependents, [])
  end

  defp kahn([], _remaining, _dependents, done), do: Enum.reverse(done)

  defp kahn([next | ready], remaining, dependents, done) do
    {ready, remaining} =
      dependents
      |> Map.get(next, [])
      |> Enum.reduce({ready, remaining}, &release/2)

    kahn(Enum.sort(ready), remaining, dependents, [next | done])
  end

  defp release(dependent, {ready, remaining}) do
    remaining = Map.update!(remaining, dependent, &(&1 - 1))

    if Map.fetch!(remaining, dependent) == 0 do
      {[dependent | ready], remaining}
    else
      {ready, remaining}
    end
  end

  defp layer([_single] = component, _edges), do: component

  defp layer(component, edges) do
    members = MapSet.new(component)

    inner =
      Enum.filter(edges, fn {from, to} ->
        MapSet.member?(members, from) and MapSet.member?(members, to)
      end)

    Enum.sort_by(component, fn member ->
      out_degree = Enum.count(inner, fn {from, _to} -> from == member end)
      in_degree = Enum.count(inner, fn {_from, to} -> to == member end)
      {out_degree - in_degree, member}
    end)
  end
end
```

   Copy it as written; it is the decision this step carries. Run
   `mix format` on it.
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
**Validate:** `mix test test/gamio/domain/dsm_test.exs test/gamio/domain/centrality_test.exs && mix credo --strict`
**Expect:** Credo's last line reads `found no issues.`; exit 0, `0 failures` (the doctests and the listed tests pass).
**If it fails:** `Gamio.DSM` is given as exact code: compare the file with
Do.3 line by line before anything else. For `Gamio.Centrality`, an edge
`from -> to` adds 1 to `out_degree` of `from` and 1 to `in_degree` of
`to`. Do not change the doctest expectations.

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
    assert finding["metrics"] == %{"count" => 2, "evidence_total" => 3}
    assert finding["rationale"] == "A rationale."

    assert finding["evidence"] == [
             %{"file" => "a.ex", "line" => 5},
             %{"file" => "a.ex", "line" => nil},
             %{"file" => "b.ex", "line" => 2}
           ]
  end

  test "new/7 keeps the first 20 evidence entries and counts them all" do
    evidence = for line <- 25..1//-1, do: %{"file" => "a.ex", "line" => line}
    finding = Finding.new("id", "low", "Title", "Subject", %{}, evidence, "Reason")

    assert length(finding["evidence"]) == 20
    assert hd(finding["evidence"]) == %{"file" => "a.ex", "line" => 1}
    assert List.last(finding["evidence"]) == %{"file" => "a.ex", "line" => 20}
    assert finding["metrics"] == %{"evidence_total" => 25}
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
   - `@callback run(run_data(), map()) :: {:ok, [finding()]} | {:error, String.t()}`
     — returns every finding in the analysis's deterministic order. An
     analysis accepts the `"limit"` key in its parameters but never
     applies it: `gamio analyze` applies the limit and reports `total`
     and `truncated` (Step 15). Write this in the callback's `@doc`.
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
   3. `evidence_total` is the length of that sorted list; the kept
      evidence is its first 20 entries (`Enum.take(sorted, 20)`); the
      returned metrics are `Map.put(metrics, "evidence_total",
      evidence_total)`.
   4. Return a map with exactly the string keys `"id"`, `"severity"`,
      `"title"`, `"subject"`, `"metrics"` (with `"evidence_total"`),
      `"evidence"` (the kept list) and `"rationale"`, holding the seven
      arguments in that order.

**Red check:** before Do.3 and Do.4, both test files fail with undefined
modules.
**Validate:** `mix test test/gamio/analysis/analysis_test.exs test/gamio/analysis/finding_test.exs && mix credo --strict`
**Expect:** Credo's last line reads `found no issues.`; exit 0, `0 failures`.
**If it fails:** `behaviour_info/1` returning a different order means the
test's `Enum.sort` is missing; do not change the callback list. An evidence
order difference means the line sort put `nil` first instead of last. A
missing `"evidence_total"` means rule 3 put it on the wrong map.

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

    assert Params.validate_keys(%{"zeta" => 1, "alpha" => 2}, "a.id", ["scope", "limit"]) ==
             {:error,
              ~s{Unknown parameter "alpha" for analysis "a.id". Valid parameters: scope, limit.}}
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
     not in `allowed` returns PA11:
     `{:error, "Unknown parameter \"#{key}\" for analysis \"#{analysis_id}\". Valid parameters: #{Enum.join(allowed, ", ")}."}`
     (`allowed` joined in the order given, not sorted); when every key is
     in `allowed` return `:ok`.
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
**Validate:** `mix test test/gamio/analysis/params_test.exs && mix credo --strict`
**Expect:** Credo's last line reads `found no issues.`; exit 0, `0 failures`.
**If it fails:** a message mismatch means one of PA1–PA11 has a different
word order or punctuation; copy the exact text from §2.6. If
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
**Validate:** `mix test test/support/analysis_data_test.exs && mix format --check-formatted && mix compile --warnings-as-errors && mix test && mix credo --strict`
**Expect:** Credo's last line reads `found no issues.`; the full suite reports `0 failures`. This is the last step of PR 2; exit 0, `1 test, 0 failures`.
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
             "metrics" => %{"loc" => 520, "symbols" => 2, "evidence_total" => 1},
             "evidence" => [%{"file" => "lib/shop/accounts.ex", "line" => 1}],
             "rationale" => "Ranked by lines of code; 520 lines across 2 symbols."
           }

    second = Enum.at(findings, 1)
    assert second["severity"] == "medium"
    assert second["metrics"] == %{"loc" => 210, "symbols" => 2, "evidence_total" => 1}
  end

  test "scope matches the namespace boundary and the limit key is accepted but not applied" do
    assert {:ok, findings} =
             SizeLargestModules.run(AnalysisData.sample(), %{"scope" => "Shop.Accounts"})

    assert Enum.map(findings, & &1["subject"]) ==
             ["Shop.Accounts", "Shop.Accounts.Internal.Cache"]

    assert SizeLargestModules.run(AnalysisData.sample(), %{"scope" => "Shop.Acc"}) ==
             {:ok, []}

    assert {:ok, all} = SizeLargestModules.run(AnalysisData.sample(), %{"limit" => 1})
    assert length(all) == 4
  end

  test "an unknown parameter is refused naming the valid parameters" do
    assert SizeLargestModules.run(AnalysisData.sample(), %{"nope" => 1}) ==
             {:error,
              ~s{Unknown parameter "nope" for analysis "size.largest_modules". Valid parameters: scope, limit.}}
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
               "line_end" => 20,
               "evidence_total" => 1
             },
             "evidence" => [%{"file" => "lib/shop/accounts.ex", "line" => 4}],
             "rationale" => "Cyclomatic complexity 12; 17 lines from line 4 to line 20."
           }

    assert Enum.at(findings, 1)["severity"] == "medium"
    assert Enum.at(findings, 2)["severity"] == "low"
  end

  test "scope, the complexity floor and invalid parameters are enforced" do
    # Shop.Billing.unused/0 has complexity 1, below the floor of 2.
    assert {:ok, findings} =
             ComplexityHotspots.run(AnalysisData.sample(), %{"scope" => "Shop.Billing"})

    assert Enum.map(findings, & &1["subject"]) == ["Shop.Billing.charge/2"]

    assert {:ok, all} = ComplexityHotspots.run(AnalysisData.sample(), %{"limit" => 1})
    assert length(all) == 3

    assert ComplexityHotspots.run(AnalysisData.sample(), %{"nope" => 1}) ==
             {:error,
              ~s{Unknown parameter "nope" for analysis "complexity.hotspots". Valid parameters: scope, limit.}}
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
     `Params.scope/2`; do not parse or apply `limit` (the command does).
     Count symbols per unit from `data["symbols"]` (`"unit"` key); keep
     units whose `"name"` is `Params.in_scope?(name, scope)`; sort by
     `{-loc, name}`. Build one finding per unit:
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
   - `run/2`: validate keys `["scope", "limit"]`; parse scope; do not
     parse or apply `limit`. Keep symbols whose `"complexity"` is an
     integer greater than or equal to 2 (a function with complexity 1 has
     no branch and is never a hotspot) and whose `"unit"` is
     `Params.in_scope?(unit, scope)`. Sort by
     `{-complexity, -loc, unit, name, arity_or_minus_one, kind}`. Label each symbol `"#{unit}.#{name}/#{arity}"` when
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
**Validate:** `mix test test/gamio/analysis/size_largest_modules_test.exs test/gamio/analysis/complexity_hotspots_test.exs && mix credo --strict`
**Expect:** Credo's last line reads `found no issues.`; exit 0, `0 failures`.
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
             "metrics" => %{
               "in_degree" => 1,
               "out_degree" => 2,
               "degree" => 3,
               "evidence_total" => 4
             },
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

    assert hd(findings)["metrics"] == %{
             "in_degree" => 1,
             "out_degree" => 1,
             "degree" => 2,
             "evidence_total" => 2
           }

    assert {:ok, [only]} =
             CouplingHubs.run(AnalysisData.sample(), %{"scope" => "Shop.Billing"})

    assert only["subject"] == "Shop.Billing"
    assert only["metrics"] == %{
             "in_degree" => 1,
             "out_degree" => 2,
             "degree" => 3,
             "evidence_total" => 4
           }
  end

  test "invalid parameters are refused with exact messages" do
    assert CouplingHubs.run(AnalysisData.sample(), %{"edge_kinds" => ["bogus"]}) ==
             {:error,
              ~s{Unknown edge kind "bogus" for analysis "coupling.hubs". Declared edge kinds: macro, remote_call.}}

    assert CouplingHubs.run(AnalysisData.sample(), %{"nope" => 1}) ==
             {:error,
              ~s{Unknown parameter "nope" for analysis "coupling.hubs". Valid parameters: scope, edge_kinds, limit.}}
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

  test "lists each cyclic group with members, suggested layering, break edges and edge evidence" do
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
                 "layering" => ["Shop.Accounts", "Shop.Billing"],
                 "break_edges" => [
                   %{
                     "from" => "Shop.Accounts",
                     "to" => "Shop.Billing",
                     "kind" => "remote_call",
                     "file" => "lib/shop/accounts.ex",
                     "line" => 8
                   }
                 ],
                 "break_edges_total" => 1,
                 "evidence_total" => 3
               },
               "evidence" => [
                 %{"file" => "lib/shop/accounts.ex", "line" => 8},
                 %{"file" => "lib/shop/billing.ex", "line" => 6},
                 %{"file" => "lib/shop/billing.ex", "line" => 7}
               ],
               "rationale" =>
                 "These 2 modules form a cycle. Suggested layering (dependencies first): Shop.Accounts, Shop.Billing. Removing the 1 reference(s) in break_edges, each from an earlier module to a later one, breaks the cycle."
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
     `data["edge_kinds"] |> Enum.map(& &1["name"])`; do not parse or apply
     `limit` (the command does). Vertices are all unit names from
     `data["units"]`. Keep edges
     whose `"kind"` is in the chosen kinds, whose `"from_unit"` and
     `"to_unit"` are both vertices, and whose endpoints differ. Call
     `Gamio.Centrality.degree_centrality(vertices, pairs)` where pairs
     are `{from_unit, to_unit}` from the kept edges. Keep vertices whose
     name is `Params.in_scope?(name, scope)` and whose `degree > 0`; sort
     by `{-degree, name}`. For each vertex, incident edges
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
     scope and edge kinds against declared names; do not parse or apply
     `limit`. Vertices are all unit names; keep edges with chosen kind,
     both endpoints in vertices, endpoints distinct. Call
     `Gamio.DSM.triangularize(vertices, pairs)` where pairs are
     `{from_unit, to_unit}` of the kept edges. For each cyclic group in
     `groups` (already sorted), when any member satisfies
     `Params.in_scope?(member, scope)`, build one finding, in group order:
     1. `members` is the group (already sorted ascending).
     2. `layering` is the DSM `order` filtered to the group's members,
        preserving `order` (do not re-sort it).
     3. Inner edges are the kept edges whose `"from_unit"` and `"to_unit"`
        are both in the group. Evidence is their `"file"`/`"line"` pairs,
        passed to `Finding.new/7`.
     4. Break edges are the inner edges whose `"from_unit"` comes before
        their `"to_unit"` in `layering`. Map each to
        `%{"from" => from_unit, "to" => to_unit, "kind" => kind, "file" =>
        file, "line" => line}`, uniq, sort by
        `{from, to, kind, file, line_sort}` (`line_sort` as in
        `Finding.new/7`); `break_edges_total` is the length;
        `break_edges` is the first 20.
     5. Build id `"coupling.cycles:" <> Enum.join(members, ",")`, title
        `"Dependency cycle"`, subject `Enum.join(members, ", ")`, metrics
        `%{"size" => length(members), "members" => members, "layering" =>
        layering, "break_edges" => break_edges, "break_edges_total" =>
        break_edges_total}`, rationale `"These #{length(members)} modules
        form a cycle. Suggested layering (dependencies first):
        #{Enum.join(layering, ", ")}. Removing the #{break_edges_total}
        reference(s) in break_edges, each from an earlier module to a
        later one, breaks the cycle."`, severity `"high"` when size >= 5,
        `"medium"` when size >= 3, else `"low"`.
     Return `{:ok, findings}`.

**Red check:** before Do.3 and Do.4, both test files fail with undefined
modules.
**Validate:** `mix test test/gamio/analysis/coupling_hubs_test.exs test/gamio/analysis/coupling_cycles_test.exs && mix format --check-formatted && mix compile --warnings-as-errors && mix test && mix credo --strict`
**Expect:** Credo's last line reads `found no issues.`; the full suite reports `0 failures`. This is the last step of PR 3; exit 0, `0 failures`.
**If it fails:** if hub evidence is missing a duplicate edge line or has
unrelated edges, filter incident edges by the vertex before passing them
to `Finding.new/7`. If a cycle finding's layering is wrong, filter the
DSM `order` list for the group's members instead of re-sorting them. If
`break_edges` is empty, the comparison of positions in `layering` is
reversed: a break edge goes from an earlier module to a later one.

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

  test "ranks modules by compile-connected dependents" do
    assert {:ok, findings} = CouplingCompileTimeChains.run(AnalysisData.sample(), %{})

    assert Enum.map(findings, & &1["subject"]) == [
             "Shop.Ledger",
             "Shop.Accounts",
             "Shop.Accounts.Internal.Cache"
           ]

    assert hd(findings) == %{
             "id" => "coupling.compile_time_chains:Shop.Ledger",
             "severity" => "low",
             "title" => "Wide compile-time dependency",
             "subject" => "Shop.Ledger",
             "metrics" => %{"affected" => 3, "direct" => 1, "evidence_total" => 2},
             "evidence" => [
               %{"file" => "lib/shop/accounts.ex", "line" => 9},
               %{"file" => "lib/shop/billing.ex", "line" => 7}
             ],
             "rationale" =>
               "Changing Shop.Ledger recompiles 3 modules, itself included; 1 module(s) reference it directly at compile time."
           }

    assert Enum.at(findings, 1)["metrics"] == %{
             "affected" => 2,
             "direct" => 1,
             "evidence_total" => 1
           }

    # Shop.Billing references Shop.Accounts at compile time (macro) and
    # Shop.Accounts reaches the cache at runtime through Shop.Billing.
    cache = Enum.at(findings, 2)
    assert cache["metrics"] == %{"affected" => 2, "direct" => 0, "evidence_total" => 1}
    assert cache["evidence"] == [%{"file" => "lib/shop/billing.ex", "line" => 7}]
  end

  test "only included compile-time kinds start a chain and scope selects subjects" do
    assert CouplingCompileTimeChains.run(AnalysisData.sample(), %{"edge_kinds" => ["remote_call"]}) ==
             {:ok, []}

    assert {:ok, macro_findings} =
             CouplingCompileTimeChains.run(AnalysisData.sample(), %{"edge_kinds" => ["macro"]})

    assert Enum.map(macro_findings, & &1["subject"]) == ["Shop.Ledger", "Shop.Accounts"]

    assert {:ok, scoped} =
             CouplingCompileTimeChains.run(AnalysisData.sample(), %{"scope" => "Shop.Accounts"})

    assert Enum.map(scoped, & &1["subject"]) == ["Shop.Accounts", "Shop.Accounts.Internal.Cache"]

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
             "whose compile_time is true start a recompile"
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
                 "language" => "elixir",
                 "evidence_total" => 0
               },
               "evidence" => [],
               "rationale" =>
                 "Group web depends on shop (dependency), which is neither an external group nor listed in allowed. The dependency is declared in the build file of group web, at path apps/web."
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
     Params.edge_kinds_meta("Edge kinds to include; default: every kind the
     run declares. Only included kinds whose compile_time is true start a
     recompile; every included kind carries it on."),
     Params.limit_meta(10)]}`. The description is one line of text in
     the code; it is wrapped here only for reading.
   - `run/2`: validate keys `["scope", "edge_kinds", "limit"]`; parse
     scope; parse `edge_kinds` against declared names; do not parse or
     apply `limit`. This follows Mix's "compile-connected" rule: a module
     A recompiles when X changes if A has a compile-time reference to some
     module B and B reaches X through zero or more references of any kind.
     1. Compile kinds are the parsed kinds whose `data["edge_kinds"]`
        record has `"compile_time" == true`.
     2. Vertices are all unit names. Kept edges are the edges whose kind
        is a parsed kind, whose endpoints are both vertices and differ.
        Compile edges are the kept edges whose kind is a compile kind.
     3. Build `incoming`, a map from each `to_unit` to the list of
        `from_unit` of the kept edges.
     4. For every vertex X: `reach` is the set of X plus every vertex that
        reaches X, found by following `incoming` from X until no new
        vertex appears. `chain_edges` are the compile edges whose
        `"to_unit"` is in `reach`. `affected` is the size of the set
        `{X}` united with the `"from_unit"` of every chain edge. `direct`
        is the number of distinct `"from_unit"` of compile edges whose
        `"to_unit"` is X.
     5. Keep vertices with `affected > 1` and
        `Params.in_scope?(name, scope)` (compute `reach` over the whole
        graph first, then filter by scope); sort by `{-affected, name}`.
     6. Evidence is the `"file"`/`"line"` pairs of `chain_edges`. Build
        id `"coupling.compile_time_chains:" <> name`, title
        `"Wide compile-time dependency"`, subject `name`, metrics
        `%{"affected" => affected, "direct" => direct}`, rationale
        `"Changing #{name} recompiles #{affected} modules, itself
        included; #{direct} module(s) reference it directly at compile
        time."`, severity `"high"` when affected >= 10, `"medium"` when
        affected >= 5, else `"low"`. Return `{:ok, findings}`.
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
     names; do not parse or apply `limit`. External group names are the names of
     groups whose `"external"` equals `true`. Keep group edges whose
     `"from"` is `Params.in_scope?(from, scope)`. An edge is allowed when
     its `"to"` is in external names or when `allowed[from]` is a list
     containing `"to"`. Build findings for the rest: id
     `"boundaries.cross_app:#{from}->#{to}:#{kind}"`, title
     `"Cross-application dependency"`, subject `"#{from} -> #{to}"`,
     metrics `%{"from" => from, "to" => to, "kind" => kind, "language" =>
     language}`, evidence `[]`, rationale `"Group #{from} depends on #{to}
     (#{kind}), which is neither an external group nor listed in
     allowed. The dependency is declared in the build file of group
     #{from}, at path #{path}."` where `path` is the `"path"` of the
     `data["groups"]` record named `from` (design rule 7: a finding
     without a source location names its evidence in `rationale`),
     severity `"high"`. Sort by `{from, to, kind, language}`; return
     `{:ok, findings}`.

**Red check:** before Do.3 and Do.4, both test files fail with undefined
modules.
**Validate:** `mix test test/gamio/analysis/coupling_compile_time_chains_test.exs test/gamio/analysis/boundaries_cross_app_test.exs && mix credo --strict`
**Expect:** Credo's last line reads `found no issues.`; exit 0, `0 failures`.
**If it fails:** if the compile-time test finds `Shop.Accounts` first, the
sort key dropped the negative `-affected` or the scope filter ran before
counting affected; compute `reach` over the full graph, then filter
subjects by scope. If `Shop.Accounts.Internal.Cache` is missing, `reach`
followed only compile edges; it follows every kept edge. If a cross-app edge to an external target is flagged,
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
               "metrics" => %{
                 "leaks" => 1,
                 "callers" => 1,
                 "namespace" => "Shop.Accounts",
                 "evidence_total" => 1
               },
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
    assert finding["metrics"] == %{
             "leaks" => 1,
             "callers" => 1,
             "namespace" => "Foo",
             "evidence_total" => 1
           }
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
               "complexity" => 12,
               "evidence_total" => 1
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

    assert {:ok, all} = HygieneUndocumentedPublic.run(sample, %{"limit" => 1})
    assert length(all) == 2

    assert HygieneUndocumentedPublic.run(sample, %{"nope" => 1}) ==
             {:error,
              ~s{Unknown parameter "nope" for analysis "hygiene.undocumented_public". Valid parameters: scope, limit.}}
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
     parse internal segment default `"Internal"`; do not parse or apply
     `limit`.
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
     leaks >= 2, else `"low"`. Sort targets by `{-leaks, target}`; return
     `{:ok, findings}`.
4. Create `lib/gamio/analysis/hygiene_undocumented_public.ex` defining
   `Gamio.Analysis.HygieneUndocumentedPublic` with `@behaviour
   Gamio.Analysis`, `@moduledoc` and `@impl true` callbacks:
   - `id/0` returns `"hygiene.undocumented_public"`; `languages/0` returns
     `["*"]`; `describe/0` returns
     `%{"question" => "Which public functions have no documentation or
     spec?", "parameters" => [Params.scope_meta(),
     Params.limit_meta(100)]}`.
   - `run/2`: validate keys `["scope", "limit"]`; parse scope; do not
     parse or apply `limit`. Keep symbols whose `"public"` is `true`, whose `"unit"`
     satisfies `Params.in_scope?(unit, scope)`, and where `"documented"`
     is `false` or `"specced"` is `false`. Sort by
     `{unit, file, line_start, name, arity_or_minus_one, kind}`. Build label with the same arity rule as complexity hotspots.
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
**Validate:** `mix test test/gamio/analysis/boundaries_namespace_leaks_test.exs test/gamio/analysis/hygiene_undocumented_public_test.exs && mix credo --strict`
**Expect:** Credo's last line reads `found no issues.`; exit 0, `0 failures`.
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
             "metrics" => %{"loc" => 4, "complexity" => 3, "evidence_total" => 1},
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
     scope; parse edge kinds against declared names; do not parse or
     apply `limit`. Build the referenced-symbol set from selected edges whose
     `"from_unit"` differs from `"to_unit"` and whose `"to_symbol"` is a
     map: each entry is `{edge["to_unit"], to_symbol["name"],
     to_symbol["arity"]}`. Keep public symbols
     (`symbol["public"] == true`) whose `"unit"` satisfies
     `Params.in_scope?(unit, scope)` and whose
     `{unit, name, arity}` is not in the referenced set. Sort by
     `{unit, file, line_start, name, arity_or_minus_one, kind}`. Build label with the same arity rule as complexity hotspots;
     id `"hygiene.dead_candidates:" <> label`; severity `"low"`; title
     `"Public function with no inbound reference"`; subject label;
     metrics `%{"loc" => loc, "complexity" => complexity}`; evidence
     `[%{"file" => symbol["file"], "line" => symbol["line_start"]}]`;
     rationale `"No recorded edge targets this public symbol from another
     unit."`. Return `{:ok, findings}`.

**Red check:** before Do.3, the test file fails with an undefined module.
**Validate:** `mix test test/gamio/analysis/hygiene_dead_candidates_test.exs && mix format --check-formatted && mix compile --warnings-as-errors && mix test && mix credo --strict`
**Expect:** Credo's last line reads `found no issues.`; the full suite reports `0 failures`. This is the last step of PR 4; exit 0, `0 failures`.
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
          {"name": "edge_kinds", "type": "array of strings", "required": false, "default": null, "description": "Edge kinds to include; default: every kind the run declares. Only included kinds whose compile_time is true start a recompile; every included kind carries it on."},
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
**Validate:** `mix test test/gamio/analysis/catalog_test.exs test/gamio/commands/describe_test.exs && mix credo --strict`
**Expect:** Credo's last line reads `found no issues.`; exit 0, `0 failures`.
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
   3. Pass every binary column value through `String.replace_invalid/1`
      before it goes into a map, so invalid UTF-8 in the store becomes
      U+FFFD and `Jason.encode!/1` never raises on data. Integers,
      booleans and `nil` pass unchanged.
   4. Return `{:ok, %{"languages" => ..., "units" => ..., "symbols" =>
      ..., "edges" => ..., "edge_kinds" => ..., "groups" =>
      ..., "group_edges" => ...}}` when every query succeeds. When any
      query returns `{:error, reason}` close the connection and return
      `{:error, "The query failed: #{format(reason)}."}` where
      `format(reason)` is the binary reason as-is or `inspect(reason)` for
      other terms.

**Red check:** before Do.3–Do.5, the new reader tests fail with `undef`.
**Validate:** `mix test test/gamio/store/sqlite/reader_test.exs && mix credo --strict`
**Expect:** Credo's last line reads `found no issues.`; exit 0, `0 failures`.
**If it fails:** a `%{"arity" => nil}` mismatch on `from_symbol` means the
nil-name rule built a map instead of returning `nil`; a false `"specced"`
for `nil` means the three-case mapping collapsed `nil` into `false`.
Check the exact `ORDER BY` clauses if the second `analysis_data/2` call is
unequal to the first.

### Step 15 — The analyze command, Go fixture and coupling-cycles golden

**Covers:** AC1, AC2, AC3, AC4, AC5, AC6, AC9 (output), AC10

**Files:**
- create `lib/gamio/commands/analyze.ex`
- edit `lib/gamio/api.ex` — alias, dispatch clause, moduledoc command list and the `analyze` entry of `commands/0`
- edit `test/golden/help.json` — add the `analyze` entry
- edit `test/gamio/api_test.exs` — the expected command-name list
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
          "layering": ["SampleA", "SampleB"],
          "break_edges": [
            {"from": "SampleA", "to": "SampleB", "kind": "remote_call", "file": "apps/sample_a/lib/sample_a.ex", "line": 5}
          ],
          "break_edges_total": 1,
          "evidence_total": 2
        },
        "evidence": [
          {"file": "apps/sample_a/lib/sample_a.ex", "line": 5},
          {"file": "apps/sample_b/lib/sample_b.ex", "line": 5}
        ],
        "rationale": "These 2 modules form a cycle. Suggested layering (dependencies first): SampleA, SampleB. Removing the 1 reference(s) in break_edges, each from an earlier module to a later one, breaks the cycle."
      }
    ],
    "total": 1,
    "truncated": false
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
                 "layering" => ["Shop.Accounts", "Shop.Inventory", "Shop.Billing"],
                 "break_edges" => [
                   %{
                     "from" => "Shop.Accounts",
                     "to" => "Shop.Billing",
                     "kind" => "remote_call",
                     "file" => "lib/shop/accounts.ex",
                     "line" => 7
                   }
                 ],
                 "break_edges_total" => 1,
                 "evidence_total" => 4
               },
               "evidence" => [
                 %{"file" => "lib/shop/accounts.ex", "line" => 7},
                 %{"file" => "lib/shop/billing.ex", "line" => 1},
                 %{"file" => "lib/shop/billing.ex", "line" => 6},
                 %{"file" => "lib/shop/inventory.ex", "line" => 5}
               ],
               "rationale" =>
                 "These 3 modules form a cycle. Suggested layering (dependencies first): Shop.Accounts, Shop.Inventory, Shop.Billing. Removing the 1 reference(s) in break_edges, each from an earlier module to a later one, breaks the cycle."
             }
           ]

    assert data["total"] == 1
    assert data["truncated"] == false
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
    assert Enum.sort(Map.keys(data)) == ["analysis", "findings", "run_id", "total", "truncated"]
    assert data["total"] == 4
    assert data["truncated"] == false
    assert data["findings"] != []

    for finding <- data["findings"] do
      assert Enum.sort(Map.keys(finding)) ==
               ["evidence", "id", "metrics", "rationale", "severity", "subject", "title"]

      assert is_integer(finding["metrics"]["evidence_total"])
    end
  end

  test "the limit parameter caps findings and reports total and truncated" do
    {dir, db} = seed()

    assert {:ok, %{data: data}} =
             call(db, dir, ["size.largest_modules"], %{"run" => "1", "params" => ~s({"limit":1})})

    assert Enum.map(data["findings"], & &1["subject"]) == ["Shop.Accounts"]
    assert data["total"] == 4
    assert data["truncated"] == true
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
             {:error,
              ~s{Unknown parameter "nope" for analysis "size.largest_modules". Valid parameters: scope, limit.}}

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
      run["id"])`. Call `module.run(data, params)`; on `{:error, message}`
      return `{:error, message}`.
   9. On `{:ok, findings}`, apply the limit: `default` is the `"default"`
      of the entry named `"limit"` in `module.describe()["parameters"]`,
      or `100` when no such entry exists; add the clause
      `{:ok, limit} <- Params.limit(params, id, default)` to the command's
      `with` chain (its error is PA3, returned as is). Return `{:ok, %{data: %{"run_id" => run["id"], "analysis"
      => id, "findings" => Enum.take(findings, limit), "total" =>
      length(findings), "truncated" => length(findings) > limit},
      warnings: []}}`.
6. Edit `lib/gamio/api.ex`: add `Analyze` to the command alias list; add a
   `"analyze"` dispatch clause with the same `cwd` check and
   `Analyze.run(args, opts, @adapters)` call as the existing `"describe"`
   clause, placed directly before it. The `@moduledoc` change is in Do.7.
7. In `lib/gamio/api.ex`, add the `analyze` entry as the first element of
   the list in `commands/0` (before the `collect` entry), exactly as below.
   It uses feature 003's private helpers; its options are in name order
   and equal the allowed list of Do.5.1:

```elixir
      command(
        "analyze",
        "Run one analysis from the catalog and return its findings with file and line evidence.",
        "gamio analyze ID [--params JSON] [--format json] [--run ID] [--db PATH]",
        [
          db_option(),
          option("format", "json", "json", "Output format; only json in this version."),
          option(
            "params",
            "JSON",
            "{}",
            "Analysis parameters as a JSON object; gamio describe lists each analysis's parameters."
          ),
          run_option()
        ]
      ),
```

   Add this object as the first element of the `"commands"` array of
   `test/golden/help.json` (before the `collect` object):

```json
      {
        "name": "analyze",
        "summary": "Run one analysis from the catalog and return its findings with file and line evidence.",
        "usage": "gamio analyze ID [--params JSON] [--format json] [--run ID] [--db PATH]",
        "options": [
          {"name": "db", "value": "PATH", "default": "<cwd>/.gamio/facts.db", "description": "The store file."},
          {"name": "format", "value": "json", "default": "json", "description": "Output format; only json in this version."},
          {"name": "params", "value": "JSON", "default": "{}", "description": "Analysis parameters as a JSON object; gamio describe lists each analysis's parameters."},
          {"name": "run", "value": "ID", "default": "newest", "description": "The run to read; gamio runs lists them."}
        ]
      },
```

   In `test/gamio/api_test.exs`, in the test
   `"help lists every command sorted by name"`, replace the expected list
   `["collect", "describe", "find", "graph", "help", "ingest", "module", "query", "runs"]`
   with
   `["analyze", "collect", "describe", "find", "graph", "help", "ingest", "module", "query", "runs"]`.
   In the `@moduledoc` of `lib/gamio/api.ex`, replace
   `All commands are registered: collect, describe, find, graph, help, ingest, module, query and runs;`
   with
   `All commands are registered: analyze, collect, describe, find, graph, help, ingest, module, query and runs;`.
   Run `mix test test/gamio/api_test.exs test/gamio/interface/cli_test.exs`.
8. Format every edited file.

**Red check:** before Do.5, `mix test test/gamio/commands/analyze_test.exs`
fails because `Gamio.API` answers the unknown-command message for
`"analyze"`.
**Validate:** `mix test test/gamio/commands/analyze_test.exs && mix test && mix credo --strict`
**Expect:** exit 0; the analyze file reports `10 tests, 0 failures`; the
full suite reports `0 failures` (the help golden includes `analyze`);
Credo's last line reads `found no issues.`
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
**Expect:** exit 0 on every command; `mix test` reports `0 failures`;
Credo's last line reads `found no issues.`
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
Each edit below names the text to find by its first words, as features
002 and 003 left it. If one of them is not in the file, stop and report
the nearest lines; do not reword anything else.
1. Run `mix test` and note the number `NNN` of tests in the summary line;
   run `mix test --cover` and note the `Total` percentage `NN.NN` and
   today's date `YYYY-MM-DD` for the substitutions below.
2. In §1's current-state table:
   - replace
     `| Elixir extractor (source, BEAM and app phases) | built |`
     with
     `| Elixir extractor (source, BEAM, app and cross-reference phases) | built |`;
   - replace
     `| Cross-references and coupling analyses (\`analyze\`) | not started |`
     with
     `| Cross-references and coupling analyses (\`analyze\`) | built |`.
3. In §1, replace the whole bullet that starts with `- Last reconciled:`
   (all its lines) with one line:
   `- Last reconciled: YYYY-MM-DD, after feature 004 (cross-references and the coupling analyses).`

4. In §3 "Domain", in the bullet that starts with
   ``- `Gamio.Commands.Collect`, `Gamio.Commands.Ingest`, `Gamio.Commands.Runs`,``
   replace the text ``  `Gamio.Commands.Module`, `Gamio.Commands.Graph` — one module per command,``
   with ``  `Gamio.Commands.Module`, `Gamio.Commands.Graph`, `Gamio.Commands.Analyze` — one module per command,``.
5. In §3 "Ports", after the `Gamio.Analysis` bullet paragraph (it starts
   ``- `Gamio.Analysis` — the behaviour every catalog analysis implements:``
   and ends `(feature 004).`), add these two bullets:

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

   Then replace the feature-003 `Gamio.Analysis.Catalog` bullet (the line
   that starts ``- `Gamio.Analysis.Catalog` — lists the analyses matching``)
   with exactly:

```
- `Gamio.Analysis.Catalog` — lists the analyses applicable to a run's
  languages (the nine for an elixir run; entries carry id, question,
  parameters and languages) and fetches one analysis module by id. File:
  `lib/gamio/analysis/catalog.ex` (feature 004).
```
6. In §3 "Ports", replace the `Gamio.Ports.FactStore` bullet text
   `module dossiers and graph views with collapsed edges).`
   with
   `module dossiers, graph views with collapsed edges and analysis data snapshots).`
7. In §5 "Elixir specifics", replace the whole Jason bullet (it begins
   `- Jason is called in exactly` and ends at the end of that bullet)
   with:

```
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
```

8. In §6's command-surface table:
   - in the `collect` row, replace the text `source,beam,groups` with
     `source,beam,groups,xref` (only that text; if it is not there, stop
     and report);
   - replace the whole row that starts with ``| `analyze` |`` with:
     ``| `analyze` | Run one analysis from the catalog | `id`, `params` (JSON object; `limit` among them), `format` (json only), `run` | Findings with evidence (at most 20 per finding, with `metrics.evidence_total`), plus `total` and `truncated` |``
9. In §7, replace the coverage figure in the sentence that contains
   `mix test --cover`, ` on ` and a date (written by feature 003 as
   `NN.NN% on YYYY-MM-DD`) with the `Total` percentage and date read in
   Do.1. Replace the sentence that starts with `Today's suite:` up to the
   end of its golden-file list with:

```
Today's suite: NNN tests under `test/gamio/` and `test/support/`, plus the
golden files `test/golden/cli_unknown_command.json`, `test/golden/help.json`, `test/golden/describe.json`, `test/golden/find.json`, `test/golden/graph.json`, `test/golden/module.json`, `test/golden/query.json`, `test/golden/elixir_single.jsonl` and `test/golden/analyze_coupling_cycles.json`, compared after decoding;
```

   where `NNN` is the test count read in Do.1. Keep the rest of that
   paragraph after the golden-file list unchanged.
10. In §8, in the "Running the target's build" bullet, after the sentence
    ending `says so in its \`phase\` records.`, add on the same paragraph:
    `The xref phase recompiles the project with the public compiler tracer and records that in its phase message.`

**Validate:** `grep -n "Cross-references and coupling analyses.*built" .opencode/docs/architecture.md && grep -n "Elixir extractor (source, BEAM, app and cross-reference phases) | built" .opencode/docs/architecture.md && grep -n "Gamio.Commands.Analyze" .opencode/docs/architecture.md && grep -n "Gamio.Analysis.Finding" .opencode/docs/architecture.md && grep -n "analysis data snapshots" .opencode/docs/architecture.md && grep -n "Jason is called in exactly seven modules" .opencode/docs/architecture.md && grep -n "source,beam,groups,xref" .opencode/docs/architecture.md && grep -n "analyze_coupling_cycles.json" .opencode/docs/architecture.md && grep -n "xref phase recompiles the project" .opencode/docs/architecture.md && mix format --check-formatted && mix compile --warnings-as-errors && mix test && mix credo --strict`
**Expect:** Credo's last line reads `found no issues.`; the full suite reports `0 failures`. This is the last step of PR 5; every grep prints at least one line and the command exits 0.
**If it fails:** stop and report the surrounding lines that differ; do not
reword architecture beyond the edits above.

## 5. Final validation

Run every check in order after the last step. All must pass. Paste the
summary line of each.

| # | Command | Expect |
| --- | --- | --- |
| 1 | `mix format --check-formatted` | exit 0 |
| 2 | `mix credo --strict` | exit 0; the last line reads `found no issues.` |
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
| 17 | `./gamio help \| grep -c '"name":"analyze"'` | prints `1` (the help document lists `analyze`) |

Acceptance criteria. Each one must be proven by a check that passed. Same
mapping as the product doc §3, with the exact commands.

| AC | Proven by | Command | Expect |
| --- | --- | --- | --- |
| AC1 | `Gamio.Commands.AnalyzeTest` "collect then analyze coupling.cycles succeeds on a generated app and an umbrella without Gamio", `Gamio.Extract.BuiltinElixirTest` "xref phase records the edge kinds and each kind of cross-reference with file and line" and `Gamio.Commands.CollectTest` "phases xref implies source and groups and stores the umbrella's cross-app edges" | `mix test test/gamio/commands/analyze_test.exs test/gamio/extract/builtin_elixir_test.exs test/gamio/commands/collect_test.exs` | exit 0 |
| AC2 | `Gamio.Analysis.CouplingCyclesTest` "lists each cyclic group with members, suggested layering, break edges and edge evidence" and `Gamio.Commands.AnalyzeTest` "coupling.cycles returns cycle findings with evidence on the exploration store" | `mix test test/gamio/analysis/coupling_cycles_test.exs test/gamio/commands/analyze_test.exs` | exit 0 |
| AC3 | `Gamio.Commands.AnalyzeTest` "umbrella fixture coupling.cycles matches the golden file" | `mix test test/gamio/commands/analyze_test.exs` | exit 0 |
| AC4 | `Gamio.Commands.AnalyzeTest` "an unknown analysis id names the id and the valid analyses" | `mix test test/gamio/commands/analyze_test.exs` | exit 0 |
| AC5 | `Gamio.Analysis.CatalogTest` "each analysis returns findings with the seven required fields on the sample", `Gamio.Analysis.FindingTest` "new/7 builds the seven required fields and sorts unique evidence" and "new/7 keeps the first 20 evidence entries and counts them all", and `Gamio.Commands.AnalyzeTest` "the limit parameter caps findings and reports total and truncated" | `mix test test/gamio/analysis/catalog_test.exs test/gamio/analysis/finding_test.exs test/gamio/commands/analyze_test.exs` | exit 0 |
| AC6 | `Gamio.Analysis.CatalogTest` "each analysis returns identical findings when run twice on the sample" and the ordering assertions in the nine analysis test files | `mix test test/gamio/analysis` | exit 0 |
| AC7 | `Gamio.Analysis.ParamsTest` "in_scope?/2 matches a namespace and its dotted children only" and scope tests in the analysis test files | `mix test test/gamio/analysis/params_test.exs test/gamio/analysis` | exit 0 |
| AC8 | `Gamio.DSMTest` and `Gamio.CentralityTest` (each calling `doctest`) | `mix test test/gamio/domain/dsm_test.exs test/gamio/domain/centrality_test.exs` | exit 0 |
| AC9 | `Gamio.Commands.DescribeTest` "plain describe lists every table, the run's edge kinds and the analysis catalog", its topic test and golden; `Gamio.Analysis.CatalogTest` list/fetch tests; the help golden with the `analyze` entry | `mix test test/gamio/commands/describe_test.exs test/gamio/analysis/catalog_test.exs && ./gamio help \| grep -c '"name":"analyze"'` | exit 0; the grep prints `1` |
| AC10 | `Gamio.Commands.AnalyzeTest` "a language-specific analysis fails on a run of another language naming its languages" | `mix test test/gamio/commands/analyze_test.exs` | exit 0 |
