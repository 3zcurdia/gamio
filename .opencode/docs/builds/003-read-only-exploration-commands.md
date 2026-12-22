# Build: 003 — Read-only exploration commands

**Product doc:** `.opencode/docs/features/003-read-only-exploration-commands.md`
**Planned:** 2026-12-21 at commit 07b46ad
**Steps:** 18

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

Give an AI agent and its owner five read-only commands — `describe`, `query`,
`find`, `module` and `graph` — that explore one collected run of a project's
facts and answer in the standard JSON document without writing a byte to the
store. Every command reads the newest run by default or an explicit `--run`
id, refuses writes, and returns deterministic data, optionally with Mermaid
text for `graph`.

### 2.2 Read before step 1

- `lib/gamio/commands/runs.ex` — nearest existing read command: the
  `Options.validate/3` allowed-keys call, the `with` chain, `context/2`'s
  default db path `<cwd>/.gamio/facts.db`, limit parsing, the `oN` error
  helpers and the `{:ok, %{data: data, warnings: []}}` return.
- `test/gamio/commands/runs_test.exs` — command test style: seeding with
  `Writer.write_run/3` and `Gamio.Facts.parse/1`, `Sandbox.tmp_dir/0`,
  `on_exit` removal, exact-message assertions and calling `Gamio.API.run/3`.
- `lib/gamio/store/sqlite/reader.ex` — existing read-only reader pattern:
  `SQLite.open_readonly/1`, the private `query/3` helper
  (`prepare`/`bind`/`fetch_all`/`release`), `table?/2`, string-key row maps
  and closing the connection on every path.
- `lib/gamio/store/sqlite.ex` — `open_readonly/1`, `open_write/1`,
  `close/1` and the existing S1–S4 store error messages.
- `lib/gamio/ports/fact_store.ex` and `lib/gamio/store/sqlite.ex` — the
  behaviour declaration and `@behaviour`/`@impl true` implementation pattern
  every new read callback follows.
- `lib/gamio/api.ex` — the dispatch clauses, the `"cwd"` check and the
  `@adapters` list the five commands are added to.
- `lib/gamio/interface/cli.ex` — argument splitting, string option keys,
  `CLI.run/1` returning `{json, 0 | 1}` and `CLI.encode/2`; golden tests call
  `CLI.run/1`.
- `lib/gamio/store/sqlite/writer.ex` — the attribute encoding contract that
  `Reader.module_info/4` reconstructs: `unit_attributes` rows carry
  `value_type` in `string`, `integer`, `boolean`, `null`, `json`; scalar
  lists use one row per item with `position`, and nested maps or lists are
  one `json` row.
- `lib/gamio/store/sqlite/schema.ex` — the fourteen tables and their exact
  column names, types and nullability that `Gamio.Query.Schema` describes
  and `Reader` queries.
- `lib/gamio/facts.ex` — the record shapes and `parse/1` used by the test
  helper to read the new fixtures.
- `test/support/sandbox.ex` — `tmp_dir/0` and the other shared helpers.
- `test/golden/cli_unknown_command.json` — golden files are compared after
  decoding with `Jason.decode!/1`.
- `test/fixtures/facts/valid_v1.jsonl` — the hand-written facts-file style.
- `deps/exqlite/lib/exqlite/sqlite3.ex` — the exact API used: `open/2` with
  `mode: :readonly`, `execute/2` returning `:ok | {:error, reason}`,
  `prepare/2`, `columns/2` returning `{:ok, [binary()]}`, `bind/2`,
  `bind_parameter_count/1`, `fetch_all/2`, `release/2`, `close/1`.
  `bind/2` raises `ArgumentError` when the argument count does not match the
  placeholders, so `Reader.query/6` checks `bind_parameter_count/1` before
  binding; `bind/2` converts boolean atoms to the text `"true"`/`"false"`, so
  booleans are converted to 1/0 before binding.
- `.opencode/docs/architecture.md` — sections 4 to 8, quoted in §2.4.
- `.opencode/docs/facts-format.md` — the record fields of the new fixtures.
- `.opencode/docs/features/003-read-only-exploration-commands.md` — the
  product answers this build implements.

### 2.3 Commands

| Purpose | Command | Pass |
| --- | --- | --- |
| Run one test file | `mix test test/gamio/query/guard_test.exs` | exit 0, all tests in the file pass |
| Run all tests | `mix test` | exit 0, summary line reports `0 failures` |
| Lint | `mix credo --strict` | exit 0, no violations |
| Format check | `mix format --check-formatted` | exit 0 |
| Typecheck or build | `mix compile --warnings-as-errors` | exit 0 |
| Fetch dependencies | `mix deps.get` | exit 0 |
| Build escript | `mix escript.build` | exit 0, `./gamio` exists |
| Build docs | `mix docs` | exit 0 |
| Coverage | `mix test --cover` | read the `Total` line; the exit status follows the 90% threshold rule in `architecture.md` §7 |

### 2.4 Conventions

1. **Dependencies point inward.** The five command modules depend on
   `Gamio.FactStore` (through `adapters[:store]`) and pure modules under
   `lib/gamio/query/`, never on `Gamio.Store.SQLite` or `Exqlite`. Tell:
   `grep -rn "Exqlite" lib/gamio/commands lib/gamio/query lib/gamio/render lib/gamio/analysis lib/gamio/ports lib/gamio/facts.ex lib/gamio/api.ex` prints no lines.
2. **Read-only by default.** Every command opens the store with
   `SQLite.open_readonly/1`; only `SELECT` or `WITH ... SELECT` text passes
   `Gamio.Query.Guard.check/1`; values are bound as statement parameters and
   never interpolated into SQL. Temporary views in `Reader.query/6` live
   only in the connection's temporary schema. Tell: the five "leaves the
   store unchanged" tests pass; `grep -rn "System.cmd\|Code.eval_string" lib/gamio/query lib/gamio/render lib/gamio/analysis lib/gamio/commands` prints no lines.
3. **A language-neutral core (rule 15).** No code outside `lib/gamio/extract/`
   and `priv/extractors/` knows a language's syntax, file names or tools;
   language ids and edge kinds are data. Tell:
   `grep -rn "Elixir\|elixir" lib/gamio/query lib/gamio/render lib/gamio/analysis lib/gamio/commands/describe.ex lib/gamio/commands/query.ex lib/gamio/commands/find.ex lib/gamio/commands/module.ex lib/gamio/commands/graph.ex` prints no lines.
4. **No string becomes an atom (rule 11).** No `String.to_atom/1`,
   `String.to_existing_atom/1` or `List.to_atom/1`; option names and values
   stay strings; atoms exist only as literals in the source. Tell:
   `grep -rn "to_atom" lib test/support` prints no lines.
5. **Failures are values (rule 12).** Public functions return `{:ok, value}`
   or `{:error, plain string}`; branch with `with`, `case` and pattern
   matching, never `try`/`rescue`. In the new modules under
   `lib/gamio/query/`, `lib/gamio/render/`, `lib/gamio/analysis/` and
   `lib/gamio/commands/`, and in `Reader.module_info/4`, the only bang calls
   are `Jason.decode!/1` for stored JSON attributes in the store reader and
   `Map.fetch!/2` on graph data inside `Gamio.Render.Mermaid`; test files
   may use bang functions. Tell: `mix credo --strict` and
   `mix compile --warnings-as-errors` are clean, and
   `grep -rn "try do" lib/gamio/query lib/gamio/render lib/gamio/analysis lib/gamio/commands lib/gamio/store` prints no lines.
6. **Jason is called in these six production modules, and no others:**
   `Gamio.Facts`, `Gamio.Store.SQLite.Writer`, `Gamio.Store.SQLite.Reader`,
   `Gamio.Query.Params`, `Gamio.Query.Builder` and `Gamio.Interface.CLI`.
   Test code may call `Jason.decode!/1`. Tell:
   `grep -rln "Jason" lib/gamio --include='*.ex' | sort` lists exactly those six files.
7. **One JSON document, nothing on stdout (rule 4).** Commands and pure
   modules write nothing to stdout; the CLI prints the one encoded map. Tell:
   `grep -rn "IO.puts\|IO.write" lib/gamio/commands lib/gamio/query lib/gamio/render lib/gamio/analysis` prints no lines.
8. **Exqlite is referenced only inside `lib/gamio/store/sqlite/`.** The
   commands call `adapters[:store]`; `Gamio.Store.SQLite` implements every
   `Gamio.FactStore` callback with `@impl true` and delegates to `Reader`.
   Tell: every `Gamio.FactStore` callback has an `@impl true` function in
   `lib/gamio/store/sqlite.ex` and `mix compile --warnings-as-errors` is
   clean.
9. **Pure modules stay pure.** `lib/gamio/query/` and `lib/gamio/render/`
   and `lib/gamio/analysis/` call no `File`, `System`, `Exqlite` or `Mix`
   function; `Gamio.Commands.*` call no `File` or `System` function (`Path`
   is fine). Tell:
   `grep -rn "File\.\|System\.\|Mix\.\|Exqlite" lib/gamio/query lib/gamio/render lib/gamio/analysis lib/gamio/commands` prints no lines.
10. **Every module and public function is documented.** Every module has
    `@moduledoc` (real text, or `@moduledoc false` for internal helpers);
    every public function in `lib/` has `@doc` and `@spec`; atoms are
    lower-case. Tests mirror `lib/`; pure module tests use
    `use ExUnit.Case, async: true`; tests that create files or stores use
    `use ExUnit.Case` without `async: true` and remove temporary directories
    with `on_exit`.
11. **Coverage and formatting.** After writing code in a step, run
    `mix format` on the files listed in that step and no others. Coverage
    (the `Total` line of `mix test --cover`) must not go below the baseline
    recorded in Preconditions; read the `Total` line, not the exit status.
12. **From 001's drifts.** Never write a `~s(...)` sigil around text that
    contains `)`; use `~s{...}` or a double-quoted string. Expected counts
    in a test are derived from the fixture written in the same step. Tests
    never assume `cat` or `git` lives in a particular directory. Do not
    compare `run_id` columns across runs. `Gamio.API` passes the adapters;
    each command computes its db path through `Gamio.Commands.Read`.

### 2.5 Message catalog

Every string below is the exact text; a step that uses one references its
id. Messages with `(...)` in tests use `~s{...}`.

Guard (`Gamio.Query.Guard`):
- SG1 `The SQL statement is empty.`
- SG2 `Only one SQL statement is allowed.`
- SG3 `The SQL statement is not read-only; only SELECT and WITH queries are allowed.`

Params (`Gamio.Query.Params`):
- SP1 `Option --params needs a JSON array of strings, numbers, booleans or null.`

Builder (`Gamio.Query.Builder`):
- SB1 `Unknown entity "ENTITY". Valid entities: edges, groups, symbols, units.`
- SB2 `Option --fields needs a JSON array of field names.`
- SB3 `Option --fields lists field "FIELD" more than once.`
- SB4 `Unknown field "FIELD" for entity "ENTITY".`
- SB5 `Option --where needs a JSON object of field conditions.`
- SB6 `Invalid value for field "FIELD" in --where.`
- SB7 `Unknown operator "OP" in --where; allowed: eq, ne, lt, lte, gt, gte, like, in.`
- SB8 `Operator "like" in --where needs a string value.`
- SB9 `Operator "in" in --where needs a non-empty array of values.`
- SB10 `Option --order needs a JSON array like ["field", "field desc"].`
- SB11 `Invalid order direction "DIR" for field "FIELD"; use asc or desc.`

Read helper (`Gamio.Commands.Read`):
- SR1 `Option --run needs a positive integer.`
- SR2 `Option --limit needs a positive integer no larger than 1000.`
- SR3 `Option --cursor needs a non-negative integer.`
- SR4 `Command "COMMAND" takes no arguments.`
- SR5 `Command "COMMAND" takes one argument: DESCRIPTION.`
- SR6 `Option --NAME needs a positive integer no larger than MAX.` (used for `--depth` with max 3 or 5)

Store (`Gamio.Store.SQLite` and `Gamio.Store.SQLite.Reader`):
- Existing S1 `No store at PATH. Run gamio collect first.`
- Existing S2 `The file at PATH is not a Gamio store.`
- Existing S3 `The store at PATH uses schema version N, newer than this Gamio supports (1).`
- Existing S4 `Cannot open the store at PATH: REASON.`
- SS1 `No runs in the store at PATH. Run gamio collect first.`
- SS2 `The store at PATH has no run ID. Run gamio runs to list them.`
- SS3 `The query expects N parameter(s), got M.`
- SS4 `The query failed: REASON.`
- SS5 `The query returns duplicate column name "NAME".`
- SS6 `Run ID has no unit named "NAME".`
- SS7 `Run ID has units named "NAME" in several languages: LANGS.`
- SS8 `Run ID has no group named "NAME".`
- SS9 `Unknown edge kind "NAME" for run ID. Valid edge kinds: KINDS.`
- SS10 `Unknown edge kind "NAME" for run ID. The run declares no edge kinds.`

Describe and Find and Graph:
- SD1 `Unknown topic "TOPIC". Valid topics: tables, edge_kinds, analyses, or table:<one of edge_kinds, edges, group_edges, groups, meta, phase_counts, phase_results, run_sources, runs, source_toolchains, symbols, unit_attributes, units, unresolved>.`
- SF1 `Option --entity is required: edges, groups, symbols, units.`
- SF2 uses SB1 for an unknown entity.
- SGR1 `Invalid scope "SCOPE"; expected all, unit:NAME or group:NAME.`
- SGR2 `Option --direction expects out, in or both.`
- SGR3 `Option --format expects json or mermaid.`
- SGR4 `Option --edge-kinds needs a comma-separated list of edge kinds.`

## 3. Preconditions

Check these before step 1. If one fails, stop and report. Do not fix it.

| Check | Command | Expect |
| --- | --- | --- |
| Clean working tree | `git status --short` | empty output |
| Feature 001 finished | `grep -n "^\*\*Status:\*\* done" .opencode/docs/features/001-facts-store-and-runs.md` | one line printing |
| Feature 002 finished | `grep -n "^\*\*Status:\*\* done" .opencode/docs/features/002-source-beam-and-app-collectors.md` | one line printing |
| Base is green | `mix test` | exit 0, `0 failures`; then `mix test --cover` and record the `Total` line for §2.4 rule 11 |
| Elixir and git present | `mix --version && git --version` | both exit 0 and print versions |
| Store API is available | `grep -n "def columns" deps/exqlite/lib/exqlite/sqlite3.ex` | one line printing |

## 4. Steps

### Step 1 — Read-only SQL guard

**Covers:** AC1, AC11

**Files:**
- create `lib/gamio/query/guard.ex`
- create `test/gamio/query/guard_test.exs`

**Do:**
1. Write the test file first, exactly as below.
2. Create `lib/gamio/query/guard.ex` with `@moduledoc` and
   `@spec check(String.t()) :: {:ok, String.t()} | {:error, String.t()}`.
3. Implement `check/1` as a pure tokenizer and checker:
  1. Scan the SQL from left to right byte by byte. Skip whitespace; skip
     `--` to the end of the line; skip `/* ... */` blocks. If a block
     comment, single-quoted string, double-quoted identifier, backtick
     identifier or bracket identifier is not closed before the end of the
     input, return SG3.
  2. Emit a word token for a run of ASCII letters, digits, `_` or `$` that
     starts with a letter or `_`, storing its uppercase text, start offset
     and end offset. Emit a literal token for a quoted string or identifier
     (handling doubled quotes inside single and double quotes) and skip its
     content. Emit symbol tokens for `(`, `)`, `,` and `;` with their
     offsets. Skip every other character.
  3. If no token was emitted, return SG1.
  4. If a `;` token appears anywhere except as the last token, return SG2.
     If the last token is `;`, drop it; if no tokens remain, return SG1.
  5. Build the returned SQL as `String.trim/1` of the slice from the first
     remaining token's start offset to the last remaining token's end
     offset. Comments before the first token and after the last token are
     dropped; comments between tokens stay.
  6. The first remaining token must be the word `SELECT` or `WITH`; any
     other token returns SG3.
  7. For `SELECT`, return `{:ok, normalized}`.
  8. For `WITH`, check that the CTE list is followed by `SELECT`: skip an
     optional word `RECURSIVE`; repeat for one or more CTEs: read a name
     token (word or literal), skip a balanced `(...)` column list when the
     next token is `(`, require the word `AS`, skip an optional `NOT` that
     must be followed by the word `MATERIALIZED` or an optional word
     `MATERIALIZED`, require `(` and skip tokens to its matching `)` counting
     nested parentheses; if the next token is `,`, advance and repeat the
     next CTE; otherwise the next token must be the word `SELECT`. Any
     other shape returns SG3. Return `{:ok, normalized}` when the main verb
     is `SELECT`.

3. Write the tests:

```elixir
defmodule Gamio.Query.GuardTest do
  use ExUnit.Case, async: true

  alias Gamio.Query.Guard

  @not_read_only "The SQL statement is not read-only; only SELECT and WITH queries are allowed."

  test "accepts SELECT and WITH queries and returns the SQL without a trailing semicolon" do
    assert Guard.check("SELECT 1") == {:ok, "SELECT 1"}
    assert Guard.check("  select ? as x  ") == {:ok, "select ? as x"}
    assert Guard.check("SELECT ';' AS x") == {:ok, "SELECT ';' AS x"}
    assert Guard.check("-- lead\nSELECT 1") == {:ok, "SELECT 1"}
    assert Guard.check("/* c */ SELECT 1;") == {:ok, "SELECT 1"}

    assert Guard.check("WITH x AS (SELECT 1) SELECT * FROM x") ==
             {:ok, "WITH x AS (SELECT 1) SELECT * FROM x"}

    assert Guard.check("WITH RECURSIVE x(n) AS (SELECT 1) SELECT * FROM x") ==
             {:ok, "WITH RECURSIVE x(n) AS (SELECT 1) SELECT * FROM x"}

    assert Guard.check(~s{WITH x AS MATERIALIZED (SELECT 1), y AS (SELECT 2) SELECT * FROM y}) ==
             {:ok, "WITH x AS MATERIALIZED (SELECT 1), y AS (SELECT 2) SELECT * FROM y"}
  end

  test "rejects statements that are not read-only naming read-only in the message" do
    for sql <- [
          "DELETE FROM units",
          "UPDATE units SET loc = 0",
          "INSERT INTO units (name) VALUES ('x')",
          "PRAGMA table_info(units)",
          "WITH x AS (SELECT 1) DELETE FROM units",
          "WITH x AS (SELECT 1) INSERT INTO units SELECT * FROM x"
        ] do
      assert Guard.check(sql) == {:error, @not_read_only}
    end
  end

  test "rejects more than one statement" do
    for sql <- ["SELECT 1; SELECT 2", "SELECT 1; DROP TABLE units", "SELECT 1;;"] do
      assert Guard.check(sql) == {:error, "Only one SQL statement is allowed."}
    end
  end

  test "rejects empty and comment-only SQL" do
    for sql <- ["", "   ", "-- just a comment", ";"] do
      assert Guard.check(sql) == {:error, "The SQL statement is empty."}
    end
  end
end
```

**Red check:** `mix test test/gamio/query/guard_test.exs` after writing the test and before writing the code fails with `module Gamio.Query.Guard is not available`.
**Validate:** `mix test test/gamio/query/guard_test.exs`
**Expect:** exit 0, `4 tests, 0 failures`.
**If it fails:** re-read items 3.1–3.8; a normalized SQL that keeps a leading comment means the slice started at offset 0 instead of the first token's start.

### Step 2 — Static schema and entity metadata

**Covers:** AC3, AC4, AC10, AC11

**Files:**
- create `lib/gamio/query/schema.ex`
- create `test/gamio/query/schema_test.exs`

**Do:**
1. Write the test file first, exactly as below.
2. Create `lib/gamio/query/schema.ex` with `@moduledoc` and the public
   functions and specs below. Put the table data in a module attribute as a
   list of `{name, meaning, columns}` tuples in the order `meta`, `runs`,
   `run_sources`, `phase_results`, `phase_counts`, `source_toolchains`,
   `edge_kinds`, `groups`, `group_edges`, `units`, `unit_attributes`,
   `symbols`, `edges`, `unresolved`; each column tuple is
   `{name, type, unit, nullable, meaning}` exactly as listed. `tables/0`
   maps each tuple to
   `%{"name" => name, "meaning" => meaning, "columns" => [%{"name" => n, "type" => t, "unit" => u, "meaning" => m, "nullable" => nullable}]}`.
3. Put the entity data in a second module attribute as a list of
   `{name, fields, default_order, boolean_fields}` tuples exactly as listed;
   `entity/1` maps one tuple to
   `%{fields: fields, default_order: default_order, boolean_fields: boolean_fields}`
   and returns `nil` for an unknown name. `entity_names/0` returns the sorted
   names. `boolean_field?/2` returns true only when the entity exists and the
   field is in its boolean fields.

Table data:

- `meta`, meaning `Store metadata as key/value rows; schema_version names the schema version.`
  - `{"key", "TEXT", nil, false, "The metadata key."}`
  - `{"value", "TEXT", nil, false, "The metadata value as text."}`
- `runs`, meaning `One collection: a numbered snapshot of a project's facts.`
  - `{"id", "INTEGER", nil, false, "The run id, assigned in increasing order."}`
  - `{"root", "TEXT", nil, false, "Absolute path of the project root the run describes."}`
  - `{"git_sha", "TEXT", nil, false, "The git commit HEAD at collection time."}`
  - `{"started_at", "TEXT", nil, false, "Collection start time, ISO 8601 UTC."}`
  - `{"finished_at", "TEXT", nil, false, "Collection finish time, ISO 8601 UTC."}`
- `run_sources`, meaning `One row per facts file ingested into a run, with its language, extractor and versions.`
  - `{"run_id", "INTEGER", nil, false, "The run the source belongs to."}`
  - `{"language", "TEXT", nil, false, "Lower-case language id."}`
  - `{"extractor", "TEXT", nil, false, "Name of the extractor that wrote the facts file."}`
  - `{"extractor_version", "TEXT", nil, false, "Version of the extractor."}`
  - `{"source_root", "TEXT", nil, false, "Absolute project root recorded in the facts file header."}`
  - `{"created_at", "TEXT", nil, false, "Time the extractor wrote the facts file, ISO 8601 UTC."}`
- `phase_results`, meaning `One row per extraction phase of a run source: whether it ran, failed or was skipped.`
  - `{"run_id", "INTEGER", nil, false, "The run the phase belongs to."}`
  - `{"language", "TEXT", nil, false, "Language of the facts file."}`
  - `{"name", "TEXT", nil, false, "Phase name recorded by the extractor."}`
  - `{"position", "INTEGER", "index", false, "Order of the phase within the facts file, starting at 0."}`
  - `{"status", "TEXT", nil, false, "ok, failed or skipped."}`
  - `{"message", "TEXT", nil, true, "Why the phase failed or was skipped; null when there is no message."}`
- `phase_counts`, meaning `Counts of records written by each phase of a run source.`
  - `{"run_id", "INTEGER", nil, false, "The run the count belongs to."}`
  - `{"language", "TEXT", nil, false, "Language of the facts file."}`
  - `{"phase_name", "TEXT", nil, false, "Phase name the count belongs to."}`
  - `{"record_type", "TEXT", nil, false, "Record type counted."}`
  - `{"count", "INTEGER", "records", false, "Number of records of that type written by the phase."}`
- `source_toolchains`, meaning `Versions of the tools a run source's extractor used.`
  - `{"run_id", "INTEGER", nil, false, "The run the toolchain belongs to."}`
  - `{"language", "TEXT", nil, false, "Language of the facts file."}`
  - `{"tool", "TEXT", nil, false, "Tool name."}`
  - `{"version", "TEXT", nil, false, "Version of the tool."}`
- `edge_kinds`, meaning `Edge kinds declared by a run's facts files, with their meaning.`
  - `{"run_id", "INTEGER", nil, false, "The run the edge kind belongs to."}`
  - `{"language", "TEXT", nil, false, "Language that declares the edge kind."}`
  - `{"name", "TEXT", nil, false, "Edge kind name."}`
  - `{"compile_time", "INTEGER", nil, false, "1 when a change to the target forces the source to recompile; 0 otherwise."}`
  - `{"meaning", "TEXT", nil, false, "One sentence explaining the edge kind."}`
- `groups`, meaning `Units of build and release recorded by the extractor.`
  - `{"run_id", "INTEGER", nil, false, "The run the group belongs to."}`
  - `{"language", "TEXT", nil, false, "Language of the group."}`
  - `{"name", "TEXT", nil, false, "Group name."}`
  - `{"kind", "TEXT", nil, false, "Group kind recorded by the extractor."}`
  - `{"path", "TEXT", nil, false, "Directory of the group relative to the project root; . for the root."}`
  - `{"external", "INTEGER", nil, false, "1 for a dependency, 0 for the project's own code."}`
- `group_edges`, meaning `Dependency edges between recorded groups.`
  - `{"run_id", "INTEGER", nil, false, "The run the edge belongs to."}`
  - `{"language", "TEXT", nil, false, "Language of the groups."}`
  - `{"from_group", "TEXT", nil, false, "Name of the source group."}`
  - `{"to_group", "TEXT", nil, false, "Name of the target group."}`
  - `{"kind", "TEXT", nil, false, "Edge kind recorded by the extractor."}`
- `units`, meaning `The language's units of code organisation.`
  - `{"run_id", "INTEGER", nil, false, "The run the unit belongs to."}`
  - `{"language", "TEXT", nil, false, "Language of the unit."}`
  - `{"name", "TEXT", nil, false, "Fully qualified unit name."}`
  - `{"kind", "TEXT", nil, false, "Unit kind recorded by the extractor."}`
  - `{"group_name", "TEXT", nil, false, "Name of the group the unit belongs to."}`
  - `{"file", "TEXT", nil, true, "File that defines the unit; null when it spans several."}`
  - `{"line", "INTEGER", "line number", true, "Line where the definition starts; null when unknown."}`
  - `{"loc", "INTEGER", "lines", false, "Lines of code, without blank and comment lines."}`
  - `{"documented", "INTEGER", nil, false, "1 when the unit has documentation; 0 otherwise."}`
- `unit_attributes`, meaning `Language-specific unit attributes as typed rows; the same key with positions forms a list.`
  - `{"run_id", "INTEGER", nil, false, "The run the attribute belongs to."}`
  - `{"language", "TEXT", nil, false, "Language of the unit."}`
  - `{"unit_name", "TEXT", nil, false, "Name of the unit the attribute belongs to."}`
  - `{"key", "TEXT", nil, false, "Attribute key."}`
  - `{"position", "INTEGER", "index", false, "Position of the value in a list; 0 for a single value."}`
  - `{"value_type", "TEXT", nil, false, "string, integer, boolean, null or json."}`
  - `{"value", "TEXT", nil, true, "The value as text; null for a null value."}`
- `symbols`, meaning `Named callable or type-level definitions inside a unit.`
  - `{"run_id", "INTEGER", nil, false, "The run the symbol belongs to."}`
  - `{"language", "TEXT", nil, false, "Language of the unit."}`
  - `{"unit_name", "TEXT", nil, false, "Name of the unit that defines the symbol."}`
  - `{"name", "TEXT", nil, false, "Symbol name."}`
  - `{"arity", "INTEGER", "parameters", true, "Number of parameters where the language identifies by it; null otherwise."}`
  - `{"kind", "TEXT", nil, false, "Symbol kind recorded by the extractor."}`
  - `{"public", "INTEGER", nil, false, "1 when the symbol is exported or public; 0 otherwise."}`
  - `{"file", "TEXT", nil, false, "File where the symbol is defined."}`
  - `{"line_start", "INTEGER", "line number", false, "First line of the definition."}`
  - `{"line_end", "INTEGER", "line number", false, "Last line of the definition."}`
  - `{"loc", "INTEGER", "lines", false, "Lines of code, without blank and comment lines."}`
  - `{"complexity", "INTEGER", "decision points", true, "Cyclomatic complexity; null when not computed."}`
  - `{"documented", "INTEGER", nil, false, "1 when the symbol has documentation; 0 otherwise."}`
  - `{"specced", "INTEGER", nil, true, "1 when the symbol has a type signature, 0 when not, null when the language always has one."}`
- `edges`, meaning `A reference from one unit or symbol to another.`
  - `{"run_id", "INTEGER", nil, false, "The run the edge belongs to."}`
  - `{"language", "TEXT", nil, false, "Language of the referencing unit."}`
  - `{"kind", "TEXT", nil, false, "Edge kind, declared in edge_kinds."}`
  - `{"from_unit", "TEXT", nil, false, "Name of the unit containing the reference."}`
  - `{"from_symbol_name", "TEXT", nil, true, "Name of the referencing symbol; null when the edge starts at unit level."}`
  - `{"from_symbol_arity", "INTEGER", "parameters", true, "Arity of the referencing symbol; null when unknown or unit level."}`
  - `{"to_unit", "TEXT", nil, false, "Name of the referenced unit."}`
  - `{"to_symbol_name", "TEXT", nil, true, "Name of the referenced symbol; null when the edge targets the unit."}`
  - `{"to_symbol_arity", "INTEGER", "parameters", true, "Arity of the referenced symbol; null when unknown or unit level."}`
  - `{"file", "TEXT", nil, false, "File where the reference is written."}`
  - `{"line", "INTEGER", "line number", true, "Line of the reference; null when unknown."}`
- `unresolved`, meaning `References the extractor could not resolve; never dropped silently.`
  - `{"run_id", "INTEGER", nil, false, "The run the entry belongs to."}`
  - `{"language", "TEXT", nil, false, "Language of the facts file."}`
  - `{"phase", "TEXT", nil, false, "Phase that met the unresolved reference."}`
  - `{"file", "TEXT", nil, true, "File where the reference appears; null when unknown."}`
  - `{"line", "INTEGER", "line number", true, "Line of the reference; null when unknown."}`
  - `{"ref", "TEXT", nil, false, "Text or name that could not be resolved."}`
  - `{"reason", "TEXT", nil, false, "Why it could not be resolved."}`

Entity data:

- `units`: fields `["language", "name", "kind", "group_name", "file", "line", "loc", "documented"]`; default order `[{"language", "asc"}, {"name", "asc"}]`; boolean fields `["documented"]`.
- `symbols`: fields `["language", "unit_name", "name", "arity", "kind", "public", "file", "line_start", "line_end", "loc", "complexity", "documented", "specced"]`; default order `[{"language", "asc"}, {"unit_name", "asc"}, {"name", "asc"}, {"arity", "asc"}, {"kind", "asc"}]`; boolean fields `["public", "documented"]`.
- `edges`: fields `["language", "kind", "from_unit", "from_symbol_name", "from_symbol_arity", "to_unit", "to_symbol_name", "to_symbol_arity", "file", "line"]`; default order `[{"language", "asc"}, {"from_unit", "asc"}, {"to_unit", "asc"}, {"kind", "asc"}, {"file", "asc"}, {"line", "asc"}]`; boolean fields `[]`.
- `groups`: fields `["language", "name", "kind", "path", "external"]`; default order `[{"language", "asc"}, {"name", "asc"}]`; boolean fields `["external"]`.

Public functions and specs:
- `@spec tables() :: [map()]`
- `@spec table(String.t()) :: map() | nil`
- `@spec table_names() :: [String.t()]`
- `@spec entity(String.t()) :: map() | nil`
- `@spec entity_names() :: [String.t()]`
- `@spec boolean_field?(String.t(), String.t()) :: boolean()`

`table/1` returns the table map whose `"name"` equals the argument or `nil`.
`table_names/0` returns the sorted names of all fourteen tables.

4. Write the tests:

```elixir
defmodule Gamio.Query.SchemaTest do
  use ExUnit.Case, async: true

  alias Gamio.Query.Schema

  @table_names [
    "meta",
    "runs",
    "run_sources",
    "phase_results",
    "phase_counts",
    "source_toolchains",
    "edge_kinds",
    "groups",
    "group_edges",
    "units",
    "unit_attributes",
    "symbols",
    "edges",
    "unresolved"
  ]

  test "tables/0 returns fourteen tables in schema order with complete column metadata" do
    tables = Schema.tables()

    assert Enum.map(tables, & &1["name"]) == @table_names
    assert Enum.map(tables, & &1["columns"]) |> List.flatten() |> length() == 92

    for table <- tables, column <- table["columns"] do
      assert Map.keys(column) |> Enum.sort() == ["meaning", "name", "nullable", "type", "unit"]
      assert column["type"] in ["TEXT", "INTEGER"]
      assert is_binary(column["meaning"]) and column["meaning"] != ""
      assert is_boolean(column["nullable"])
      assert is_binary(column["unit"]) or is_nil(column["unit"])
    end

    units = Schema.table("units")
    loc = Enum.find(units["columns"], &(&1["name"] == "loc"))
    assert loc["unit"] == "lines"
    assert loc["nullable"] == false
  end

  test "table/1 returns one table and nil for an unknown name" do
    assert Schema.table("units")["name"] == "units"
    assert Schema.table("nope") == nil
  end

  test "table_names/0 returns the sorted names" do
    expected = Enum.sort(@table_names)
    assert Schema.table_names() == expected
  end

  test "entity/1 exposes fields, default order and boolean fields for the four entities" do
    assert Schema.entity_names() == ["edges", "groups", "symbols", "units"]

    units = Schema.entity("units")

    assert units.fields ==
             ["language", "name", "kind", "group_name", "file", "line", "loc", "documented"]

    assert units.default_order == [{"language", "asc"}, {"name", "asc"}]
    assert units.boolean_fields == ["documented"]
    assert Schema.entity("nope") == nil
  end

  test "boolean_field?/2 is true only for declared boolean fields" do
    assert Schema.boolean_field?("units", "documented")
    assert Schema.boolean_field?("groups", "external")
    refute Schema.boolean_field?("units", "name")
    refute Schema.boolean_field?("nope", "documented")
  end
end
```

**Red check:** `mix test test/gamio/query/schema_test.exs` after writing the test and before writing the module fails with `module Gamio.Query.Schema is not available`.
**Validate:** `mix test test/gamio/query/schema_test.exs`
**Expect:** exit 0, `5 tests, 0 failures`.
**If it fails:** count the tables and columns against `lib/gamio/store/sqlite/schema.ex`; a missing table name or a column whose nullable flag disagrees with the DDL makes the metadata or fixture wrong.

### Step 3 — Parameter JSON decoding

**Covers:** AC2, AC11

**Files:**
- create `lib/gamio/query/params.ex`
- create `test/gamio/query/params_test.exs`

**Do:**
1. Write the test file first, exactly as below.
2. Create `lib/gamio/query/params.ex` with `@moduledoc`, `@spec parse(String.t() | nil) :: {:ok, [term()]} | {:error, String.t()}` and `parse/1`:
   - `nil` returns `{:ok, []}`;
   - `Jason.decode/1` on the string; when it returns `{:ok, list}` with a list, validate each element is a binary, integer, float, boolean or `nil` and convert `true` to `1` and `false` to `0`, preserving order; return `{:ok, converted}`;
   - any decode error, non-list, or element that is a map or list returns SP1.
3. Write the tests:

```elixir
defmodule Gamio.Query.ParamsTest do
  use ExUnit.Case, async: true

  alias Gamio.Query.Params

  @error "Option --params needs a JSON array of strings, numbers, booleans or null."

  test "parse/1 returns an empty list for nil and an empty array" do
    assert Params.parse(nil) == {:ok, []}
    assert Params.parse("[]") == {:ok, []}
  end

  test "parse/1 keeps strings, numbers and null and converts booleans to 1 and 0" do
    assert Params.parse(~s(["a'b", 42, 3.5, true, false, null])) ==
             {:ok, ["a'b", 42, 3.5, 1, 0, nil]}
  end

  test "parse/1 rejects malformed JSON and non-arrays" do
    for raw <- ["not json", "{}", "42", ~s("x")] do
      assert Params.parse(raw) == {:error, @error}
    end
  end

  test "parse/1 rejects nested arrays and objects" do
    for raw <- ["[[1]]", ~s([{"a": 1}])] do
      assert Params.parse(raw) == {:error, @error}
    end
  end
end
```

**Red check:** `mix test test/gamio/query/params_test.exs` after writing the test and before writing the module fails with `module Gamio.Query.Params is not available`.
**Validate:** `mix test test/gamio/query/params_test.exs`
**Expect:** exit 0, `4 tests, 0 failures`.
**If it fails:** use `Jason.decode/1`, not `Jason.decode!/1`; a raised `Jason.DecodeError` means the non-bang function was not used.

### Step 4 — Structured find SQL and pagination wrapper

**Covers:** AC5, AC10, AC11

**Files:**
- create `lib/gamio/query/builder.ex`
- create `test/gamio/query/builder_test.exs`

**Do:**
1. Write the test file first, exactly as below.
2. Create `lib/gamio/query/builder.ex` with `@moduledoc` and these public signatures:
   - `@spec paginate(String.t()) :: %{count_sql: String.t(), page_sql: String.t()}`
     returns `%{count_sql: "SELECT COUNT(*) FROM (" <> sql <> ")", page_sql: "SELECT * FROM (" <> sql <> ") LIMIT ? OFFSET ?"}`.
   - `@spec find(String.t(), map()) :: {:ok, %{sql: String.t(), params: [term()], fields: [String.t()]}} | {:error, String.t()}`
     takes the entity name and the command options map with optional string
     keys `"where"`, `"fields"` and `"order"`.
3. Implement `find/2` with these numbered rules:
  1. `Schema.entity(entity)` must return a map; otherwise return the
     `{:error, SB1}` with `"ENTITY"` replaced by the entity argument.
  2. **Fields.** When `opts["fields"]` is absent, use the entity's fields in
     order. Otherwise `Jason.decode/1` the string: a non-empty list of binary
     strings is required, otherwise return SB2. Reject a name that appears
     twice (SB3, naming the first duplicate in list order). Reject a name that
     is not in the entity's fields (SB4, naming the field and entity).
  3. **Where.** When `opts["where"]` is absent, use no conditions. Otherwise
     `Jason.decode/1` the string: a map is required, otherwise return SB5.
     Sort the map entries by field name. For each field not in the entity's
     fields return SB4. Each value is either:
     - `nil`: clause `"FIELD" IS NULL`, no parameter;
     - a binary, integer, float or boolean: clause `"FIELD" = ?`, with the
       value converted by rule 4;
     - a map: an empty map returns SB6; sort its operator entries by
       operator name. Each operator must be one of `eq`, `ne`, `lt`, `lte`,
       `gt`, `gte`, `like`, `in`; any other returns SB7 naming the operator.
       Build: `eq` with nil is `"FIELD" IS NULL`, else `"FIELD" = ?`;
       `ne` with nil is `"FIELD" IS NOT NULL`, else `"FIELD" != ?`;
       `lt`/`lte`/`gt`/`gte` require a non-nil binary, number or boolean and
       produce `"FIELD" < ?` / `<=` / `>` / `>=`; `like` requires a binary
       (otherwise SB8) and produces `"FIELD" LIKE ?`; `in` requires a
       non-empty list (otherwise SB9) whose elements are binaries, numbers or
       booleans (a `nil`, list or map element returns SB6) and produces
       `"FIELD" IN (?, ?, ...)`; any other operator value returns SB6.
     - a list returns SB6.
     Join clauses from one field and from different fields with `" AND "` in
     the sorted field order and sorted operator order; append each bound
     value to the params list in the same order.
  4. **Boolean conversion.** When the field is a boolean field of the entity
     (`Schema.boolean_field?/2`), convert true to `1` and false to `0`; for
     any field convert a JSON boolean value to `1` or `0`; integers, floats,
     binaries and nil stay as they are.
  5. **Order.** When `opts["order"]` is absent, use the entity's default
     order. Otherwise `Jason.decode/1` the string: a non-empty list of binary
     strings is required, otherwise return SB10. For each entry, split it on
     whitespace (`String.split(String.trim(entry))`): one part is the field
     with direction `"asc"`; two parts are field and direction. Any other
     count or an empty field returns SB10. Direction is downcased and must be
     `"asc"` or `"desc"`, otherwise return SB11 naming the original direction
     and the field. A field not in the entity's fields returns SB4. Keep the
     list order.
  6. Build the SQL as
     `"SELECT " <> Enum.map_join(fields, ", ", &quoted/1) <> " FROM " <> quoted(entity)`
     plus, when conditions are non-empty, `" WHERE " <> Enum.join(clauses, " AND ")`,
     plus `" ORDER BY " <> Enum.map_join(order, ", ", fn {field, dir} -> quoted(field) <> " " <> String.upcase(dir) end)`.
     `quoted(name)` is `~s("#{name}")`; names come only from the schema
     metadata validated above.
  7. Return `{:ok, %{sql: sql, params: params, fields: fields}}`.
4. Write the tests:

```elixir
defmodule Gamio.Query.BuilderTest do
  use ExUnit.Case, async: true

  alias Gamio.Query.Builder

  test "paginate/1 wraps a SELECT for counting and paging" do
    assert Builder.paginate("SELECT 1") == %{
             count_sql: "SELECT COUNT(*) FROM (SELECT 1)",
             page_sql: "SELECT * FROM (SELECT 1) LIMIT ? OFFSET ?"
           }
  end

  test "find/2 with no filters selects default fields in the default order" do
    assert {:ok, result} = Builder.find("units", %{})

    assert result.fields ==
             ["language", "name", "kind", "group_name", "file", "line", "loc", "documented"]

    assert result.params == []
    assert result.sql =~ ~s{SELECT "language", "name", "kind", "group_name", "file", "line", "loc", "documented" FROM "units"}
    assert result.sql =~ ~s{ORDER BY "language" ASC, "name" ASC}
  end

  test "find/2 builds equality, operator and in filters with bound parameters" do
    where = ~s({"documented":true,"loc":{"gte":10,"lt":30},"name":{"in":["A","B"]},"file":null})
    fields = ~s(["name","loc"])
    order = ~s(["loc desc","name"])

    assert {:ok, result} =
             Builder.find("units", %{"where" => where, "fields" => fields, "order" => order})

    assert result.fields == ["name", "loc"]
    assert result.params == [1, 10, 30, "A", "B"]

    assert result.sql ==
             ~s{SELECT "name", "loc" FROM "units" WHERE "documented" = ? AND "file" IS NULL AND "loc" >= ? AND "loc" < ? AND "name" IN (?, ?) ORDER BY "loc" DESC, "name" ASC}
  end

  test "find/2 rejects malformed fields, unknown fields and duplicates" do
    assert Builder.find("units", %{"fields" => "not json"}) ==
             {:error, "Option --fields needs a JSON array of field names."}

    assert Builder.find("units", %{"fields" => "[]"}) ==
             {:error, "Option --fields needs a JSON array of field names."}

    assert Builder.find("units", %{"fields" => ~s(["name","nope"])}) ==
             {:error, ~s{Unknown field "nope" for entity "units".}}

    assert Builder.find("units", %{"fields" => ~s(["name","name"])}) ==
             {:error, ~s{Option --fields lists field "name" more than once.}}
  end

  test "find/2 rejects malformed where, unknown operators and bad operator values" do
    assert Builder.find("units", %{"where" => "[]"}) ==
             {:error, "Option --where needs a JSON object of field conditions."}

    assert Builder.find("units", %{"where" => ~s({"loc":[1]})}) ==
             {:error, ~s{Invalid value for field "loc" in --where.}}

    assert Builder.find("units", %{"where" => ~s({"loc":{"between":1}})}) ==
             {:error,
              "Unknown operator \"between\" in --where; allowed: eq, ne, lt, lte, gt, gte, like, in."}

    assert Builder.find("units", %{"where" => ~s({"name":{"like":1}})}) ==
             {:error, ~s{Operator "like" in --where needs a string value.}}

    assert Builder.find("units", %{"where" => ~s({"name":{"in":[]}})}) ==
             {:error, ~s{Operator "in" in --where needs a non-empty array of values.}}

    assert Builder.find("units", %{"where" => ~s({"name":{"in":[null]}})}) ==
             {:error, ~s{Invalid value for field "name" in --where.}}

    assert Builder.find("units", %{"where" => ~s({"nope":1})}) ==
             {:error, ~s{Unknown field "nope" for entity "units".}}
  end

  test "find/2 rejects malformed order and bad directions" do
    assert Builder.find("units", %{"order" => "name"}) ==
             {:error, ~s{Option --order needs a JSON array like ["field", "field desc"].}}

    assert Builder.find("units", %{"order" => "[]"}) ==
             {:error, ~s{Option --order needs a JSON array like ["field", "field desc"].}}

    assert Builder.find("units", %{"order" => ~s(["loc sideways"])}) ==
             {:error, ~s{Invalid order direction "sideways" for field "loc"; use asc or desc.}}

    assert Builder.find("units", %{"order" => ~s(["nope"])}) ==
             {:error, ~s{Unknown field "nope" for entity "units".}}
  end

  test "find/2 rejects an unknown entity naming the valid entities" do
    assert Builder.find("tables", %{}) ==
             {:error, "Unknown entity \"tables\". Valid entities: edges, groups, symbols, units."}
  end
end
```

**Red check:** `mix test test/gamio/query/builder_test.exs` after writing the test and before writing the module fails with `module Gamio.Query.Builder is not available`.
**Validate:** `mix test test/gamio/query/builder_test.exs`
**Expect:** exit 0, `7 tests, 0 failures`.
**If it fails:** check that where fields and operators are sorted before joining (the expected SQL in test 3 orders `loc` operators `gte` before `lt`), and that boolean conversion happens before appending to params.

### Step 5 — Mermaid renderer

**Covers:** AC9

**Files:**
- create `lib/gamio/render/mermaid.ex`
- create `test/gamio/render/mermaid_test.exs`

**Do:**
1. Write the test file first, exactly as below.
2. Create `lib/gamio/render/mermaid.ex` with `@moduledoc` and
   `@spec graph(map()) :: String.t()`. Implement `graph/1`:
   - sort nodes by `{node["language"], node["name"]}`, assign ids `n0`, `n1`,
     ... in that order, and keep a map from `{language, name}` to id;
   - node lines are `  ID["LABEL"]` with `"` in the label replaced by `'`;
   - sort edges by `{language, from_unit, to_unit, kind, file, line || 0}`;
   - edge lines are `  FROID -->|KIND| TOID`, looking up ids by the edge's
     language and unit names with `Map.fetch!/2`; replace `"` in the kind
     with `'`;
   - return `["flowchart LR" | node_lines ++ edge_lines] |> Enum.join("\n")`.
3. Write the tests:

```elixir
defmodule Gamio.Render.MermaidTest do
  use ExUnit.Case, async: true

  alias Gamio.Render.Mermaid

  test "graph/1 renders sorted nodes and edges as Mermaid text" do
    data = %{
      "nodes" => [
        %{"language" => "elixir", "name" => "Shop.Billing"},
        %{"language" => "elixir", "name" => "Shop.Accounts"}
      ],
      "edges" => [
        %{
          "language" => "elixir",
          "kind" => "import",
          "from_unit" => "Shop.Billing",
          "to_unit" => "Shop.Accounts",
          "file" => "lib/shop/billing.ex",
          "line" => 1
        },
        %{
          "language" => "elixir",
          "kind" => "remote_call",
          "from_unit" => "Shop.Accounts",
          "to_unit" => "Shop.Billing",
          "file" => "lib/shop/accounts.ex",
          "line" => 7
        }
      ]
    }

    assert Mermaid.graph(data) ==
             "flowchart LR\n  n0[\"Shop.Accounts\"]\n  n1[\"Shop.Billing\"]\n  n0 -->|remote_call| n1\n  n1 -->|import| n0"
  end

  test "graph/1 returns just the header for an empty graph" do
    assert Mermaid.graph(%{"nodes" => [], "edges" => []}) == "flowchart LR"
  end

  test "graph/1 escapes double quotes in labels" do
    data = %{
      "nodes" => [%{"language" => "elixir", "name" => ~s{A"B}}],
      "edges" => []
    }

    assert Mermaid.graph(data) == "flowchart LR\n  n0[\"A'B\"]"
  end
end
```

**Red check:** `mix test test/gamio/render/mermaid_test.exs` after writing the test and before writing the module fails with `module Gamio.Render.Mermaid is not available`.
**Validate:** `mix test test/gamio/render/mermaid_test.exs`
**Expect:** exit 0, `3 tests, 0 failures`.
**If it fails:** node ids start at `n0`; the header line has no indentation and node and edge lines start with two spaces.

### Step 6 — Empty analysis catalog

**Covers:** AC3

**Files:**
- create `lib/gamio/analysis/catalog.ex`
- create `test/gamio/analysis/catalog_test.exs`

**Do:**
1. Write the test file first, exactly as below.
2. Create `lib/gamio/analysis/catalog.ex` with `@moduledoc` explaining that
   feature 004 populates the catalog and until then every run has no
   analyses, and
   `@spec list([String.t()]) :: [map()]` returning `[]` for any input list.
3. Write the tests:

```elixir
defmodule Gamio.Analysis.CatalogTest do
  use ExUnit.Case, async: true

  alias Gamio.Analysis.Catalog

  test "list/1 returns an empty list until feature 004 adds analyses" do
    assert Catalog.list(["elixir"]) == []
    assert Catalog.list([]) == []
  end
end
```

**Red check:** `mix test test/gamio/analysis/catalog_test.exs` after writing the test and before writing the module fails with `module Gamio.Analysis.Catalog is not available`.
**Validate:** `mix test test/gamio/analysis/catalog_test.exs`
**Expect:** exit 0, `1 test, 0 failures`.
**If it fails:** the function head must accept any list; a clause matching only `["elixir"]` fails the second assertion.

### Step 7 — Exploration fixtures and test helper

**Covers:** setup

**Files:**
- create `test/fixtures/facts/exploration_v1.jsonl`
- create `test/fixtures/facts/exploration_minimal.jsonl`
- create `test/support/exploration.ex`
- create `test/support/exploration_test.exs`

**Do:**
1. Write the test file first, exactly as below.
2. Create `test/fixtures/facts/exploration_v1.jsonl` with exactly these twenty-five lines:

```jsonl
{"record":"header","schema_version":1,"language":"elixir","extractor":"gamio-extract-elixir","extractor_version":"0.1.0","toolchain":{"elixir":"1.20.3","otp":"29"},"root":"/tmp/gamio-exploration-root","created_at":"2026-12-21T10:00:00Z"}
{"record":"phase","name":"source","status":"ok","message":null,"counts":{"unit":4,"symbol":6}}
{"record":"phase","name":"beam","status":"skipped","message":"no compiled files","counts":{}}
{"record":"edge_kind","name":"remote_call","compile_time":false,"meaning":"a call to another module"}
{"record":"edge_kind","name":"import","compile_time":true,"meaning":"an imported module"}
{"record":"group","name":"dep","kind":"otp_app","path":"deps/dep","external":true}
{"record":"group","name":"shop","kind":"otp_app","path":".","external":false}
{"record":"group_edge","from":"shop","to":"dep","kind":"dependency"}
{"record":"unit","name":"Shop.Accounts","kind":"module","group":"shop","file":"lib/shop/accounts.ex","line":1,"loc":20,"documented":true,"attributes":{"behaviours":["GenServer"],"struct":true}}
{"record":"unit","name":"Shop.Billing","kind":"module","group":"shop","file":"lib/shop/billing.ex","line":1,"loc":15,"documented":false,"attributes":{"meta":{"owner":"core"},"tags":["a","b"]}}
{"record":"unit","name":"Shop.Inventory","kind":"module","group":"shop","file":"lib/shop/inventory.ex","line":1,"loc":12,"documented":true,"attributes":{}}
{"record":"unit","name":"Shop.Ledger","kind":"module","group":"shop","file":"lib/shop/ledger.ex","line":1,"loc":10,"documented":true,"attributes":{}}
{"record":"symbol","unit":"Shop.Accounts","name":"create_user","arity":1,"kind":"def","public":true,"file":"lib/shop/accounts.ex","line_start":4,"line_end":9,"loc":6,"complexity":3,"documented":true,"specced":false}
{"record":"symbol","unit":"Shop.Accounts","name":"find_user","arity":1,"kind":"def","public":true,"file":"lib/shop/accounts.ex","line_start":17,"line_end":20,"loc":4,"complexity":1,"documented":true,"specced":true}
{"record":"symbol","unit":"Shop.Accounts","name":"validate","arity":2,"kind":"defp","public":false,"file":"lib/shop/accounts.ex","line_start":11,"line_end":15,"loc":5,"complexity":2,"documented":false,"specced":null}
{"record":"symbol","unit":"Shop.Billing","name":"charge","arity":2,"kind":"def","public":true,"file":"lib/shop/billing.ex","line_start":3,"line_end":8,"loc":6,"complexity":4,"documented":false,"specced":false}
{"record":"symbol","unit":"Shop.Inventory","name":"restock","arity":2,"kind":"def","public":true,"file":"lib/shop/inventory.ex","line_start":3,"line_end":6,"loc":4,"complexity":2,"documented":true,"specced":false}
{"record":"symbol","unit":"Shop.Ledger","name":"post_entry","arity":2,"kind":"def","public":true,"file":"lib/shop/ledger.ex","line_start":3,"line_end":6,"loc":4,"complexity":1,"documented":false,"specced":false}
{"record":"edge","kind":"remote_call","from_unit":"Shop.Accounts","from_symbol":{"name":"create_user","arity":1},"to_unit":"Shop.Billing","to_symbol":{"name":"charge","arity":2},"file":"lib/shop/accounts.ex","line":7}
{"record":"edge","kind":"import","from_unit":"Shop.Billing","from_symbol":null,"to_unit":"Shop.Accounts","to_symbol":null,"file":"lib/shop/billing.ex","line":1}
{"record":"edge","kind":"remote_call","from_unit":"Shop.Billing","from_symbol":{"name":"charge","arity":2},"to_unit":"Shop.Inventory","to_symbol":{"name":"restock","arity":2},"file":"lib/shop/billing.ex","line":6}
{"record":"edge","kind":"remote_call","from_unit":"Shop.Inventory","from_symbol":null,"to_unit":"Shop.Accounts","to_symbol":{"name":"create_user","arity":1},"file":"lib/shop/inventory.ex","line":5}
{"record":"edge","kind":"remote_call","from_unit":"Shop.Inventory","from_symbol":null,"to_unit":"Shop.Ledger","to_symbol":{"name":"post_entry","arity":2},"file":"lib/shop/inventory.ex","line":7}
{"record":"unresolved","phase":"source","ref":"Shop.Missing","reason":"module not found","file":"lib/shop/accounts.ex","line":9}
{"record":"unresolved","phase":"source","ref":"Shop.Accounts.legacy/0","reason":"function not found","file":"lib/shop/accounts.ex","line":18}
```

3. Create `test/fixtures/facts/exploration_minimal.jsonl` with exactly these four lines:

```jsonl
{"record":"header","schema_version":1,"language":"elixir","extractor":"gamio-extract-elixir","extractor_version":"0.1.0","toolchain":{"elixir":"1.20.3","otp":"29"},"root":"/tmp/gamio-minimal-root","created_at":"2026-12-21T10:00:00Z"}
{"record":"phase","name":"source","status":"ok","message":null,"counts":{"unit":1}}
{"record":"group","name":"solo","kind":"otp_app","path":".","external":false}
{"record":"unit","name":"Solo.Mod","kind":"module","group":"solo","file":"lib/solo.ex","line":1,"loc":3,"documented":false,"attributes":{}}
```

4. Create `test/support/exploration.ex` with `@moduledoc` and these
   public functions and specs:
   - `facts/0` returns `Gamio.Facts.file()`: read
     `test/fixtures/facts/exploration_v1.jsonl`, split on `"\n"`, call
     `Gamio.Facts.parse/1`, and return the parsed file.
   - `minimal_facts/0` returns `Gamio.Facts.file()`: the same for
     `test/fixtures/facts/exploration_minimal.jsonl`.
   - `seed/1` takes a db path and returns `:ok`: call
     `Gamio.Store.SQLite.Writer.write_run/3` with attrs
     `%{root: "/tmp/gamio-exploration-root", git_sha: "abc123", started_at: "2026-12-21T10:00:00Z", finished_at: "2026-12-21T10:00:01Z"}`
     and `[facts()]`, and return `:ok` when the result is
     `{:ok, %{run_id: _}}`.
   - `seed_minimal/1` takes a db path and returns `:ok`: the same with root
     `"/tmp/gamio-minimal-root"`, git_sha `"def456"`, the same times and
     `[minimal_facts()]`.
   - `seed_twice/1` takes a db path, calls `seed/1` twice and returns `:ok`.
   - `golden/1` takes a name and returns the decoded map of
     `test/golden/<name>.json` using `File.read!/1` and `Jason.decode!/1`.
5. Write the tests:

```elixir
defmodule Gamio.Test.ExplorationTest do
  use ExUnit.Case

  alias Gamio.Store.SQLite.Reader
  alias Gamio.Test.{Exploration, Sandbox}

  test "facts/0 parses the exploration fixture with its record counts" do
    parsed = Exploration.facts()
    assert parsed.header.language == "elixir"
    assert length(parsed.units) == 4
    assert length(parsed.symbols) == 6
    assert length(parsed.edges) == 5
    assert length(parsed.unresolved) == 2

    assert parsed.counts == %{
             "phase" => 2,
             "edge_kind" => 2,
             "group" => 2,
             "group_edge" => 1,
             "unit" => 4,
             "symbol" => 6,
             "edge" => 5,
             "unresolved" => 2
           }

    minimal = Exploration.minimal_facts()
    assert minimal.header.root == "/tmp/gamio-minimal-root"
    assert length(minimal.units) == 1
  end

  test "seed/1 and seed_twice/1 write readable runs" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "facts.db")

    assert Exploration.seed(db) == :ok
    assert {:ok, %{runs: [run], total: 1}} = Reader.list_runs(db, 20)
    assert run["id"] == 1
    assert run["root"] == "/tmp/gamio-exploration-root"
    assert run["languages"] == ["elixir"]

    db_two = Path.join(dir, "two.db")
    assert Exploration.seed_twice(db_two) == :ok
    assert {:ok, %{runs: [newest, older], total: 2}} = Reader.list_runs(db_two, 20)
    assert newest["id"] == 2
    assert older["id"] == 1
  end

  test "golden/1 decodes a golden file" do
    assert Exploration.golden("cli_unknown_command") == %{
             "ok" => false,
             "error" => "Unknown command: \"__no_such_command__\"."
           }
  end
end
```

**Red check:** `mix test test/support/exploration_test.exs` after writing the test and before writing the helper fails with `module Gamio.Test.Exploration is not available`.
**Validate:** `mix test test/support/exploration_test.exs`
**Expect:** exit 0, `3 tests, 0 failures`.
**If it fails:** check the fixture line count and JSON punctuation; `Gamio.Facts.parse/1` rejects a missing required field by naming its line.

### Step 8 — Store run resolution and describe data

**Covers:** AC6, AC3

**Files:**
- edit `lib/gamio/ports/fact_store.ex` — add `resolve_run/2` and `describe_run/2` callbacks
- edit `lib/gamio/store/sqlite.ex` — implement both callbacks with `@impl true`
- edit `lib/gamio/store/sqlite/reader.ex` — add `resolve_run/2` and `describe_run/2`
- edit `test/gamio/store/sqlite/reader_test.exs` — add the new tests

**Do:**
1. Append the tests below to `test/gamio/store/sqlite/reader_test.exs`
   (add `alias Gamio.Test.Exploration` next to the existing aliases).
2. In `lib/gamio/ports/fact_store.ex`, add exactly these callbacks with
   `@doc` false or concise comments as the file already does; signatures:

```elixir
@callback resolve_run(Gamio.Context.t(), pos_integer() | nil) ::
            {:ok, map()} | {:error, String.t()}

@callback describe_run(Gamio.Context.t(), pos_integer()) ::
            {:ok, %{languages: [String.t()], edge_kinds: [map()]}} | {:error, String.t()}
```

3. In `lib/gamio/store/sqlite.ex`, implement both callbacks with
   `@impl true`, `@spec` and delegation:
   - `resolve_run(ctx, requested)` calls
     `Reader.resolve_run(ctx.db_path, requested)`;
   - `describe_run(ctx, run_id)` calls
     `Reader.describe_run(ctx.db_path, run_id)`.
4. In `lib/gamio/store/sqlite/reader.ex`, add two public functions with
   `@doc` and `@spec`:
   - `resolve_run(db_path, requested)` returns
     `{:ok, map()} | {:error, String.t()}`. Open the store with
     `SQLite.open_readonly/1`, close the connection on every path, and:
     1. When the `runs` table does not exist, return SS1 with the path.
     2. With `requested == nil`, run
        `SELECT id, root, git_sha, started_at, finished_at FROM runs ORDER BY id DESC LIMIT 1`;
        with no rows return SS1.
     3. With a positive integer `requested`, run
        `SELECT id, root, git_sha, started_at, finished_at FROM runs WHERE id = ?`
        binding `[requested]`; with no rows return SS2 with the path and id.
     4. Read `SELECT language FROM run_sources WHERE run_id = ? ORDER BY language`
        and return the map
        `%{"id" => id, "root" => root, "git_sha" => sha, "started_at" => started, "finished_at" => finished, "languages" => languages}`.
   - `describe_run(db_path, run_id)` returns
     `{:ok, %{languages: [String.t()], edge_kinds: [map()]}} | {:error, String.t()}`.
     Open read-only, close on every path, read
     `SELECT language FROM run_sources WHERE run_id = ? ORDER BY language`,
     then
     `SELECT language, name, compile_time, meaning FROM edge_kinds WHERE run_id = ? ORDER BY language, name`,
     and map each edge kind to
     `%{"language" => language, "name" => name, "compile_time" => compile_time == 1, "meaning" => meaning}`.
     Return the two lists as `%{languages: languages, edge_kinds: kinds}`.
5. Add the tests to `test/gamio/store/sqlite/reader_test.exs`:

```elixir
  test "resolve_run returns the newest run by default and a requested run by id" do
    {_dir, db_path} = fresh_db()
    assert Exploration.seed(db_path) == :ok
    assert Exploration.seed_minimal(db_path) == :ok

    assert {:ok, newest} = Reader.resolve_run(db_path, nil)
    assert newest["id"] == 2
    assert newest["root"] == "/tmp/gamio-minimal-root"
    assert newest["git_sha"] == "def456"
    assert newest["languages"] == ["elixir"]
    assert Map.has_key?(newest, "started_at")
    assert Map.has_key?(newest, "finished_at")

    assert {:ok, older} = Reader.resolve_run(db_path, 1)
    assert older["id"] == 1
    assert older["root"] == "/tmp/gamio-exploration-root"
  end

  test "resolve_run errors when there are no runs or the id is missing" do
    {dir, _db_path} = fresh_db()
    empty = Path.join(dir, "empty.db")
    File.touch!(empty)

    assert Reader.resolve_run(empty, nil) ==
             {:error, "No runs in the store at #{empty}. Run gamio collect first."}

    {_dir2, db_path} = fresh_db()
    Exploration.seed(db_path)

    assert Reader.resolve_run(db_path, 9) ==
             {:error, "The store at #{db_path} has no run 9. Run gamio runs to list them."}
  end

  test "describe_run returns run languages and declared edge kinds sorted" do
    {_dir, db_path} = fresh_db()
    Exploration.seed(db_path)

    assert Reader.describe_run(db_path, 1) ==
             {:ok,
              %{
                languages: ["elixir"],
                edge_kinds: [
                  %{
                    "language" => "elixir",
                    "name" => "import",
                    "compile_time" => true,
                    "meaning" => "an imported module"
                  },
                  %{
                    "language" => "elixir",
                    "name" => "remote_call",
                    "compile_time" => false,
                    "meaning" => "a call to another module"
                  }
                ]
              }}
  end
```

**Red check:** `mix test test/gamio/store/sqlite/reader_test.exs` after adding the tests and before adding the reader functions fails with `undef` for `Reader.resolve_run/2`.
**Validate:** `mix test test/gamio/store/sqlite/reader_test.exs`
**Expect:** exit 0, `9 tests, 0 failures`.
**If it fails:** confirm the connection is closed before returning an error path and that `describe_run` maps `compile_time` 1 to `true` and 0 to `false`.

### Step 9 — Shared plumbing for read commands

**Covers:** AC6, AC11

**Files:**
- create `lib/gamio/commands/read.ex`
- create `test/gamio/commands/read_test.exs`

**Do:**
1. Write the test file first, exactly as below.
2. Create `lib/gamio/commands/read.ex` with `@moduledoc` and these public
   functions and specs:
   - `@spec context(map(), keyword()) :: Gamio.Context.t()`: `cwd =
     opts["cwd"]`; `db_path = Map.get(opts, "db") || Path.join(cwd, ".gamio/facts.db")`;
     return `Gamio.Context.new(db_path, adapters[:store], adapters[:git])`.
   - `@spec resolve_run(map(), keyword(), Gamio.Context.t()) :: {:ok, map()} | {:error, String.t()}`:
     when `opts["run"]` is absent pass `nil`; otherwise parse with
     `Integer.parse(value)` requiring a rest of `""` and a value greater
     than 0, returning SR1 on any other value; call
     `adapters[:store].resolve_run(ctx, requested)`.
   - `@spec limit(map()) :: {:ok, pos_integer()} | {:error, String.t()}`:
     call `bounded_positive(opts, "limit", 100, 1000)`.
   - `@spec cursor(map()) :: {:ok, non_neg_integer()} | {:error, String.t()}`:
     absent returns `{:ok, 0}`; otherwise `Integer.parse(value)` requiring a
     rest of `""` and a value of 0 or more, returning SR3 on any other value.
   - `@spec bounded_positive(map(), String.t(), pos_integer(), pos_integer()) ::
     {:ok, pos_integer()} | {:error, String.t()}`: absent returns
     `{:ok, default}`; otherwise `Integer.parse(value)` requiring a rest of
     `""` and a value from 1 to `max` inclusive, returning SR6 with `NAME`
     and `MAX` filled.
   - `@spec no_args([String.t()], String.t()) :: :ok | {:error, String.t()}`:
     `[]` returns `:ok`; other lists return SR4 with the command filled.
   - `@spec one_arg([String.t()], String.t(), String.t()) ::
     {:ok, String.t()} | {:error, String.t()}`: `[value]` returns
     `{:ok, value}`; other lists return SR5 with the command and
     description filled.
3. Write the tests:

```elixir
defmodule Gamio.Commands.ReadTest do
  use ExUnit.Case, async: true

  alias Gamio.Commands.Read

  defmodule FakeStore do
    def resolve_run(%Gamio.Context{}, requested), do: {:ok, %{"requested" => requested}}
  end

  test "context/2 uses --db or the cwd default" do
    adapters = [store: FakeStore, git: nil]
    ctx = Read.context(%{"cwd" => "/tmp/project"}, adapters)
    assert ctx.db_path == "/tmp/project/.gamio/facts.db"
    assert ctx.store == FakeStore
    assert ctx.git == nil

    ctx_two = Read.context(%{"cwd" => "/tmp/project", "db" => "/x.db"}, adapters)
    assert ctx_two.db_path == "/x.db"
  end

  test "resolve_run/3 passes nil for no --run and the parsed id for --run" do
    adapters = [store: FakeStore, git: nil]
    ctx = Gamio.Context.new("/tmp/facts.db", FakeStore, nil)

    assert Read.resolve_run(%{"cwd" => "/tmp/project"}, adapters, ctx) ==
             {:ok, %{"requested" => nil}}

    assert Read.resolve_run(%{"cwd" => "/tmp/project", "run" => "1"}, adapters, ctx) ==
             {:ok, %{"requested" => 1}}

    for bad <- ["0", "-1", "abc", "1.5"] do
      assert Read.resolve_run(%{"cwd" => "/tmp/project", "run" => bad}, adapters, ctx) ==
               {:error, "Option --run needs a positive integer."}
    end
  end

  test "limit/1 and bounded_positive/4 enforce positive bounds" do
    assert Read.limit(%{}) == {:ok, 100}
    assert Read.limit(%{"limit" => "1"}) == {:ok, 1}
    assert Read.limit(%{"limit" => "1000"}) == {:ok, 1000}

    for bad <- ["0", "1001", "-1", "abc", "1.5"] do
      assert Read.limit(%{"limit" => bad}) ==
               {:error, "Option --limit needs a positive integer no larger than 1000."}
    end

    assert Read.bounded_positive(%{"depth" => "3"}, "depth", 1, 3) == {:ok, 3}

    assert Read.bounded_positive(%{"depth" => "4"}, "depth", 1, 3) ==
             {:error, "Option --depth needs a positive integer no larger than 3."}
  end

  test "cursor/1 defaults to 0 and accepts non-negative integers" do
    assert Read.cursor(%{}) == {:ok, 0}
    assert Read.cursor(%{"cursor" => "0"}) == {:ok, 0}
    assert Read.cursor(%{"cursor" => "5"}) == {:ok, 5}

    for bad <- ["-1", "abc", "1.5"] do
      assert Read.cursor(%{"cursor" => bad}) ==
               {:error, "Option --cursor needs a non-negative integer."}
    end
  end

  test "no_args/2 and one_arg/3 enforce argument counts with exact messages" do
    assert Read.no_args([], "describe") == :ok

    assert Read.no_args(["x"], "describe") ==
             {:error, ~s{Command "describe" takes no arguments.}}

    assert Read.one_arg(["SELECT 1"], "query", "the SQL statement") == {:ok, "SELECT 1"}

    assert Read.one_arg([], "query", "the SQL statement") ==
             {:error, ~s{Command "query" takes one argument: the SQL statement.}}

    assert Read.one_arg(["a", "b"], "module", "the unit name") ==
             {:error, ~s{Command "module" takes one argument: the unit name.}}
  end
end
```

**Red check:** `mix test test/gamio/commands/read_test.exs` after writing the test and before writing the module fails with `module Gamio.Commands.Read is not available`.
**Validate:** `mix test test/gamio/commands/read_test.exs`
**Expect:** exit 0, `5 tests, 0 failures`.
**If it fails:** parse integers with `Integer.parse/1` and require the rest to be `""`; `String.to_integer/1` raises on bad input.

### Step 10 — Run-scoped, paginated store queries

**Covers:** AC1, AC2, AC5, AC6, AC13

**Files:**
- edit `lib/gamio/ports/fact_store.ex` — add the `query/6` callback
- edit `lib/gamio/store/sqlite.ex` — implement `query/6` with `@impl true`
- edit `lib/gamio/store/sqlite/reader.ex` — add `query/6`
- edit `test/gamio/store/sqlite/reader_test.exs` — add the new tests

**Do:**
1. Append the tests below to `test/gamio/store/sqlite/reader_test.exs`.
2. In `lib/gamio/ports/fact_store.ex`, add:

```elixir
@callback query(Gamio.Context.t(), pos_integer(), String.t(), [term()], pos_integer(), non_neg_integer()) ::
            {:ok, %{columns: [String.t()], rows: [map()], total: non_neg_integer(), truncated: boolean()}}
            | {:error, String.t()}
```

3. In `lib/gamio/store/sqlite.ex`, implement with `@impl true`, `@spec`
   and delegation to `Reader.query(ctx.db_path, run_id, sql, params, limit, offset)`.
4. In `lib/gamio/store/sqlite/reader.ex`, add
   `query(db_path, run_id, sql, params, limit, offset)` with `@doc` and
   `@spec`. Implement it with these rules:
   1. Open the store with `SQLite.open_readonly/1` and close the
      connection on every result path.
   2. Create temporary views on the connection for the run-scoped tables.
      Use `CREATE TEMP VIEW NAME AS SELECT * FROM main.NAME WHERE COLUMN = RUN_ID`,
      with `NAME/COLUMN` for `runs/id` and for each of the twelve tables
      `run_sources`, `phase_results`, `phase_counts`, `source_toolchains`,
      `edge_kinds`, `groups`, `group_edges`, `units`, `unit_attributes`,
      `symbols`, `edges`, `unresolved` with column `run_id`. `run_id` is
      the integer argument. Any `execute/2` error returns SS4 with the
      reason formatted as described in rule 6.
   3. Prepare the original `sql` statement (before wrapping it) and read
      its parameter count with `Exqlite.Sqlite3.bind_parameter_count(stmt)`.
      When that count differs from `length(params)`, release the statement
      and return SS3 with the expected count and `length(params)`. Then
      read its columns with `Exqlite.Sqlite3.columns(conn, stmt)`: if
      `columns` has a repeated name, release the statement and return SS5
      with the first duplicated name in column order. The wrapper in rule 5
      would rename duplicates, so this check must happen on the original
      statement. Release the statement without binding or executing it.
   4. Call `Gamio.Query.Builder.paginate(sql)` to get `count_sql` and
      `page_sql`. Execute the count statement: prepare `count_sql`, bind
      `params`, run `fetch_all/2`, release the statement and take the
      single integer total from the first row.
   5. Prepare `page_sql`; bind `params ++ [limit, offset]`, run
      `fetch_all/2`, release the statement. The page query has two more
      placeholders than the original SQL, so check
      `bind_parameter_count/1` equals `length(params) + 2` before binding
      and return SS3 when it differs.
   6. On any prepare, bind or fetch error return SS4 where `REASON` is the
      binary reason as-is or `inspect(reason)` for any other term.
   7. Turn each row into a string-keyed map by zipping `columns` with the
      row; `truncated` is `offset + length(rows) < total`. Return
      `{:ok, %{columns: columns, rows: row_maps, total: total, truncated: truncated}}`.
5. Add the tests:

```elixir
  test "query scopes table names to the selected run and main reaches all runs" do
    {_dir, db_path} = fresh_db()
    write(db_path, [parsed_file()])
    Exploration.seed(db_path)

    assert {:ok, %{rows: [%{"n" => 2}], total: 1, truncated: false}} =
             Reader.query(db_path, 1, "SELECT COUNT(*) AS n FROM units", [], 100, 0)

    assert {:ok, %{rows: [%{"n" => 4}]}} =
             Reader.query(db_path, 2, "SELECT COUNT(*) AS n FROM units", [], 100, 0)

    assert {:ok, %{rows: [%{"n" => 6}]}} =
             Reader.query(db_path, 1, "SELECT COUNT(*) AS n FROM main.units", [], 100, 0)

    assert {:ok, %{rows: [%{"id" => 1}]}} =
             Reader.query(db_path, 1, "SELECT id FROM runs", [], 100, 0)
  end

  test "query paginates, counts with WITH queries and returns column-keyed rows" do
    {_dir, db_path} = fresh_db()
    Exploration.seed(db_path)

    assert {:ok, first} =
             Reader.query(db_path, 1, "SELECT name FROM units ORDER BY name", [], 2, 0)

    assert first.columns == ["name"]
    assert first.rows == [%{"name" => "Shop.Accounts"}, %{"name" => "Shop.Billing"}]
    assert first.total == 4
    assert first.truncated == true

    assert {:ok, second} =
             Reader.query(db_path, 1, "SELECT name FROM units ORDER BY name", [], 2, 2)

    assert second.rows == [%{"name" => "Shop.Inventory"}, %{"name" => "Shop.Ledger"}]
    assert second.total == 4
    assert second.truncated == false

    sql = "WITH u AS (SELECT name FROM units) SELECT name FROM u ORDER BY name DESC"

    assert {:ok, %{rows: [%{"name" => "Shop.Ledger"} | _], total: 4, truncated: false}} =
             Reader.query(db_path, 1, sql, [], 10, 0)
  end

  test "query rejects duplicate columns, wrong parameter counts and invalid SQL" do
    {_dir, db_path} = fresh_db()
    Exploration.seed(db_path)

    assert Reader.query(db_path, 1, "SELECT name AS x, kind AS x FROM units", [], 100, 0) ==
             {:error, ~s{The query returns duplicate column name "x".}}

    assert Reader.query(db_path, 1, "SELECT ? AS a, ? AS b", [1], 100, 0) ==
             {:error, "The query expects 2 parameter(s), got 1."}

    assert Reader.query(db_path, 1, "SELECT ? AS a, ? AS b", [1, 2, 3], 100, 0) ==
             {:error, "The query expects 2 parameter(s), got 3."}

    assert {:error, "The query failed: " <> _rest} =
             Reader.query(db_path, 1, "SELECT FROM units", [], 100, 0)
  end

  test "query leaves the store file unchanged" do
    {dir, db_path} = fresh_db()
    Exploration.seed(db_path)
    before = {File.read!(db_path), dir |> File.ls!() |> Enum.sort()}

    assert {:ok, _result} =
             Reader.query(db_path, 1, "SELECT name FROM units", [], 100, 0)

    assert {File.read!(db_path), dir |> File.ls!() |> Enum.sort()} == before
  end
```

**Red check:** `mix test test/gamio/store/sqlite/reader_test.exs` after adding the tests and before adding `Reader.query/6` fails with `undef` for `Reader.query/6`.
**Validate:** `mix test test/gamio/store/sqlite/reader_test.exs`
**Expect:** exit 0, `13 tests, 0 failures`.
**If it fails:** if `CREATE TEMP VIEW` returns a read-only error, stop and report (assumption in product doc §2.4); do not open the store writable. If the `WITH` count test fails, stop and report the SQLite error.

### Step 11 — Module dossier read

**Covers:** AC7, AC8

**Files:**
- edit `lib/gamio/ports/fact_store.ex` — add the `module_info/4` callback
- edit `lib/gamio/store/sqlite.ex` — implement `module_info/4` with `@impl true`
- edit `lib/gamio/store/sqlite/reader.ex` — add `module_info/4`
- edit `test/gamio/store/sqlite/reader_test.exs` — add the new tests

**Do:**
1. Append the tests below to `test/gamio/store/sqlite/reader_test.exs`.
2. In `lib/gamio/ports/fact_store.ex`, add:

```elixir
@callback module_info(Gamio.Context.t(), pos_integer(), String.t(), pos_integer()) ::
            {:ok, map()} | {:error, String.t()}
```

3. In `lib/gamio/store/sqlite.ex`, implement with `@impl true`, `@spec`
   and delegation to `Reader.module_info(ctx.db_path, run_id, name, depth)`.
4. In `lib/gamio/store/sqlite/reader.ex`, add
   `module_info(db_path, run_id, name, depth)` with `@doc` and `@spec`.
   It returns `{:ok, dossier}` where `dossier` has exactly the string keys
   `"unit"`, `"symbols"`, `"incoming"`, `"outgoing"`, `"unresolved"` and
   `"neighbors"`. Implement it with these rules:
   1. Open the store read-only and close the connection on every result
      path (use one connection for every query in this function).
   2. Read units with
      `SELECT language, name, kind, group_name, file, line, loc, documented FROM units WHERE run_id = ? AND name = ? ORDER BY language`.
      With no row return SS6. With more than one row, collect the languages
      in row order and return SS7 with them joined by `", "`.
   3. With the single unit row, read attributes:
      `SELECT key, position, value_type, value FROM unit_attributes WHERE run_id = ? AND language = ? AND unit_name = ? ORDER BY key, position`.
      Group rows by key in query order. For a key with one row, decode by
      `value_type`: `"string"` is the binary, `"integer"` is
      `String.to_integer/1`, `"boolean"` is `value == "true"`, `"null"` is
      `nil`, `"json"` is `Jason.decode!(value)`. For a key with several rows,
      decode each row the same way and return the list in position order.
      Build the unit map with keys
      `%{"language" => language, "name" => name, "kind" => kind, "group" => group_name, "file" => file, "line" => line, "loc" => loc, "documented" => documented == 1, "attributes" => attributes_map}`.
   4. Read symbols with
      `SELECT language, name, arity, kind, public, file, line_start, line_end, loc, complexity, documented, specced FROM symbols WHERE run_id = ? AND language = ? AND unit_name = ? ORDER BY name, arity, kind`.
      Map each row to keys `language, name, arity, kind, public (public == 1), file, line_start, line_end, loc, complexity, documented (documented == 1), specced` where specced is `nil` for null, otherwise `specced == 1`.
   5. Read edges with one query selecting
      `language, kind, from_unit, from_symbol_name, from_symbol_arity, to_unit, to_symbol_name, to_symbol_arity, file, line`
      from `edges` where `run_id = ?` and `(from_unit = ? OR to_unit = ?)`.
      Build each edge map with keys `language, kind, from_unit, from_symbol, to_unit, to_symbol, file, line`; a symbol is `nil` when its name column is null, otherwise `%{"name" => name, "arity" => arity}`. Put edges with `from_unit == name` in `outgoing` sorted by `{to_unit, kind, file, line}` and edges with `to_unit == name` in `incoming` sorted by `{from_unit, kind, file, line}`.
   6. Read all unresolved rows for the run:
      `SELECT language, phase, ref, reason, file, line FROM unresolved WHERE run_id = ? ORDER BY phase, ref, file, line`.
      Keep refs equal to `name` or starting with `name <> "."`; map each to
      `%{"language" => ..., "phase" => ..., "ref" => ..., "reason" => ..., "file" => ..., "line" => ...}`.
   7. Read neighbours by breadth-first search over all edges of the run:
      fetch `SELECT language, from_unit, to_unit FROM edges WHERE run_id = ?`;
      start from `{unit_language, name}`; repeat `depth` times: from the
      current frontier take every edge in either direction where one
      endpoint equals a frontier key and add the other endpoint not yet
      visited; replace the frontier with the newly added keys. After the
      last hop, remove the starting key and fetch each visited unit with
      `SELECT language, name, kind, group_name, file, line, loc FROM units WHERE run_id = ? AND language = ? AND name = ?`.
      Map each to
      `%{"language" => ..., "name" => ..., "kind" => ..., "group" => group_name, "file" => ..., "line" => ..., "loc" => ...}`
      and sort by `{language, name}`.
   8. Return `{:ok, %{"unit" => unit, "symbols" => symbols, "incoming" => incoming, "outgoing" => outgoing, "unresolved" => unresolved, "neighbors" => neighbors}}`.
5. Add the tests:

```elixir
  test "module_info returns unit facts, attributes, symbols, in/out edges and unresolved references" do
    {_dir, db_path} = fresh_db()
    Exploration.seed(db_path)

    assert {:ok, dossier} = Reader.module_info(db_path, 1, "Shop.Accounts", 1)

    assert dossier["unit"] == %{
             "language" => "elixir",
             "name" => "Shop.Accounts",
             "kind" => "module",
             "group" => "shop",
             "file" => "lib/shop/accounts.ex",
             "line" => 1,
             "loc" => 20,
             "documented" => true,
             "attributes" => %{"behaviours" => ["GenServer"], "struct" => true}
           }

    assert Enum.map(dossier["symbols"], & &1["name"]) == ["create_user", "find_user", "validate"]

    assert [outgoing] = dossier["outgoing"]
    assert outgoing["kind"] == "remote_call"
    assert outgoing["to_unit"] == "Shop.Billing"
    assert outgoing["from_symbol"] == %{"name" => "create_user", "arity" => 1}
    assert outgoing["to_symbol"] == %{"name" => "charge", "arity" => 2}

    assert Enum.map(dossier["incoming"], & &1["from_unit"]) == ["Shop.Billing", "Shop.Inventory"]

    assert [unresolved] = dossier["unresolved"]
    assert unresolved["ref"] == "Shop.Accounts.legacy/0"
    assert unresolved["reason"] == "function not found"
    assert unresolved["line"] == 18

    assert Enum.map(dossier["neighbors"], & &1["name"]) == ["Shop.Billing", "Shop.Inventory"]
  end

  test "module_info reconstructs nested attribute JSON" do
    {_dir, db_path} = fresh_db()
    Exploration.seed(db_path)

    assert {:ok, dossier} = Reader.module_info(db_path, 1, "Shop.Billing", 1)

    assert dossier["unit"]["attributes"] == %{
             "meta" => %{"owner" => "core"},
             "tags" => ["a", "b"]
           }
  end

  test "module_info depth adds farther neighbours" do
    {_dir, db_path} = fresh_db()
    Exploration.seed(db_path)

    assert {:ok, one} = Reader.module_info(db_path, 1, "Shop.Accounts", 1)
    assert Enum.map(one["neighbors"], & &1["name"]) == ["Shop.Billing", "Shop.Inventory"]

    assert {:ok, two} = Reader.module_info(db_path, 1, "Shop.Accounts", 2)

    assert Enum.map(two["neighbors"], & &1["name"]) ==
             ["Shop.Billing", "Shop.Inventory", "Shop.Ledger"]
  end

  test "module_info errors for an unknown unit naming it and the run" do
    {_dir, db_path} = fresh_db()
    Exploration.seed(db_path)

    assert Reader.module_info(db_path, 1, "Nope", 1) ==
             {:error, ~s{Run 1 has no unit named "Nope".}}
  end
```

**Red check:** `mix test test/gamio/store/sqlite/reader_test.exs` after adding the tests and before adding `Reader.module_info/4` fails with `undef` for `Reader.module_info/4`.
**Validate:** `mix test test/gamio/store/sqlite/reader_test.exs`
**Expect:** exit 0, `17 tests, 0 failures`.
**If it fails:** check the `ORDER BY` clauses named above; symbol order and incoming edge order are asserted exactly.

### Step 12 — Graph read

**Covers:** AC9, AC11

**Files:**
- edit `lib/gamio/ports/fact_store.ex` — add the `graph/3` callback
- edit `lib/gamio/store/sqlite.ex` — implement `graph/3` with `@impl true`
- edit `lib/gamio/store/sqlite/reader.ex` — add `graph/3`
- edit `test/gamio/store/sqlite/reader_test.exs` — add the new tests

**Do:**
1. Append the tests below to `test/gamio/store/sqlite/reader_test.exs`.
2. In `lib/gamio/ports/fact_store.ex`, add:

```elixir
@callback graph(Gamio.Context.t(), pos_integer(), map()) ::
            {:ok, map()} | {:error, String.t()}
```

3. In `lib/gamio/store/sqlite.ex`, implement with `@impl true`, `@spec`
   and delegation to `Reader.graph(ctx.db_path, run_id, opts)`.
4. In `lib/gamio/store/sqlite/reader.ex`, add `graph(db_path, run_id, opts)`
   with `@doc` and `@spec`. `opts` is a map with atom keys
   `scope: :all | {:unit, String.t()} | {:group, String.t()}`,
   `direction: "out" | "in" | "both"`, `depth: pos_integer()`,
   `edge_kinds: [String.t()] | nil`. Return `{:ok, %{"nodes" => nodes, "edges" => edges}}`.
   Implement with these rules:
   1. Open the store read-only and close the connection on every path.
   2. Read declared kinds: `SELECT language, name FROM edge_kinds WHERE run_id = ? ORDER BY language, name`.
      Build the sorted unique list of declared kind names. When
      `opts.edge_kinds` is `nil`, allowed kinds are that list. When it is a
      list, every name must be in the declared names; otherwise return SS10
      when the declared list is empty or SS9 with the sorted, joined
      declared names.
   3. Validate the scope: `:all` needs no lookup; `{:unit, name}` reads
      `SELECT language, name FROM units WHERE run_id = ? AND name = ? ORDER BY language`,
      returns SS6 when empty and SS7 when it lists several languages, and
      uses those `{language, name}` keys as seeds; `{:group, name}` reads
      `SELECT language FROM groups WHERE run_id = ? AND name = ? ORDER BY language`,
      returns SS8 when empty, then reads
      `SELECT language, name FROM units WHERE run_id = ? AND group_name = ? ORDER BY language, name`
      and uses those keys as seeds (an empty list of units is allowed).
   4. Read the edges of the run that have an allowed kind:
      select `language, kind, from_unit, from_symbol_name, from_symbol_arity, to_unit, to_symbol_name, to_symbol_arity, file, line`
      from `edges` where `run_id = ?` and `kind IN (?, ...)` with params
      `[run_id | allowed_kinds]`; when the allowed list is empty, use no
      edges. Map each row to keys
      `language, kind, from_unit, from_symbol, to_unit, to_symbol, file, line`
      with the same nested symbol rule as `module_info/4`.
   5. Choose node keys. For `:all`, read all units of the run with
      `SELECT language, name, kind, group_name, file, line, loc FROM units WHERE run_id = ? ORDER BY language, name`
      and take every `{language, name}`. For a scoped search, start from the
      seed keys and repeat `depth` times: from the current frontier add
      every edge endpoint joined to a frontier key in the direction
      (`"out"` follows `from_unit -> to_unit`, `"in"` follows
      `to_unit -> from_unit`, `"both"` both ways, always within the same
      language) that is not yet visited; replace the frontier with the new
      keys. Take the visited keys as the node keys.
   6. Read all units of the run ordered by `language, name` with the query
      in rule 5.5, keep those whose `{language, name}` is in the node key
      set, and map each to
      `%{"language" => language, "name" => name, "kind" => kind, "group" => group_name, "file" => file, "line" => line, "loc" => loc}`.
      Sort nodes by `{language, name}`.
   7. Keep the edges from rule 5.4 whose `{language, from_unit}` and
      `{language, to_unit}` are both in the node key set, sorted by
      `{language, from_unit, to_unit, kind, file, line || 0}`.
   8. Return `{:ok, %{"nodes" => nodes, "edges" => kept_edges}}`.
5. Add the tests:

```elixir
  test "graph returns all units and edges sorted for scope all" do
    {_dir, db_path} = fresh_db()
    Exploration.seed(db_path)

    opts = %{scope: :all, direction: "both", depth: 1, edge_kinds: nil}
    assert {:ok, graph} = Reader.graph(db_path, 1, opts)

    assert Enum.map(graph["nodes"], & &1["name"]) ==
             ["Shop.Accounts", "Shop.Billing", "Shop.Inventory", "Shop.Ledger"]

    assert length(graph["edges"]) == 5
    first = hd(graph["edges"])
    assert first["from_unit"] == "Shop.Accounts"
    assert first["to_unit"] == "Shop.Billing"
    assert first["kind"] == "remote_call"
    assert first["from_symbol"] == %{"name" => "create_user", "arity" => 1}
  end

  test "graph scopes to a unit with direction and depth" do
    {_dir, db_path} = fresh_db()
    Exploration.seed(db_path)

    opts = %{scope: {:unit, "Shop.Inventory"}, direction: "out", depth: 1, edge_kinds: nil}
    assert {:ok, graph} = Reader.graph(db_path, 1, opts)

    assert Enum.map(graph["nodes"], & &1["name"]) ==
             ["Shop.Accounts", "Shop.Inventory", "Shop.Ledger"]

    assert Enum.map(graph["edges"], &{&1["from_unit"], &1["to_unit"]}) ==
             [{"Shop.Inventory", "Shop.Accounts"}, {"Shop.Inventory", "Shop.Ledger"}]

    deeper = %{scope: {:unit, "Shop.Inventory"}, direction: "out", depth: 2, edge_kinds: nil}
    assert {:ok, deep} = Reader.graph(db_path, 1, deeper)
    assert length(deep["nodes"]) == 4
    assert length(deep["edges"]) == 5

    incoming = %{scope: {:unit, "Shop.Inventory"}, direction: "in", depth: 1, edge_kinds: nil}
    assert {:ok, inc} = Reader.graph(db_path, 1, incoming)
    assert Enum.map(inc["nodes"], & &1["name"]) == ["Shop.Billing", "Shop.Inventory"]
    assert length(inc["edges"]) == 1
  end

  test "graph scopes to a group and filters edge kinds" do
    {_dir, db_path} = fresh_db()
    Exploration.seed(db_path)

    opts = %{scope: {:group, "shop"}, direction: "both", depth: 1, edge_kinds: nil}
    assert {:ok, graph} = Reader.graph(db_path, 1, opts)
    assert length(graph["nodes"]) == 4
    assert length(graph["edges"]) == 5

    empty_group = %{scope: {:group, "dep"}, direction: "both", depth: 1, edge_kinds: nil}
    assert {:ok, %{"nodes" => [], "edges" => []}} = Reader.graph(db_path, 1, empty_group)

    import_only = %{scope: :all, direction: "both", depth: 1, edge_kinds: ["import"]}
    assert {:ok, filtered} = Reader.graph(db_path, 1, import_only)
    assert length(filtered["nodes"]) == 4
    assert [edge] = filtered["edges"]
    assert edge["kind"] == "import"
  end

  test "graph errors name unknown units, groups and edge kinds" do
    {_dir, db_path} = fresh_db()
    Exploration.seed(db_path)

    opts = %{scope: {:unit, "Nope"}, direction: "both", depth: 1, edge_kinds: nil}

    assert Reader.graph(db_path, 1, opts) ==
             {:error, ~s{Run 1 has no unit named "Nope".}}

    group_opts = %{scope: {:group, "nope"}, direction: "both", depth: 1, edge_kinds: nil}

    assert Reader.graph(db_path, 1, group_opts) ==
             {:error, ~s{Run 1 has no group named "nope".}}

    kind_opts = %{scope: :all, direction: "both", depth: 1, edge_kinds: ["nope"]}

    assert Reader.graph(db_path, 1, kind_opts) ==
             {:error, ~s{Unknown edge kind "nope" for run 1. Valid edge kinds: import, remote_call.}}
  end

  test "graph handles a run without edge kinds" do
    {_dir, db_path} = fresh_db()
    Exploration.seed_minimal(db_path)

    opts = %{scope: :all, direction: "both", depth: 1, edge_kinds: nil}
    assert {:ok, %{"nodes" => [%{"name" => "Solo.Mod"}], "edges" => []}} = Reader.graph(db_path, 1, opts)

    bad = %{scope: :all, direction: "both", depth: 1, edge_kinds: ["import"]}

    assert Reader.graph(db_path, 1, bad) ==
             {:error, ~s{Unknown edge kind "import" for run 1. The run declares no edge kinds.}}
  end
```

**Red check:** `mix test test/gamio/store/sqlite/reader_test.exs` after adding the tests and before adding `Reader.graph/3` fails with `undef` for `Reader.graph/3`.
**Validate:** `mix test test/gamio/store/sqlite/reader_test.exs`
**Expect:** exit 0, `22 tests, 0 failures`.
**If it fails:** scope all includes isolated units; a scoped search removes the starting unit only from `neighbors`, never from `graph` nodes; check the edge sort key and the allowed-kind query params order.

### Step 13 — Describe command

**Covers:** AC3, AC4, AC6, AC11, AC12, AC13

**Files:**
- create `lib/gamio/commands/describe.ex`
- edit `lib/gamio/api.ex` — add the `Describe` alias and the `"describe"` clause
- create `test/gamio/commands/describe_test.exs`
- create `test/golden/describe.json`

**Do:**
1. Write the test file first, exactly as below.
2. Create `lib/gamio/commands/describe.ex` with `@moduledoc` and
   `@spec run([String.t()], map(), keyword()) :: {:ok, map()} | {:error, String.t()}`.
   Implement `run/3`:
   1. `Options.validate(opts, "describe", ["topic", "run", "db"])`, then
      `Read.no_args(args, "describe")`, then parse `opts["topic"]`.
   2. Topic parsing: absent returns `{:ok, nil}`; `"tables"` returns
      `{:ok, :tables}`; `"edge_kinds"` returns `{:ok, :edge_kinds}`;
      `"analyses"` returns `{:ok, :analyses}`; `"table:" <> name` returns
      `{:ok, {:table, name}}` when `Schema.table(name)` is not `nil`; every
      other value returns `{:error, SD1}` naming the value.
   3. Build the context with `Read.context(opts, adapters)`, resolve the run
      with `Read.resolve_run(opts, adapters, ctx)`, and call
      `adapters[:store].describe_run(ctx, run["id"])` to get
      `%{languages: languages, edge_kinds: edge_kinds}`.
   4. Build the data map by topic:
      - `nil`: `%{"run_id" => run["id"], "tables" => Schema.tables(), "edge_kinds" => edge_kinds, "analyses" => Gamio.Analysis.Catalog.list(languages)}`
      - `:tables`: `%{"run_id" => run["id"], "tables" => Schema.tables()}`
      - `:edge_kinds`: `%{"run_id" => run["id"], "edge_kinds" => edge_kinds}`
      - `:analyses`: `%{"run_id" => run["id"], "analyses" => Gamio.Analysis.Catalog.list(languages)}`
      - `{:table, name}`: `%{"run_id" => run["id"], "table" => Schema.table(name)}`
   5. Return `{:ok, %{data: data, warnings: []}}`.
3. In `lib/gamio/api.ex`, add `Describe` to the command alias list and add a
   clause matching the existing `"runs"` clause:

```elixir
def run("describe", args, opts) do
  case Map.fetch(opts, "cwd") do
    {:ok, cwd} when is_binary(cwd) -> Describe.run(args, opts, @adapters)
    _ -> {:error, "The working directory is missing from the options."}
  end
end
```

4. Write the tests:

```elixir
defmodule Gamio.Commands.DescribeTest do
  use ExUnit.Case

  alias Gamio.Interface.CLI
  alias Gamio.Test.{Exploration, Sandbox}

  defp seed do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "facts.db")
    :ok = Exploration.seed(db)
    {dir, db}
  end

  defp call(db, dir, args, extra \\ %{}) do
    Gamio.API.run("describe", args, Map.merge(%{"cwd" => dir, "db" => db}, extra))
  end

  defp snapshot(db, dir), do: {File.read!(db), dir |> File.ls!() |> Enum.sort()}

  test "plain describe lists every table, the run's edge kinds and an empty analyses list" do
    {dir, db} = seed()
    assert {:ok, %{data: data, warnings: []}} = call(db, dir, [], %{"run" => "1"})

    assert data["run_id"] == 1
    assert length(data["tables"]) == 14

    units = Enum.find(data["tables"], &(&1["name"] == "units"))
    loc = Enum.find(units["columns"], &(&1["name"] == "loc"))
    assert loc["unit"] == "lines"
    assert loc["type"] == "INTEGER"
    assert loc["nullable"] == false
    assert is_binary(loc["meaning"])

    assert data["edge_kinds"] == [
             %{
               "language" => "elixir",
               "name" => "import",
               "compile_time" => true,
               "meaning" => "an imported module"
             },
             %{
               "language" => "elixir",
               "name" => "remote_call",
               "compile_time" => false,
               "meaning" => "a call to another module"
             }
           ]

    assert data["analyses"] == []
  end

  test "describe --topic returns one section or one table" do
    {dir, db} = seed()

    assert {:ok, %{data: tables}} =
             call(db, dir, [], %{"run" => "1", "topic" => "tables"})

    assert Map.keys(tables) |> Enum.sort() == ["run_id", "tables"]
    assert length(tables["tables"]) == 14

    assert {:ok, %{data: kinds}} =
             call(db, dir, [], %{"run" => "1", "topic" => "edge_kinds"})

    assert Map.keys(kinds) |> Enum.sort() == ["edge_kinds", "run_id"]
    assert length(kinds["edge_kinds"]) == 2

    assert {:ok, %{data: analyses}} =
             call(db, dir, [], %{"run" => "1", "topic" => "analyses"})

    assert Map.keys(analyses) |> Enum.sort() == ["analyses", "run_id"]
    assert analyses["analyses"] == []

    assert {:ok, %{data: table}} =
             call(db, dir, [], %{"run" => "1", "topic" => "table:units"})

    assert Map.keys(table) |> Enum.sort() == ["run_id", "table"]
    assert table["table"]["name"] == "units"
  end

  test "an unknown topic names the valid topics" do
    {dir, db} = seed()

    assert call(db, dir, [], %{"run" => "1", "topic" => "nope"}) ==
             {:error,
              ~s{Unknown topic "nope". Valid topics: tables, edge_kinds, analyses, or table:<one of edge_kinds, edges, group_edges, groups, meta, phase_counts, phase_results, run_sources, runs, source_toolchains, symbols, unit_attributes, units, unresolved>.}}
  end

  test "describe reads the newest run by default and --run selects an older run" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "facts.db")
    :ok = Exploration.seed(db)
    :ok = Exploration.seed_minimal(db)

    assert {:ok, %{data: newest}} = call(db, dir, [])
    assert newest["run_id"] == 2

    assert {:ok, %{data: older}} = call(db, dir, [], %{"run" => "1"})
    assert older["run_id"] == 1
  end

  test "describe errors for an unknown run, a store with no runs and extra arguments" do
    {dir, db} = seed()

    assert call(db, dir, [], %{"run" => "9"}) ==
             {:error, "The store at #{db} has no run 9. Run gamio runs to list them."}

    empty = Path.join(dir, "empty.db")
    File.touch!(empty)

    assert call(empty, dir, []) ==
             {:error, "No runs in the store at #{empty}. Run gamio collect first."}

    assert call(db, dir, ["extra"], %{"run" => "1"}) ==
             {:error, ~s{Command "describe" takes no arguments.}}
  end

  test "describe matches the golden file" do
    {_dir, db} = seed()
    {json, status} = CLI.run(["describe", "--db", db, "--run", "1"])
    assert status == 0
    assert Jason.decode!(json) == Exploration.golden("describe")
  end

  test "describe leaves the store unchanged" do
    {dir, db} = seed()
    before = snapshot(db, dir)
    assert {:ok, _result} = call(db, dir, [], %{"run" => "1"})
    assert snapshot(db, dir) == before
  end
end
```

5. Create `test/golden/describe.json` with exactly this content:

```json
{
  "ok": true,
  "data": {
    "run_id": 1,
    "tables": [
      {
        "name": "meta",
        "meaning": "Store metadata as key/value rows; schema_version names the schema version.",
        "columns": [
          {"name": "key", "type": "TEXT", "unit": null, "meaning": "The metadata key.", "nullable": false},
          {"name": "value", "type": "TEXT", "unit": null, "meaning": "The metadata value as text.", "nullable": false}
        ]
      },
      {
        "name": "runs",
        "meaning": "One collection: a numbered snapshot of a project's facts.",
        "columns": [
          {"name": "id", "type": "INTEGER", "unit": null, "meaning": "The run id, assigned in increasing order.", "nullable": false},
          {"name": "root", "type": "TEXT", "unit": null, "meaning": "Absolute path of the project root the run describes.", "nullable": false},
          {"name": "git_sha", "type": "TEXT", "unit": null, "meaning": "The git commit HEAD at collection time.", "nullable": false},
          {"name": "started_at", "type": "TEXT", "unit": null, "meaning": "Collection start time, ISO 8601 UTC.", "nullable": false},
          {"name": "finished_at", "type": "TEXT", "unit": null, "meaning": "Collection finish time, ISO 8601 UTC.", "nullable": false}
        ]
      },
      {
        "name": "run_sources",
        "meaning": "One row per facts file ingested into a run, with its language, extractor and versions.",
        "columns": [
          {"name": "run_id", "type": "INTEGER", "unit": null, "meaning": "The run the source belongs to.", "nullable": false},
          {"name": "language", "type": "TEXT", "unit": null, "meaning": "Lower-case language id.", "nullable": false},
          {"name": "extractor", "type": "TEXT", "unit": null, "meaning": "Name of the extractor that wrote the facts file.", "nullable": false},
          {"name": "extractor_version", "type": "TEXT", "unit": null, "meaning": "Version of the extractor.", "nullable": false},
          {"name": "source_root", "type": "TEXT", "unit": null, "meaning": "Absolute project root recorded in the facts file header.", "nullable": false},
          {"name": "created_at", "type": "TEXT", "unit": null, "meaning": "Time the extractor wrote the facts file, ISO 8601 UTC.", "nullable": false}
        ]
      },
      {
        "name": "phase_results",
        "meaning": "One row per extraction phase of a run source: whether it ran, failed or was skipped.",
        "columns": [
          {"name": "run_id", "type": "INTEGER", "unit": null, "meaning": "The run the phase belongs to.", "nullable": false},
          {"name": "language", "type": "TEXT", "unit": null, "meaning": "Language of the facts file.", "nullable": false},
          {"name": "name", "type": "TEXT", "unit": null, "meaning": "Phase name recorded by the extractor.", "nullable": false},
          {"name": "position", "type": "INTEGER", "unit": "index", "meaning": "Order of the phase within the facts file, starting at 0.", "nullable": false},
          {"name": "status", "type": "TEXT", "unit": null, "meaning": "ok, failed or skipped.", "nullable": false},
          {"name": "message", "type": "TEXT", "unit": null, "meaning": "Why the phase failed or was skipped; null when there is no message.", "nullable": true}
        ]
      },
      {
        "name": "phase_counts",
        "meaning": "Counts of records written by each phase of a run source.",
        "columns": [
          {"name": "run_id", "type": "INTEGER", "unit": null, "meaning": "The run the count belongs to.", "nullable": false},
          {"name": "language", "type": "TEXT", "unit": null, "meaning": "Language of the facts file.", "nullable": false},
          {"name": "phase_name", "type": "TEXT", "unit": null, "meaning": "Phase name the count belongs to.", "nullable": false},
          {"name": "record_type", "type": "TEXT", "unit": null, "meaning": "Record type counted.", "nullable": false},
          {"name": "count", "type": "INTEGER", "unit": "records", "meaning": "Number of records of that type written by the phase.", "nullable": false}
        ]
      },
      {
        "name": "source_toolchains",
        "meaning": "Versions of the tools a run source's extractor used.",
        "columns": [
          {"name": "run_id", "type": "INTEGER", "unit": null, "meaning": "The run the toolchain belongs to.", "nullable": false},
          {"name": "language", "type": "TEXT", "unit": null, "meaning": "Language of the facts file.", "nullable": false},
          {"name": "tool", "type": "TEXT", "unit": null, "meaning": "Tool name.", "nullable": false},
          {"name": "version", "type": "TEXT", "unit": null, "meaning": "Version of the tool.", "nullable": false}
        ]
      },
      {
        "name": "edge_kinds",
        "meaning": "Edge kinds declared by a run's facts files, with their meaning.",
        "columns": [
          {"name": "run_id", "type": "INTEGER", "unit": null, "meaning": "The run the edge kind belongs to.", "nullable": false},
          {"name": "language", "type": "TEXT", "unit": null, "meaning": "Language that declares the edge kind.", "nullable": false},
          {"name": "name", "type": "TEXT", "unit": null, "meaning": "Edge kind name.", "nullable": false},
          {"name": "compile_time", "type": "INTEGER", "unit": null, "meaning": "1 when a change to the target forces the source to recompile; 0 otherwise.", "nullable": false},
          {"name": "meaning", "type": "TEXT", "unit": null, "meaning": "One sentence explaining the edge kind.", "nullable": false}
        ]
      },
      {
        "name": "groups",
        "meaning": "Units of build and release recorded by the extractor.",
        "columns": [
          {"name": "run_id", "type": "INTEGER", "unit": null, "meaning": "The run the group belongs to.", "nullable": false},
          {"name": "language", "type": "TEXT", "unit": null, "meaning": "Language of the group.", "nullable": false},
          {"name": "name", "type": "TEXT", "unit": null, "meaning": "Group name.", "nullable": false},
          {"name": "kind", "type": "TEXT", "unit": null, "meaning": "Group kind recorded by the extractor.", "nullable": false},
          {"name": "path", "type": "TEXT", "unit": null, "meaning": "Directory of the group relative to the project root; . for the root.", "nullable": false},
          {"name": "external", "type": "INTEGER", "unit": null, "meaning": "1 for a dependency, 0 for the project's own code.", "nullable": false}
        ]
      },
      {
        "name": "group_edges",
        "meaning": "Dependency edges between recorded groups.",
        "columns": [
          {"name": "run_id", "type": "INTEGER", "unit": null, "meaning": "The run the edge belongs to.", "nullable": false},
          {"name": "language", "type": "TEXT", "unit": null, "meaning": "Language of the groups.", "nullable": false},
          {"name": "from_group", "type": "TEXT", "unit": null, "meaning": "Name of the source group.", "nullable": false},
          {"name": "to_group", "type": "TEXT", "unit": null, "meaning": "Name of the target group.", "nullable": false},
          {"name": "kind", "type": "TEXT", "unit": null, "meaning": "Edge kind recorded by the extractor.", "nullable": false}
        ]
      },
      {
        "name": "units",
        "meaning": "The language's units of code organisation.",
        "columns": [
          {"name": "run_id", "type": "INTEGER", "unit": null, "meaning": "The run the unit belongs to.", "nullable": false},
          {"name": "language", "type": "TEXT", "unit": null, "meaning": "Language of the unit.", "nullable": false},
          {"name": "name", "type": "TEXT", "unit": null, "meaning": "Fully qualified unit name.", "nullable": false},
          {"name": "kind", "type": "TEXT", "unit": null, "meaning": "Unit kind recorded by the extractor.", "nullable": false},
          {"name": "group_name", "type": "TEXT", "unit": null, "meaning": "Name of the group the unit belongs to.", "nullable": false},
          {"name": "file", "type": "TEXT", "unit": null, "meaning": "File that defines the unit; null when it spans several.", "nullable": true},
          {"name": "line", "type": "INTEGER", "unit": "line number", "meaning": "Line where the definition starts; null when unknown.", "nullable": true},
          {"name": "loc", "type": "INTEGER", "unit": "lines", "meaning": "Lines of code, without blank and comment lines.", "nullable": false},
          {"name": "documented", "type": "INTEGER", "unit": null, "meaning": "1 when the unit has documentation; 0 otherwise.", "nullable": false}
        ]
      },
      {
        "name": "unit_attributes",
        "meaning": "Language-specific unit attributes as typed rows; the same key with positions forms a list.",
        "columns": [
          {"name": "run_id", "type": "INTEGER", "unit": null, "meaning": "The run the attribute belongs to.", "nullable": false},
          {"name": "language", "type": "TEXT", "unit": null, "meaning": "Language of the unit.", "nullable": false},
          {"name": "unit_name", "type": "TEXT", "unit": null, "meaning": "Name of the unit the attribute belongs to.", "nullable": false},
          {"name": "key", "type": "TEXT", "unit": null, "meaning": "Attribute key.", "nullable": false},
          {"name": "position", "type": "INTEGER", "unit": "index", "meaning": "Position of the value in a list; 0 for a single value.", "nullable": false},
          {"name": "value_type", "type": "TEXT", "unit": null, "meaning": "string, integer, boolean, null or json.", "nullable": false},
          {"name": "value", "type": "TEXT", "unit": null, "meaning": "The value as text; null for a null value.", "nullable": true}
        ]
      },
      {
        "name": "symbols",
        "meaning": "Named callable or type-level definitions inside a unit.",
        "columns": [
          {"name": "run_id", "type": "INTEGER", "unit": null, "meaning": "The run the symbol belongs to.", "nullable": false},
          {"name": "language", "type": "TEXT", "unit": null, "meaning": "Language of the unit.", "nullable": false},
          {"name": "unit_name", "type": "TEXT", "unit": null, "meaning": "Name of the unit that defines the symbol.", "nullable": false},
          {"name": "name", "type": "TEXT", "unit": null, "meaning": "Symbol name.", "nullable": false},
          {"name": "arity", "type": "INTEGER", "unit": "parameters", "meaning": "Number of parameters where the language identifies by it; null otherwise.", "nullable": true},
          {"name": "kind", "type": "TEXT", "unit": null, "meaning": "Symbol kind recorded by the extractor.", "nullable": false},
          {"name": "public", "type": "INTEGER", "unit": null, "meaning": "1 when the symbol is exported or public; 0 otherwise.", "nullable": false},
          {"name": "file", "type": "TEXT", "unit": null, "meaning": "File where the symbol is defined.", "nullable": false},
          {"name": "line_start", "type": "INTEGER", "unit": "line number", "meaning": "First line of the definition.", "nullable": false},
          {"name": "line_end", "type": "INTEGER", "unit": "line number", "meaning": "Last line of the definition.", "nullable": false},
          {"name": "loc", "type": "INTEGER", "unit": "lines", "meaning": "Lines of code, without blank and comment lines.", "nullable": false},
          {"name": "complexity", "type": "INTEGER", "unit": "decision points", "meaning": "Cyclomatic complexity; null when not computed.", "nullable": true},
          {"name": "documented", "type": "INTEGER", "unit": null, "meaning": "1 when the symbol has documentation; 0 otherwise.", "nullable": false},
          {"name": "specced", "type": "INTEGER", "unit": null, "meaning": "1 when the symbol has a type signature, 0 when not, null when the language always has one.", "nullable": true}
        ]
      },
      {
        "name": "edges",
        "meaning": "A reference from one unit or symbol to another.",
        "columns": [
          {"name": "run_id", "type": "INTEGER", "unit": null, "meaning": "The run the edge belongs to.", "nullable": false},
          {"name": "language", "type": "TEXT", "unit": null, "meaning": "Language of the referencing unit.", "nullable": false},
          {"name": "kind", "type": "TEXT", "unit": null, "meaning": "Edge kind, declared in edge_kinds.", "nullable": false},
          {"name": "from_unit", "type": "TEXT", "unit": null, "meaning": "Name of the unit containing the reference.", "nullable": false},
          {"name": "from_symbol_name", "type": "TEXT", "unit": null, "meaning": "Name of the referencing symbol; null when the edge starts at unit level.", "nullable": true},
          {"name": "from_symbol_arity", "type": "INTEGER", "unit": "parameters", "meaning": "Arity of the referencing symbol; null when unknown or unit level.", "nullable": true},
          {"name": "to_unit", "type": "TEXT", "unit": null, "meaning": "Name of the referenced unit.", "nullable": false},
          {"name": "to_symbol_name", "type": "TEXT", "unit": null, "meaning": "Name of the referenced symbol; null when the edge targets the unit.", "nullable": true},
          {"name": "to_symbol_arity", "type": "INTEGER", "unit": "parameters", "meaning": "Arity of the referenced symbol; null when unknown or unit level.", "nullable": true},
          {"name": "file", "type": "TEXT", "unit": null, "meaning": "File where the reference is written.", "nullable": false},
          {"name": "line", "type": "INTEGER", "unit": "line number", "meaning": "Line of the reference; null when unknown.", "nullable": true}
        ]
      },
      {
        "name": "unresolved",
        "meaning": "References the extractor could not resolve; never dropped silently.",
        "columns": [
          {"name": "run_id", "type": "INTEGER", "unit": null, "meaning": "The run the entry belongs to.", "nullable": false},
          {"name": "language", "type": "TEXT", "unit": null, "meaning": "Language of the facts file.", "nullable": false},
          {"name": "phase", "type": "TEXT", "unit": null, "meaning": "Phase that met the unresolved reference.", "nullable": false},
          {"name": "file", "type": "TEXT", "unit": null, "meaning": "File where the reference appears; null when unknown.", "nullable": true},
          {"name": "line", "type": "INTEGER", "unit": "line number", "meaning": "Line of the reference; null when unknown.", "nullable": true},
          {"name": "ref", "type": "TEXT", "unit": null, "meaning": "Text or name that could not be resolved.", "nullable": false},
          {"name": "reason", "type": "TEXT", "unit": null, "meaning": "Why it could not be resolved.", "nullable": false}
        ]
      }
    ],
    "edge_kinds": [
      {"language": "elixir", "name": "import", "compile_time": true, "meaning": "an imported module"},
      {"language": "elixir", "name": "remote_call", "compile_time": false, "meaning": "a call to another module"}
    ],
    "analyses": []
  }
}
```

**Red check:** `mix test test/gamio/commands/describe_test.exs` after writing the tests, command stub and golden file and before implementing the command fails with `module Gamio.Commands.Describe is not available` or a failing assertion.
**Validate:** `mix test test/gamio/commands/describe_test.exs`
**Expect:** exit 0, `7 tests, 0 failures`.
**If it fails:** compare the golden table data against the Step 2 metadata list; a single meaning or nullable difference fails the decoded comparison. The unknown topic message lists table names from `Schema.table_names()` joined by `", "`.

### Step 14 — Query command

**Covers:** AC1, AC2, AC5, AC6, AC11, AC12, AC13

**Files:**
- create `lib/gamio/commands/query.ex`
- edit `lib/gamio/api.ex` — add the `Query` alias and the `"query"` clause
- create `test/gamio/commands/query_test.exs`
- create `test/golden/query.json`

**Do:**
1. Write the test file first, exactly as below.
2. Create `lib/gamio/commands/query.ex` with `@moduledoc` and
   `@spec run([String.t()], map(), keyword()) :: {:ok, map()} | {:error, String.t()}`.
   Implement `run/3` with this order:
   1. `Options.validate(opts, "query", ["params", "limit", "run", "cursor", "db"])`.
   2. `Read.one_arg(args, "query", "the SQL statement")` gives the SQL.
   3. `Gamio.Query.Params.parse(opts["params"])` gives params.
   4. `Read.limit(opts)` gives `limit`; `Read.cursor(opts)` gives `offset`.
   5. `Gamio.Query.Guard.check(sql)` gives the normalized SQL.
   6. `ctx = Read.context(opts, adapters)`; resolve the run; call
      `adapters[:store].query(ctx, run["id"], normalized_sql, params, limit, offset)`
      to get `%{columns: columns, rows: rows, total: total, truncated: truncated}`.
   7. `next = if truncated, do: offset + limit, else: nil`.
   8. Return `{:ok, %{data: %{"run_id" => run["id"], "columns" => columns, "rows" => rows, "total" => total, "truncated" => truncated, "next" => next}, warnings: []}}`.
3. In `lib/gamio/api.ex`, add `Query` to the command alias list and the
   matching clause calling `Query.run(args, opts, @adapters)` when `"cwd"`
   is a binary string, else the existing working-directory error.
4. Write the tests:

```elixir
defmodule Gamio.Commands.QueryTest do
  use ExUnit.Case

  alias Gamio.Interface.CLI
  alias Gamio.Test.{Exploration, Sandbox}

  defp seed do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "facts.db")
    :ok = Exploration.seed(db)
    {dir, db}
  end

  defp call(db, dir, sql, extra \\ %{}) do
    Gamio.API.run("query", [sql], Map.merge(%{"cwd" => dir, "db" => db}, extra))
  end

  defp snapshot(db, dir), do: {File.read!(db), dir |> File.ls!() |> Enum.sort()}

  test "DELETE FROM units is refused as not read-only and the store is unchanged" do
    {dir, db} = seed()
    before = snapshot(db, dir)

    assert call(db, dir, "DELETE FROM units", %{"run" => "1"}) ==
             {:error,
              "The SQL statement is not read-only; only SELECT and WITH queries are allowed."}

    assert snapshot(db, dir) == before
  end

  test "parameters are bound, not interpolated" do
    {dir, db} = seed()

    assert {:ok, %{data: data, warnings: []}} =
             call(db, dir, "select ? as x", %{"run" => "1", "params" => ~s(["a'b"])})

    assert data == %{
             "run_id" => 1,
             "columns" => ["x"],
             "rows" => [%{"x" => "a'b"}],
             "total" => 1,
             "truncated" => false,
             "next" => nil
           }

    injection = "SELECT name FROM units WHERE name = ?"

    assert {:ok, %{data: %{"rows" => [], "total" => 0}}} =
             call(db, dir, injection, %{"run" => "1", "params" => ~s(["Shop.Accounts' OR '1'='1"])})
  end

  test "truncates with total and next and returns the next page with --cursor" do
    {dir, db} = seed()
    sql = "SELECT name FROM units ORDER BY name"

    assert {:ok, %{data: first}} =
             call(db, dir, sql, %{"run" => "1", "limit" => "2"})

    assert first["rows"] == [%{"name" => "Shop.Accounts"}, %{"name" => "Shop.Billing"}]
    assert first["total"] == 4
    assert first["truncated"] == true
    assert first["next"] == 2

    assert {:ok, %{data: second}} =
             call(db, dir, sql, %{"run" => "1", "limit" => "2", "cursor" => "2"})

    assert second["rows"] == [%{"name" => "Shop.Inventory"}, %{"name" => "Shop.Ledger"}]
    assert second["total"] == 4
    assert second["truncated"] == false
    assert second["next"] == nil
  end

  test "reads the newest run by default and --run selects an older run" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "facts.db")
    :ok = Exploration.seed(db)
    :ok = Exploration.seed_minimal(db)

    assert {:ok, %{data: newest}} =
             call(db, dir, "SELECT COUNT(*) AS n FROM units")

    assert newest["run_id"] == 2
    assert newest["rows"] == [%{"n" => 1}]

    assert {:ok, %{data: older}} =
             call(db, dir, "SELECT COUNT(*) AS n FROM units", %{"run" => "1"})

    assert older["run_id"] == 1
    assert older["rows"] == [%{"n" => 4}]

    assert call(db, dir, "SELECT 1", %{"run" => "9"}) ==
             {:error, "The store at #{db} has no run 9. Run gamio runs to list them."}

    empty = Path.join(dir, "empty.db")
    File.touch!(empty)

    assert call(empty, dir, "SELECT 1") ==
             {:error, "No runs in the store at #{empty}. Run gamio collect first."}
  end

  test "errors name invalid SQL, wrong parameter counts, duplicate columns and bad options" do
    {dir, db} = seed()

    assert {:error, "The query failed: " <> _rest} =
             call(db, dir, "SELECT FROM units", %{"run" => "1"})

    assert call(db, dir, "SELECT ? AS a, ? AS b", %{"run" => "1", "params" => "[1]"}) ==
             {:error, "The query expects 2 parameter(s), got 1."}

    assert call(db, dir, "SELECT name AS x, kind AS x FROM units", %{"run" => "1"}) ==
             {:error, ~s{The query returns duplicate column name "x".}}

    assert call(db, dir, "SELECT 1", %{"run" => "1", "params" => "{}"}) ==
             {:error, "Option --params needs a JSON array of strings, numbers, booleans or null."}

    assert call(db, dir, "SELECT 1", %{"run" => "1", "limit" => "1001"}) ==
             {:error, "Option --limit needs a positive integer no larger than 1000."}

    assert call(db, dir, "SELECT 1", %{"run" => "1", "cursor" => "-1"}) ==
             {:error, "Option --cursor needs a non-negative integer."}

    assert call(db, dir, "SELECT 1", %{"run" => "1", "verbose" => "1"}) ==
             {:error, ~s{Unknown option --verbose for command "query".}}

    assert Gamio.API.run("query", [], %{"cwd" => dir, "db" => db}) ==
             {:error, ~s{Command "query" takes one argument: the SQL statement.}}
  end

  test "query matches the golden file" do
    {_dir, db} = seed()

    {json, status} =
      CLI.run(["query", "--db", db, "--run", "1", "select ? as x", "--params", ~s(["a'b"])])

    assert status == 0
    assert Jason.decode!(json) == Exploration.golden("query")
  end

  test "query leaves the store unchanged" do
    {dir, db} = seed()
    before = snapshot(db, dir)
    assert {:ok, _result} = call(db, dir, "SELECT name FROM units", %{"run" => "1"})
    assert snapshot(db, dir) == before
  end
end
```

5. Create `test/golden/query.json` with exactly this content:

```json
{
  "ok": true,
  "data": {
    "run_id": 1,
    "columns": ["x"],
    "rows": [{"x": "a'b"}],
    "total": 1,
    "truncated": false,
    "next": null
  }
}
```

**Red check:** `mix test test/gamio/commands/query_test.exs` after writing the tests, command stub and golden file and before implementing the command fails with `module Gamio.Commands.Query is not available` or a failing assertion.
**Validate:** `mix test test/gamio/commands/query_test.exs`
**Expect:** exit 0, `7 tests, 0 failures`.
**If it fails:** check that `Query` calls `Guard.check/1` before the store and passes `opts["params"]` through `Params.parse/1`; a raw SQL string in `Reader.query/6` fails the wrong-parameter-count test only if the count check is before bind.

### Step 15 — Find command

**Covers:** AC5, AC6, AC10, AC11, AC12, AC13

**Files:**
- create `lib/gamio/commands/find.ex`
- edit `lib/gamio/api.ex` — add the `Find` alias and the `"find"` clause
- create `test/gamio/commands/find_test.exs`
- create `test/golden/find.json`

**Do:**
1. Write the test file first, exactly as below.
2. Create `lib/gamio/commands/find.ex` with `@moduledoc` and
   `@spec run([String.t()], map(), keyword()) :: {:ok, map()} | {:error, String.t()}`.
   Implement `run/3`:
   1. `Options.validate(opts, "find", ["entity", "where", "fields", "order", "limit", "run", "cursor", "db"])`
      and `Read.no_args(args, "find")`.
   2. Read `entity = opts["entity"]`: when absent return SF1; when
      `Schema.entity(entity)` is `nil` return SB1 with the entity.
   3. `Read.limit(opts)`, `Read.cursor(opts)`.
   4. `Gamio.Query.Builder.find(entity, opts)` returns
      `%{sql: sql, params: params, fields: fields}`.
   5. Build the context and resolve the run; call
      `adapters[:store].query(ctx, run["id"], sql, params, limit, offset)`.
   6. Convert every row: for each field in `fields`, when
      `Schema.boolean_field?(entity, field)` is true, convert value `1` to
      `true`, `0` to `false` and leave every other value unchanged; other
      fields keep their values.
   7. `next = if truncated, do: offset + limit, else: nil`.
   8. Return `{:ok, %{data: %{"run_id" => run["id"], "columns" => fields, "rows" => converted_rows, "total" => total, "truncated" => truncated, "next" => next}, warnings: []}}`.
3. In `lib/gamio/api.ex`, add `Find` to the command alias list and the
   matching clause calling `Find.run(args, opts, @adapters)` with the same
   `"cwd"` check.
4. Write the tests:

```elixir
defmodule Gamio.Commands.FindTest do
  use ExUnit.Case

  alias Gamio.Interface.CLI
  alias Gamio.Test.{Exploration, Sandbox}

  defp seed do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "facts.db")
    :ok = Exploration.seed(db)
    {dir, db}
  end

  defp call(db, dir, extra \\ %{}) do
    Gamio.API.run("find", [], Map.merge(%{"cwd" => dir, "db" => db}, extra))
  end

  defp snapshot(db, dir), do: {File.read!(db), dir |> File.ls!() |> Enum.sort()}

  test "filters units with where, fields and order and converts booleans" do
    {dir, db} = seed()

    opts = %{
      "run" => "1",
      "entity" => "units",
      "where" => ~s({"loc":{"gte":12}}),
      "fields" => ~s(["name","loc","documented"]),
      "order" => ~s(["loc desc","name"]),
      "limit" => "2"
    }

    assert {:ok, %{data: data, warnings: []}} = call(db, dir, opts)

    assert data["run_id"] == 1
    assert data["columns"] == ["name", "loc", "documented"]

    assert data["rows"] == [
             %{"name" => "Shop.Accounts", "loc" => 20, "documented" => true},
             %{"name" => "Shop.Billing", "loc" => 15, "documented" => false}
           ]

    assert data["total"] == 3
    assert data["truncated"] == true
    assert data["next"] == 2

    next_opts = Map.put(opts, "cursor", "2")
    assert {:ok, %{data: next_data}} = call(db, dir, next_opts)
    assert next_data["rows"] == [%{"name" => "Shop.Inventory", "loc" => 12, "documented" => true}]
    assert next_data["total"] == 3
    assert next_data["truncated"] == false
    assert next_data["next"] == nil
  end

  test "filters symbols, edges and groups with operators" do
    {dir, db} = seed()

    assert {:ok, %{data: symbols}} =
             call(db, dir, %{
               "run" => "1",
               "entity" => "symbols",
               "where" => ~s({"public":true,"complexity":{"gte":3}}),
               "fields" => ~s(["name","complexity"]),
               "order" => ~s(["complexity desc","name"])
             })

    assert symbols["rows"] == [
             %{"name" => "charge", "complexity" => 4},
             %{"name" => "create_user", "complexity" => 3}
           ]

    assert {:ok, %{data: edges}} =
             call(db, dir, %{
               "run" => "1",
               "entity" => "edges",
               "where" => ~s({"kind":"import"}),
               "fields" => ~s(["from_unit","to_unit","kind"])
             })

    assert edges["rows"] == [
             %{"from_unit" => "Shop.Billing", "to_unit" => "Shop.Accounts", "kind" => "import"}
           ]

    assert {:ok, %{data: groups}} =
             call(db, dir, %{
               "run" => "1",
               "entity" => "groups",
               "where" => ~s({"external":true}),
               "fields" => ~s(["name","external"])
             })

    assert groups["rows"] == [%{"name" => "dep", "external" => true}]

    assert {:ok, %{data: like}} =
             call(db, dir, %{
               "run" => "1",
               "entity" => "units",
               "where" => ~s({"name":{"like":"Shop.A%"},"kind":{"in":["module"]}}),
               "fields" => ~s(["name"])
             })

    assert like["rows"] == [%{"name" => "Shop.Accounts"}]
  end

  test "paginates find rows with total and next" do
    {dir, db} = seed()

    opts = %{"run" => "1", "entity" => "units", "fields" => ~s(["name"]), "order" => ~s(["name"]), "limit" => "2"}
    assert {:ok, %{data: first}} = call(db, dir, opts)
    assert first["rows"] == [%{"name" => "Shop.Accounts"}, %{"name" => "Shop.Billing"}]
    assert first["total"] == 4
    assert first["truncated"] == true
    assert first["next"] == 2

    assert {:ok, %{data: second}} = call(db, dir, Map.put(opts, "cursor", "2"))
    assert second["rows"] == [%{"name" => "Shop.Inventory"}, %{"name" => "Shop.Ledger"}]
    assert second["total"] == 4
    assert second["truncated"] == false
    assert second["next"] == nil
  end

  test "reads the newest run by default and --run selects an older run" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "facts.db")
    :ok = Exploration.seed(db)
    :ok = Exploration.seed_minimal(db)

    assert {:ok, %{data: newest}} =
             call(db, dir, %{"entity" => "units", "fields" => ~s(["name"])})

    assert newest["run_id"] == 2
    assert newest["rows"] == [%{"name" => "Solo.Mod"}]

    assert {:ok, %{data: older}} =
             call(db, dir, %{"run" => "1", "entity" => "units", "fields" => ~s(["name"])})

    assert older["run_id"] == 1
    assert length(older["rows"]) == 4

    assert call(db, dir, %{"run" => "9", "entity" => "units"}) ==
             {:error, "The store at #{db} has no run 9. Run gamio runs to list them."}

    empty = Path.join(dir, "empty.db")
    File.touch!(empty)

    assert call(empty, dir, %{"entity" => "units"}) ==
             {:error, "No runs in the store at #{empty}. Run gamio collect first."}
  end

  test "rejects missing or unknown entity, bad JSON fields and limits with exact messages" do
    {dir, db} = seed()

    assert call(db, dir, %{"run" => "1"}) ==
             {:error, "Option --entity is required: edges, groups, symbols, units."}

    assert call(db, dir, %{"run" => "1", "entity" => "tables"}) ==
             {:error, "Unknown entity \"tables\". Valid entities: edges, groups, symbols, units."}

    assert call(db, dir, %{"run" => "1", "entity" => "units", "where" => "[]"}) ==
             {:error, "Option --where needs a JSON object of field conditions."}

    assert call(db, dir, %{"run" => "1", "entity" => "units", "fields" => "x"}) ==
             {:error, "Option --fields needs a JSON array of field names."}

    assert call(db, dir, %{"run" => "1", "entity" => "units", "order" => "x"}) ==
             {:error, ~s{Option --order needs a JSON array like ["field", "field desc"].}}

    assert call(db, dir, %{"run" => "1", "entity" => "units", "fields" => ~s(["nope"])}) ==
             {:error, ~s{Unknown field "nope" for entity "units".}}

    assert call(db, dir, %{"run" => "1", "entity" => "units", "limit" => "1001"}) ==
             {:error, "Option --limit needs a positive integer no larger than 1000."}

    assert call(db, dir, %{"run" => "1", "entity" => "units", "cursor" => "-1"}) ==
             {:error, "Option --cursor needs a non-negative integer."}

    assert Gamio.API.run("find", ["extra"], %{"cwd" => dir, "db" => db}) ==
             {:error, ~s{Command "find" takes no arguments.}}
  end

  test "find matches the golden file" do
    {_dir, db} = seed()

    {json, status} =
      CLI.run([
        "find",
        "--db",
        db,
        "--run",
        "1",
        "--entity",
        "units",
        "--where",
        ~s({"loc":{"gte":12}}),
        "--fields",
        ~s(["name","loc","documented"]),
        "--order",
        ~s(["loc desc","name"])
      ])

    assert status == 0
    assert Jason.decode!(json) == Exploration.golden("find")
  end

  test "find leaves the store unchanged" do
    {dir, db} = seed()
    before = snapshot(db, dir)
    assert {:ok, _result} = call(db, dir, %{"run" => "1", "entity" => "groups"})
    assert snapshot(db, dir) == before
  end
end
```

5. Create `test/golden/find.json` with exactly this content:

```json
{
  "ok": true,
  "data": {
    "run_id": 1,
    "columns": ["name", "loc", "documented"],
    "rows": [
      {"name": "Shop.Accounts", "loc": 20, "documented": true},
      {"name": "Shop.Billing", "loc": 15, "documented": false},
      {"name": "Shop.Inventory", "loc": 12, "documented": true}
    ],
    "total": 3,
    "truncated": false,
    "next": null
  }
}
```

**Red check:** `mix test test/gamio/commands/find_test.exs` after writing the tests, command stub and golden file and before implementing the command fails with `module Gamio.Commands.Find is not available` or a failing assertion.
**Validate:** `mix test test/gamio/commands/find_test.exs`
**Expect:** exit 0, `7 tests, 0 failures`.
**If it fails:** confirm boolean conversion happens on returned rows (ids `1/0` must become `true/false`), that `Read.no_args/2` runs before entity validation, and that missing entity uses SF1 while an unknown entity uses SB1.

### Step 16 — Module command

**Covers:** AC7, AC8, AC6, AC11, AC12, AC13

**Files:**
- create `lib/gamio/commands/module.ex`
- edit `lib/gamio/api.ex` — add the `ModuleCommand` alias and the `"module"` clause
- create `test/gamio/commands/module_test.exs`
- create `test/golden/module.json`

**Do:**
1. Write the test file first, exactly as below.
2. Create `lib/gamio/commands/module.ex` with `@moduledoc` and
   `@spec run([String.t()], map(), keyword()) :: {:ok, map()} | {:error, String.t()}`.
   Implement `run/3`:
   1. `Options.validate(opts, "module", ["depth", "run", "db"])`.
   2. `Read.one_arg(args, "module", "the unit name")` gives the unit name.
   3. `Read.bounded_positive(opts, "depth", 1, 3)` gives the depth.
   4. Build the context, resolve the run, and call
      `adapters[:store].module_info(ctx, run["id"], name, depth)`.
   5. Return `{:ok, %{data: Map.put(dossier, "run_id", run["id"]), warnings: []}}`.
3. In `lib/gamio/api.ex`, add
   `alias Gamio.Commands.Module, as: ModuleCommand` (the built-in `Module`
   name is not shadowed) and the matching clause calling
   `ModuleCommand.run(args, opts, @adapters)` with the same `"cwd"` check.
4. Write the tests:

```elixir
defmodule Gamio.Commands.ModuleTest do
  use ExUnit.Case

  alias Gamio.Interface.CLI
  alias Gamio.Test.{Exploration, Sandbox}

  defp seed do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "facts.db")
    :ok = Exploration.seed(db)
    {dir, db}
  end

  defp call(db, dir, args, extra \\ %{}) do
    Gamio.API.run("module", args, Map.merge(%{"cwd" => dir, "db" => db}, extra))
  end

  defp snapshot(db, dir), do: {File.read!(db), dir |> File.ls!() |> Enum.sort()}

  test "returns unit facts, attributes, symbols, in/out edges and unresolved references" do
    {dir, db} = seed()
    assert {:ok, %{data: data, warnings: []}} = call(db, dir, ["Shop.Accounts"], %{"run" => "1"})

    assert data["run_id"] == 1

    assert data["unit"] == %{
             "language" => "elixir",
             "name" => "Shop.Accounts",
             "kind" => "module",
             "group" => "shop",
             "file" => "lib/shop/accounts.ex",
             "line" => 1,
             "loc" => 20,
             "documented" => true,
             "attributes" => %{"behaviours" => ["GenServer"], "struct" => true}
           }

    assert Enum.map(data["symbols"], & &1["name"]) == ["create_user", "find_user", "validate"]

    assert [outgoing] = data["outgoing"]
    assert outgoing["from_symbol"] == %{"name" => "create_user", "arity" => 1}
    assert outgoing["to_unit"] == "Shop.Billing"
    assert outgoing["to_symbol"] == %{"name" => "charge", "arity" => 2}

    assert Enum.map(data["incoming"], & &1["from_unit"]) == ["Shop.Billing", "Shop.Inventory"]

    assert [unresolved] = data["unresolved"]
    assert unresolved["ref"] == "Shop.Accounts.legacy/0"
    assert unresolved["reason"] == "function not found"
    assert unresolved["line"] == 18

    assert Enum.map(data["neighbors"], & &1["name"]) == ["Shop.Billing", "Shop.Inventory"]
  end

  test "reconstructs nested attributes from JSON rows" do
    {dir, db} = seed()
    assert {:ok, %{data: data}} = call(db, dir, ["Shop.Billing"], %{"run" => "1"})

    assert data["unit"]["attributes"] == %{
             "meta" => %{"owner" => "core"},
             "tags" => ["a", "b"]
           }
  end

  test "depth adds neighbours within the requested hops" do
    {dir, db} = seed()
    assert {:ok, %{data: one}} = call(db, dir, ["Shop.Accounts"], %{"run" => "1"})
    assert Enum.map(one["neighbors"], & &1["name"]) == ["Shop.Billing", "Shop.Inventory"]

    assert {:ok, %{data: two}} =
             call(db, dir, ["Shop.Accounts"], %{"run" => "1", "depth" => "2"})

    assert Enum.map(two["neighbors"], & &1["name"]) ==
             ["Shop.Billing", "Shop.Inventory", "Shop.Ledger"]
  end

  test "an unknown unit is an error naming it" do
    {dir, db} = seed()

    assert call(db, dir, ["Nope"], %{"run" => "1"}) ==
             {:error, ~s{Run 1 has no unit named "Nope".}}
  end

  test "reads the newest run by default and --run selects an older run" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "facts.db")
    :ok = Exploration.seed(db)
    :ok = Exploration.seed_minimal(db)

    assert {:ok, %{data: newest}} = call(db, dir, ["Solo.Mod"])
    assert newest["run_id"] == 2
    assert newest["unit"]["name"] == "Solo.Mod"

    assert call(db, dir, ["Shop.Accounts"]) ==
             {:error, ~s{Run 2 has no unit named "Shop.Accounts".}}

    assert {:ok, %{data: older}} = call(db, dir, ["Shop.Accounts"], %{"run" => "1"})
    assert older["run_id"] == 1

    assert call(db, dir, ["Shop.Accounts"], %{"run" => "9"}) ==
             {:error, "The store at #{db} has no run 9. Run gamio runs to list them."}

    empty = Path.join(dir, "empty.db")
    File.touch!(empty)

    assert call(empty, dir, ["Solo.Mod"]) ==
             {:error, "No runs in the store at #{empty}. Run gamio collect first."}
  end

  test "rejects a missing argument and a bad depth" do
    {dir, db} = seed()

    assert call(db, dir, [], %{"run" => "1"}) ==
             {:error, ~s{Command "module" takes one argument: the unit name.}}

    assert call(db, dir, ["a", "b"], %{"run" => "1"}) ==
             {:error, ~s{Command "module" takes one argument: the unit name.}}

    assert call(db, dir, ["Shop.Accounts"], %{"run" => "1", "depth" => "4"}) ==
             {:error, "Option --depth needs a positive integer no larger than 3."}

    assert call(db, dir, ["Shop.Accounts"], %{"run" => "1", "depth" => "0"}) ==
             {:error, "Option --depth needs a positive integer no larger than 3."}
  end

  test "module matches the golden file" do
    {_dir, db} = seed()
    {json, status} = CLI.run(["module", "Shop.Accounts", "--db", db, "--run", "1"])
    assert status == 0
    assert Jason.decode!(json) == Exploration.golden("module")
  end

  test "module leaves the store unchanged" do
    {dir, db} = seed()
    before = snapshot(db, dir)
    assert {:ok, _result} = call(db, dir, ["Shop.Accounts"], %{"run" => "1"})
    assert snapshot(db, dir) == before
  end
end
```

5. Create `test/golden/module.json` with exactly this content:

```json
{
  "ok": true,
  "data": {
    "run_id": 1,
    "unit": {
      "language": "elixir",
      "name": "Shop.Accounts",
      "kind": "module",
      "group": "shop",
      "file": "lib/shop/accounts.ex",
      "line": 1,
      "loc": 20,
      "documented": true,
      "attributes": {"behaviours": ["GenServer"], "struct": true}
    },
    "symbols": [
      {
        "language": "elixir",
        "name": "create_user",
        "arity": 1,
        "kind": "def",
        "public": true,
        "file": "lib/shop/accounts.ex",
        "line_start": 4,
        "line_end": 9,
        "loc": 6,
        "complexity": 3,
        "documented": true,
        "specced": false
      },
      {
        "language": "elixir",
        "name": "find_user",
        "arity": 1,
        "kind": "def",
        "public": true,
        "file": "lib/shop/accounts.ex",
        "line_start": 17,
        "line_end": 20,
        "loc": 4,
        "complexity": 1,
        "documented": true,
        "specced": true
      },
      {
        "language": "elixir",
        "name": "validate",
        "arity": 2,
        "kind": "defp",
        "public": false,
        "file": "lib/shop/accounts.ex",
        "line_start": 11,
        "line_end": 15,
        "loc": 5,
        "complexity": 2,
        "documented": false,
        "specced": null
      }
    ],
    "incoming": [
      {
        "language": "elixir",
        "kind": "import",
        "from_unit": "Shop.Billing",
        "from_symbol": null,
        "to_unit": "Shop.Accounts",
        "to_symbol": null,
        "file": "lib/shop/billing.ex",
        "line": 1
      },
      {
        "language": "elixir",
        "kind": "remote_call",
        "from_unit": "Shop.Inventory",
        "from_symbol": null,
        "to_unit": "Shop.Accounts",
        "to_symbol": {"name": "create_user", "arity": 1},
        "file": "lib/shop/inventory.ex",
        "line": 5
      }
    ],
    "outgoing": [
      {
        "language": "elixir",
        "kind": "remote_call",
        "from_unit": "Shop.Accounts",
        "from_symbol": {"name": "create_user", "arity": 1},
        "to_unit": "Shop.Billing",
        "to_symbol": {"name": "charge", "arity": 2},
        "file": "lib/shop/accounts.ex",
        "line": 7
      }
    ],
    "unresolved": [
      {
        "language": "elixir",
        "phase": "source",
        "ref": "Shop.Accounts.legacy/0",
        "reason": "function not found",
        "file": "lib/shop/accounts.ex",
        "line": 18
      }
    ],
    "neighbors": [
      {
        "language": "elixir",
        "name": "Shop.Billing",
        "kind": "module",
        "group": "shop",
        "file": "lib/shop/billing.ex",
        "line": 1,
        "loc": 15
      },
      {
        "language": "elixir",
        "name": "Shop.Inventory",
        "kind": "module",
        "group": "shop",
        "file": "lib/shop/inventory.ex",
        "line": 1,
        "loc": 12
      }
    ]
  }
}
```

**Red check:** `mix test test/gamio/commands/module_test.exs` after writing the tests, command stub and golden file and before implementing the command fails with `module Gamio.Commands.Module is not available` or a failing assertion.
**Validate:** `mix test test/gamio/commands/module_test.exs`
**Expect:** exit 0, `8 tests, 0 failures`.
**If it fails:** check symbol order (`name`, `arity`, `kind`), incoming edge order (`from_unit`), and that `unresolved` matches only refs equal to the unit name or prefixed by `name <> "."`.

### Step 17 — Graph command

**Covers:** AC9, AC6, AC11, AC12, AC13

**Files:**
- create `lib/gamio/commands/graph.ex`
- edit `lib/gamio/api.ex` — add the `Graph` alias and the `"graph"` clause
- create `test/gamio/commands/graph_test.exs`
- create `test/golden/graph.json`

**Do:**
1. Write the test file first, exactly as below.
2. Create `lib/gamio/commands/graph.ex` with `@moduledoc` and
   `@spec run([String.t()], map(), keyword()) :: {:ok, map()} | {:error, String.t()}`.
   Implement `run/3`:
   1. `Options.validate(opts, "graph", ["scope", "direction", "depth", "edge_kinds", "format", "run", "db"])`
      and `Read.no_args(args, "graph")`.
   2. Parse `opts["scope"]` (default `"all"`): `"all"` gives
      `{:ok, :all}`; `"unit:" <> name` with a non-empty name gives
      `{:ok, {:unit, name}}`; `"group:" <> name` with a non-empty name gives
      `{:ok, {:group, name}}`; anything else returns SGR1.
   3. Parse `opts["direction"]` (default `"both"`): `"out"`, `"in"` or
      `"both"` pass; anything else returns SGR2.
   4. `Read.bounded_positive(opts, "depth", 1, 5)` gives depth.
   5. Parse `opts["edge_kinds"]`: absent gives `{:ok, nil}`; present splits
      the string on `","` (`String.split(value, ",")`), trims each item
      (`String.trim/1`), returns SGR4 when any item is empty, otherwise
      returns the unique sorted item list.
   6. Parse `opts["format"]` (default `"json"`): `"json"` or `"mermaid"`
      pass; anything else returns SGR3.
   7. Build the context, resolve the run, and call
      `adapters[:store].graph(ctx, run["id"], %{scope: scope, direction: direction, depth: depth, edge_kinds: edge_kinds})`
      to get `%{"nodes" => nodes, "edges" => edges}`.
   8. `data = %{"run_id" => run["id"], "nodes" => nodes, "edges" => edges}`;
      when format is `"mermaid"`, add `"mermaid" => Gamio.Render.Mermaid.graph(%{"nodes" => nodes, "edges" => edges})`.
   9. Return `{:ok, %{data: data, warnings: []}}`.
3. In `lib/gamio/api.ex`, add `Graph` to the command alias list and the
   matching clause calling `Graph.run(args, opts, @adapters)` with the same
   `"cwd"` check. Update the `@moduledoc` sentence that lists registered
   commands to read:
   `All commands are registered: collect, ingest, runs, describe, query, find, module and graph.`
4. Write the tests:

```elixir
defmodule Gamio.Commands.GraphTest do
  use ExUnit.Case

  alias Gamio.Interface.CLI
  alias Gamio.Test.{Exploration, Sandbox}

  defp seed do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "facts.db")
    :ok = Exploration.seed(db)
    {dir, db}
  end

  defp call(db, dir, extra \\ %{}) do
    Gamio.API.run("graph", [], Map.merge(%{"cwd" => dir, "db" => db}, extra))
  end

  defp snapshot(db, dir), do: {File.read!(db), dir |> File.ls!() |> Enum.sort()}

  test "scope all returns every unit as nodes and every edge sorted" do
    {dir, db} = seed()
    assert {:ok, %{data: data, warnings: []}} = call(db, dir, %{"run" => "1"})

    assert data["run_id"] == 1

    assert Enum.map(data["nodes"], & &1["name"]) ==
             ["Shop.Accounts", "Shop.Billing", "Shop.Inventory", "Shop.Ledger"]

    assert length(data["edges"]) == 5
    first = hd(data["edges"])
    assert first["from_unit"] == "Shop.Accounts"
    assert first["to_unit"] == "Shop.Billing"
    assert first["kind"] == "remote_call"
    refute Map.has_key?(data, "mermaid")
  end

  test "scope unit follows direction and depth" do
    {dir, db} = seed()

    opts = %{"run" => "1", "scope" => "unit:Shop.Inventory", "direction" => "out", "depth" => "1"}
    assert {:ok, %{data: data}} = call(db, dir, opts)

    assert Enum.map(data["nodes"], & &1["name"]) ==
             ["Shop.Accounts", "Shop.Inventory", "Shop.Ledger"]

    assert Enum.map(data["edges"], &{&1["from_unit"], &1["to_unit"]}) ==
             [{"Shop.Inventory", "Shop.Accounts"}, {"Shop.Inventory", "Shop.Ledger"}]

    deeper = Map.put(opts, "depth", "2")
    assert {:ok, %{data: deep}} = call(db, dir, deeper)
    assert length(deep["nodes"]) == 4
    assert length(deep["edges"]) == 5

    incoming = Map.merge(opts, %{"direction" => "in"})
    assert {:ok, %{data: inc}} = call(db, dir, incoming)
    assert Enum.map(inc["nodes"], & &1["name"]) == ["Shop.Billing", "Shop.Inventory"]
    assert length(inc["edges"]) == 1
  end

  test "scope group and edge-kinds filter the graph" do
    {dir, db} = seed()

    assert {:ok, %{data: shop}} = call(db, dir, %{"run" => "1", "scope" => "group:shop"})
    assert length(shop["nodes"]) == 4
    assert length(shop["edges"]) == 5

    assert {:ok, %{data: dep}} = call(db, dir, %{"run" => "1", "scope" => "group:dep"})
    assert dep["nodes"] == []
    assert dep["edges"] == []

    assert {:ok, %{data: filtered}} =
             call(db, dir, %{"run" => "1", "edge_kinds" => "import"})

    assert length(filtered["nodes"]) == 4
    assert [edge] = filtered["edges"]
    assert edge["kind"] == "import"
  end

  test "format mermaid keeps nodes and edges and adds the text" do
    {dir, db} = seed()
    assert {:ok, %{data: data}} = call(db, dir, %{"run" => "1", "format" => "mermaid"})
    assert length(data["nodes"]) == 4
    assert length(data["edges"]) == 5

    assert data["mermaid"] ==
             Enum.join(
               [
                 "flowchart LR",
                 ~s{  n0["Shop.Accounts"]},
                 ~s{  n1["Shop.Billing"]},
                 ~s{  n2["Shop.Inventory"]},
                 ~s{  n3["Shop.Ledger"]},
                 "  n0 -->|remote_call| n1",
                 "  n1 -->|import| n0",
                 "  n1 -->|remote_call| n2",
                 "  n2 -->|remote_call| n0",
                 "  n2 -->|remote_call| n3"
               ],
               "\n"
             )
  end

  test "rejects bad scope, direction, depth, edge-kinds, format and arguments" do
    {dir, db} = seed()
    base = %{"run" => "1"}

    assert call(db, dir, Map.put(base, "scope", "nope")) ==
             {:error, ~s{Invalid scope "nope"; expected all, unit:NAME or group:NAME.}}

    assert call(db, dir, Map.put(base, "direction", "sideways")) ==
             {:error, "Option --direction expects out, in or both."}

    assert call(db, dir, Map.put(base, "depth", "6")) ==
             {:error, "Option --depth needs a positive integer no larger than 5."}

    assert call(db, dir, Map.put(base, "edge_kinds", "import,,remote_call")) ==
             {:error, "Option --edge-kinds needs a comma-separated list of edge kinds."}

    assert call(db, dir, Map.put(base, "format", "dot")) ==
             {:error, "Option --format expects json or mermaid."}

    assert call(db, dir, Map.put(base, "scope", "unit:Nope")) ==
             {:error, ~s{Run 1 has no unit named "Nope".}}

    assert call(db, dir, Map.put(base, "scope", "group:nope")) ==
             {:error, ~s{Run 1 has no group named "nope".}}

    assert call(db, dir, Map.put(base, "edge_kinds", "nope")) ==
             {:error,
              ~s{Unknown edge kind "nope" for run 1. Valid edge kinds: import, remote_call.}}

    assert Gamio.API.run("graph", ["extra"], %{"cwd" => dir, "db" => db}) ==
             {:error, ~s{Command "graph" takes no arguments.}}
  end

  test "reads the newest run by default and --run selects an older run" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "facts.db")
    :ok = Exploration.seed(db)
    :ok = Exploration.seed_minimal(db)

    assert {:ok, %{data: newest}} = call(db, dir, [])
    assert newest["run_id"] == 2
    assert Enum.map(newest["nodes"], & &1["name"]) == ["Solo.Mod"]
    assert newest["edges"] == []

    assert {:ok, %{data: older}} = call(db, dir, %{"run" => "1"})
    assert older["run_id"] == 1
    assert length(older["nodes"]) == 4

    assert call(db, dir, %{"run" => "9"}) ==
             {:error, "The store at #{db} has no run 9. Run gamio runs to list them."}

    empty = Path.join(dir, "empty.db")
    File.touch!(empty)

    assert call(empty, dir, []) ==
             {:error, "No runs in the store at #{empty}. Run gamio collect first."}
  end

  test "graph matches the golden file" do
    {_dir, db} = seed()
    {json, status} = CLI.run(["graph", "--scope", "all", "--db", db, "--run", "1"])
    assert status == 0
    assert Jason.decode!(json) == Exploration.golden("graph")
  end

  test "graph leaves the store unchanged" do
    {dir, db} = seed()
    before = snapshot(db, dir)
    assert {:ok, _result} = call(db, dir, %{"run" => "1"})
    assert snapshot(db, dir) == before
  end
end
```

5. Create `test/golden/graph.json` with exactly this content:

```json
{
  "ok": true,
  "data": {
    "run_id": 1,
    "nodes": [
      {
        "language": "elixir",
        "name": "Shop.Accounts",
        "kind": "module",
        "group": "shop",
        "file": "lib/shop/accounts.ex",
        "line": 1,
        "loc": 20
      },
      {
        "language": "elixir",
        "name": "Shop.Billing",
        "kind": "module",
        "group": "shop",
        "file": "lib/shop/billing.ex",
        "line": 1,
        "loc": 15
      },
      {
        "language": "elixir",
        "name": "Shop.Inventory",
        "kind": "module",
        "group": "shop",
        "file": "lib/shop/inventory.ex",
        "line": 1,
        "loc": 12
      },
      {
        "language": "elixir",
        "name": "Shop.Ledger",
        "kind": "module",
        "group": "shop",
        "file": "lib/shop/ledger.ex",
        "line": 1,
        "loc": 10
      }
    ],
    "edges": [
      {
        "language": "elixir",
        "kind": "remote_call",
        "from_unit": "Shop.Accounts",
        "from_symbol": {"name": "create_user", "arity": 1},
        "to_unit": "Shop.Billing",
        "to_symbol": {"name": "charge", "arity": 2},
        "file": "lib/shop/accounts.ex",
        "line": 7
      },
      {
        "language": "elixir",
        "kind": "import",
        "from_unit": "Shop.Billing",
        "from_symbol": null,
        "to_unit": "Shop.Accounts",
        "to_symbol": null,
        "file": "lib/shop/billing.ex",
        "line": 1
      },
      {
        "language": "elixir",
        "kind": "remote_call",
        "from_unit": "Shop.Billing",
        "from_symbol": {"name": "charge", "arity": 2},
        "to_unit": "Shop.Inventory",
        "to_symbol": {"name": "restock", "arity": 2},
        "file": "lib/shop/billing.ex",
        "line": 6
      },
      {
        "language": "elixir",
        "kind": "remote_call",
        "from_unit": "Shop.Inventory",
        "from_symbol": null,
        "to_unit": "Shop.Accounts",
        "to_symbol": {"name": "create_user", "arity": 1},
        "file": "lib/shop/inventory.ex",
        "line": 5
      },
      {
        "language": "elixir",
        "kind": "remote_call",
        "from_unit": "Shop.Inventory",
        "from_symbol": null,
        "to_unit": "Shop.Ledger",
        "to_symbol": {"name": "post_entry", "arity": 2},
        "file": "lib/shop/inventory.ex",
        "line": 7
      }
    ]
  }
}
```

**Red check:** `mix test test/gamio/commands/graph_test.exs` after writing the tests, command stub and golden file and before implementing the command fails with `module Gamio.Commands.Graph is not available` or a failing assertion.
**Validate:** `mix test test/gamio/commands/graph_test.exs`
**Expect:** exit 0, `8 tests, 0 failures`.
**If it fails:** `edge_kinds` parsed with defaults is `nil` (all kinds), an explicit list is sorted unique, and the Mermaid key is added only for `--format mermaid`, after `run_id` is in the base data.

### Step 18 — Update architecture.md

**Covers:** docs

**Files:**
- edit `.opencode/docs/architecture.md`

**Do:**
1. Run `mix test` and note the number `NNN` of tests in the summary line;
   run `mix test --cover` and note the `Total` percentage `NN.NN` for the
   two substitutions in item 9.
2. In §1's current-state table, replace
   `| Read-only exploration commands (\`describe\`, \`query\`, \`find\`, \`module\`, \`graph\`) | not started |`
   with
   `| Read-only exploration commands (\`describe\`, \`query\`, \`find\`, \`module\`, \`graph\`) | built |`.
3. In §1, replace the two-line "Last reconciled" entry
   `- Last reconciled: 2026-12-11, at commit \`940351e\` plus feature 001 (the` /
   `  facts reader, the store and the \`ingest\`, \`collect\` and \`runs\` commands).`
   with
   `- Last reconciled: 2026-12-21, at commit \`07b46ad\` plus features 002 and 003 (the Elixir extractor and the read-only exploration commands).`
   on one line (the formatter of this Markdown file is not checked).
4. In §3 "Domain", replace the command bullet

   ```
   - `Gamio.Commands.Collect`, `Gamio.Commands.Ingest`, `Gamio.Commands.Runs` —
     one module per command, under `lib/gamio/commands/`;
     `Gamio.Commands.Options` validates their options.
   ```

   with

   ```
   - `Gamio.Commands.Collect`, `Gamio.Commands.Ingest`, `Gamio.Commands.Runs`,
     `Gamio.Commands.Describe`, `Gamio.Commands.Query`, `Gamio.Commands.Find`,
     `Gamio.Commands.Module`, `Gamio.Commands.Graph` — one module per command,
     under `lib/gamio/commands/`; `Gamio.Commands.Options` validates their
     options and `Gamio.Commands.Read` holds the read commands' shared
     context, run selection and numeric option helpers.
   - `Gamio.Query.Guard`, `Gamio.Query.Schema`, `Gamio.Query.Params` and
     `Gamio.Query.Builder` — pure query helpers under `lib/gamio/query/`:
     the read-only statement check, the static table and find-entity
     metadata, `--params` decoding, and structured find SQL and pagination
     wrapping (feature 003).
   ```

5. In §3 "Ports", replace
   `- \`Gamio.FactStore\` — implemented by the SQLite store.`
   with
   `- \`Gamio.FactStore\` — implemented by the SQLite store: writes runs and serves the read-only exploration reads (run resolution, describe data, run-scoped queries, module dossiers and graph views).`
   After the `Gamio.Analysis` bullet paragraph (ending `(feature 004).`), add
   the bullet:
   `- \`Gamio.Analysis.Catalog\` — lists the analyses matching a run's languages; returns \`[]\` until feature 004 fills it. File: \`lib/gamio/analysis/catalog.ex\` (feature 003).`
6. In §3 "Renderers", replace the first bullet
   `- \`lib/gamio/render/markdown.ex\` and \`lib/gamio/render/mermaid.ex\` — text`
   plus its continuation `  for people (feature 005).`
   with
   `- \`Gamio.Render.Mermaid\` (\`lib/gamio/render/mermaid.ex\`) — Mermaid text for \`graph\`, built by feature 003 and reused by feature 005; \`Gamio.Render.Markdown\` (\`lib/gamio/render/markdown.ex\`) arrives with feature 005.`
7. In §4's table, replace the "Query guard and builder" row rule cell
   `Enforces read-only SQL and builds SQL with parameters from a structured query. No database access of its own`
   with
   `Enforces read-only SQL, holds the static table and find-entity metadata, decodes option JSON and builds SQL with parameters from a structured query and pagination wrappers. No database access of its own`.
   Replace the "Analyses" row rule cell
   `One module per catalog analysis, implementing \`Gamio.Analysis\`. Returns data; never renders, never touches a database or a file`
   with
   `One module per catalog analysis, implementing \`Gamio.Analysis\`, plus \`Gamio.Analysis.Catalog\` listing them. Returns data; never renders, never touches a database or a file`.
8. In §5 "Elixir specifics", replace the Jason bullet (from `- Jason is called in exactly three modules:` through `compared after decoding (section 7).`) with:

   ```
   - Jason is called in exactly six modules: `Gamio.Facts` decodes facts-file
     lines, `Gamio.Store.SQLite.Writer` encodes the JSON rows of
     `unit_attributes`, `Gamio.Store.SQLite.Reader` decodes those JSON rows
     back into unit attributes, `Gamio.Query.Params` decodes `--params`,
     `Gamio.Query.Builder` decodes `--where`, `--fields` and `--order`, and
     the interface edge encodes the output document (decision D-9). No other
     module calls `Jason`. Do not use Elixir's built-in `JSON` module: it does
     not exist on Elixir 1.17 (decision D-5). Test code may decode with
     `Jason.decode!/1`, because golden outputs are compared after decoding
     (section 7).
   ```

9. In §7, replace `87.82% on 2026-12-11` with `NN.NN% on 2026-12-21` where
   `NN.NN` is the number read in Do.1. Replace
   `Today's suite: 104 tests under \`test/gamio/\` and \`test/support/\`, plus the`
   `golden file \`test/golden/cli_unknown_command.json\`, compared after decoding;`
   with
   `Today's suite: NNN tests under \`test/gamio/\` and \`test/support/\`, plus the`
   `golden files \`test/golden/cli_unknown_command.json\`, \`test/golden/describe.json\`, \`test/golden/find.json\`, \`test/golden/graph.json\`, \`test/golden/module.json\` and \`test/golden/query.json\`, compared after decoding;`
   where `NNN` is the number read in Do.1.
10. In §8, in the "Ownership and the write boundary" bullet, after
    `error saying the statement is not read-only.` insert, on the same
    line, ` The exploration commands' temporary views live only in the connection's temporary schema and never touch the file.`

**Validate:** `grep -n "Read-only exploration commands.*built" .opencode/docs/architecture.md && grep -n "Gamio.Commands.Read" .opencode/docs/architecture.md && grep -n "Gamio.Query.Guard" .opencode/docs/architecture.md && grep -n "Gamio.Analysis.Catalog" .opencode/docs/architecture.md && grep -n "Gamio.Render.Mermaid" .opencode/docs/architecture.md && grep -n "Jason is called in exactly six modules" .opencode/docs/architecture.md && grep -n "temporary views live only in the connection" .opencode/docs/architecture.md && grep -n "on 2026-12-21" .opencode/docs/architecture.md`
**Expect:** every grep matches at least one line and the command exits 0.
**If it fails:** stop and report the exact surrounding lines that differ; do not reword architecture beyond the ten edits above.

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
| 8 | `mix docs` | exit 0, `doc/index.html` exists |
| 9 | `grep -rln "Jason" lib/gamio --include='*.ex'` | exactly six lines naming `lib/gamio/facts.ex`, `lib/gamio/interface/cli.ex`, `lib/gamio/query/builder.ex`, `lib/gamio/query/params.ex`, `lib/gamio/store/sqlite/reader.ex` and `lib/gamio/store/sqlite/writer.ex` |
| 10 | `grep -rn "Exqlite" lib/gamio/commands lib/gamio/query lib/gamio/render lib/gamio/analysis lib/gamio/ports lib/gamio/facts.ex lib/gamio/api.ex` | no lines |
| 11 | `grep -rn "to_atom" lib test/support` | no lines |
| 12 | `grep -rn "File\.\|System\.\|Mix\.\|Exqlite" lib/gamio/query lib/gamio/render lib/gamio/analysis lib/gamio/commands` | no lines |
| 13 | `grep -rn "try do" lib/gamio/query lib/gamio/render lib/gamio/analysis lib/gamio/commands lib/gamio/store` | no lines |
| 14 | `grep -rn "Elixir\|elixir" lib/gamio/query lib/gamio/render lib/gamio/analysis lib/gamio/commands/describe.ex lib/gamio/commands/query.ex lib/gamio/commands/find.ex lib/gamio/commands/module.ex lib/gamio/commands/graph.ex` | no lines |
| 15 | `grep -rn "IO.puts\|IO.write" lib/gamio/commands lib/gamio/query lib/gamio/render lib/gamio/analysis` | no lines |
| 16 | `grep -n "Read-only exploration commands.*built" .opencode/docs/architecture.md` | one line printing |

Acceptance criteria. Each one must be proven by a check that passed. Same
mapping as the product doc §3, with the exact commands.

| AC | Proven by | Command | Expect |
| --- | --- | --- | --- |
| AC1 | `Gamio.Query.GuardTest` non-read-only cases and `Gamio.Commands.QueryTest` "DELETE FROM units is refused as not read-only and the store is unchanged" | `mix test test/gamio/query/guard_test.exs test/gamio/commands/query_test.exs` | exit 0 |
| AC2 | `Gamio.Commands.QueryTest` "parameters are bound, not interpolated" | `mix test test/gamio/commands/query_test.exs` | exit 0 |
| AC3 | `Gamio.Commands.DescribeTest` "plain describe lists every table, the run's edge kinds and an empty analyses list" | `mix test test/gamio/commands/describe_test.exs` | exit 0 |
| AC4 | `Gamio.Commands.DescribeTest` "describe --topic returns one section or one table" and "an unknown topic names the valid topics" | `mix test test/gamio/commands/describe_test.exs` | exit 0 |
| AC5 | `Gamio.Commands.QueryTest` "truncates with total and next and returns the next page with --cursor", `Gamio.Commands.FindTest` "paginates find rows with total and next" and `Gamio.Commands.ReadTest` "limit/1 and bounded_positive/4 enforce positive bounds" | `mix test test/gamio/commands/query_test.exs test/gamio/commands/find_test.exs test/gamio/commands/read_test.exs` | exit 0 |
| AC6 | Each command test's newest/`--run`/unknown-run/no-runs test, `Gamio.Commands.ReadTest` "resolve_run/3 passes nil for no --run and the parsed id for --run", and `Gamio.Store.SQLite.ReaderTest` "resolve_run returns the newest run by default and a requested run by id" | `mix test test/gamio/store/sqlite/reader_test.exs test/gamio/commands/read_test.exs test/gamio/commands/describe_test.exs test/gamio/commands/query_test.exs test/gamio/commands/find_test.exs test/gamio/commands/module_test.exs test/gamio/commands/graph_test.exs` | exit 0 |
| AC7 | `Gamio.Commands.ModuleTest` "an unknown unit is an error naming it" | `mix test test/gamio/commands/module_test.exs` | exit 0 |
| AC8 | `Gamio.Commands.ModuleTest` "returns unit facts, attributes, symbols, in/out edges and unresolved references", "reconstructs nested attributes from JSON rows" and "depth adds neighbours within the requested hops" | `mix test test/gamio/commands/module_test.exs` | exit 0 |
| AC9 | `Gamio.Commands.GraphTest` scope, direction, depth, edge-kinds and format tests and `Gamio.Render.MermaidTest` "renders sorted nodes and edges as Mermaid text" | `mix test test/gamio/commands/graph_test.exs test/gamio/render/mermaid_test.exs` | exit 0 |
| AC10 | `Gamio.Commands.FindTest` "filters units with where, fields and order and converts booleans", "filters symbols, edges and groups with operators" and "paginates find rows with total and next" | `mix test test/gamio/commands/find_test.exs` | exit 0 |
| AC11 | Validation tests in `test/gamio/query/{guard,params,builder}_test.exs`, `test/gamio/commands/read_test.exs` and each of the five command test files | `mix test test/gamio/query/guard_test.exs test/gamio/query/schema_test.exs test/gamio/query/params_test.exs test/gamio/query/builder_test.exs test/gamio/commands/read_test.exs test/gamio/commands/describe_test.exs test/gamio/commands/query_test.exs test/gamio/commands/find_test.exs test/gamio/commands/module_test.exs test/gamio/commands/graph_test.exs` | exit 0 |
| AC12 | Golden tests in `test/gamio/commands/describe_test.exs`, `query_test.exs`, `find_test.exs`, `module_test.exs` and `graph_test.exs` | `mix test test/gamio/commands/describe_test.exs test/gamio/commands/query_test.exs test/gamio/commands/find_test.exs test/gamio/commands/module_test.exs test/gamio/commands/graph_test.exs` | exit 0 |
| AC13 | "leaves the store unchanged" tests in the five command test files and `Gamio.Store.SQLite.ReaderTest` "query leaves the store file unchanged" | `mix test test/gamio/commands/describe_test.exs test/gamio/commands/query_test.exs test/gamio/commands/find_test.exs test/gamio/commands/module_test.exs test/gamio/commands/graph_test.exs test/gamio/store/sqlite/reader_test.exs` | exit 0 |
