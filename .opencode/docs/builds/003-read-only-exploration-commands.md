# Build: 003 — Read-only exploration commands

**Product doc:** `.opencode/docs/features/003-read-only-exploration-commands.md`
**Planned:** 2026-12-21 at commit 07b46ad; revised 2026-12-22 (audit fixes)
**Steps:** 22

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

Give an AI agent and its owner five read-only commands — `describe`, `query`,
`find`, `module` and `graph` — that explore one collected run of a project's
facts and answer in the standard JSON document without writing a byte to the
store, plus `gamio help`, which lists every command with its options. Every
exploration command reads the newest run by default or an explicit `--run`
id, refuses writes, bounds the size of its answer, and returns deterministic
data, optionally with Mermaid text for `graph`.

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
  `CLI.run/1`. The CLI keeps an option name exactly as written after `--`:
  `--edge-kinds` arrives as the key `"edge-kinds"` (with a hyphen), and a
  name with `_` is rejected. Every option key in this build uses hyphens.
- `lib/gamio/commands/options.ex` — `validate/3` and its unknown-option
  message, which step 2 extends.
- `lib/gamio/store/sqlite/writer.ex` — the attribute encoding contract that
  `Reader.module_info/4` reconstructs: `unit_attributes` rows carry
  `value_type` in `string`, `integer`, `boolean`, `null`, `json`. After
  step 1, a scalar list of two or more items is one row per item with
  `position`; an empty list, a one-item list, a nested map or a list that
  holds a map or list is one `json` row. So one row means one value and
  several rows with the same key mean a list.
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
  booleans are converted to 1/0 before binding. SQLite blobs come back as
  binaries that may not be valid UTF-8.
- `.opencode/docs/architecture.md` — sections 4 to 8, quoted in §2.4.
- `.opencode/docs/facts-format.md` — the record fields of the new fixtures.
- `.opencode/docs/features/003-read-only-exploration-commands.md` — the
  product answers this build implements.

### 2.3 Commands

| Purpose | Command | Pass |
| --- | --- | --- |
| Run one test file | `mix test test/gamio/query/guard_test.exs` | exit 0, all tests in the file pass |
| Run all tests | `mix test` | exit 0, summary line reports `0 failures` |
| Lint | `mix credo --strict` | exit 0, last line reads `found no issues.` |
| Format check | `mix format --check-formatted` | exit 0 |
| Typecheck or build | `mix compile --warnings-as-errors` | exit 0 |
| Fetch dependencies | `mix deps.get` | exit 0 |
| Build escript | `mix escript.build` | exit 0, `./gamio` exists |
| Build docs | `mix docs` | exit 0 |
| Coverage | `mix test --cover` | read the `Total` line; the exit status follows the 90% threshold rule in `architecture.md` §7 |
| Full gate (last step of each PR) | `mix compile --warnings-as-errors && mix format --check-formatted && mix test && mix credo --strict` | exit 0, `0 failures`, Credo's last line reads `found no issues.` |

### 2.4 Conventions

1. **Dependencies point inward.** The five command modules depend on
   `Gamio.Ports.FactStore` (through `adapters[:store]`) and pure modules under
   `lib/gamio/query/`, never on `Gamio.Store.SQLite` or `Exqlite`. Tell:
   `grep -rn "Exqlite" lib/gamio/commands lib/gamio/query lib/gamio/render lib/gamio/analysis lib/gamio/ports lib/gamio/facts.ex lib/gamio/api.ex` prints no lines.
2. **Read-only by default.** Every command opens the store with
   `SQLite.open_readonly/1`; only `SELECT` or `WITH ... SELECT` text passes
   `Gamio.Query.Guard.check/1`; values are bound as statement parameters and
   never interpolated into SQL. The one exception is the integer run id in
   the temporary views of `Reader.query/6`, because SQLite views cannot hold
   parameters; `query/6` has an `is_integer(run_id)` guard. Temporary views
   live only in the connection's temporary schema. Tell: the five "leaves the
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
   `lib/gamio/commands/`, and in the new reader functions, the only bang
   calls are `Jason.decode!/1` for stored JSON attributes in the store
   reader and `Map.fetch!/2` on graph data inside `Gamio.Render.Mermaid`;
   test files may use bang functions. Tell: `mix credo --strict` and
   `mix compile --warnings-as-errors` are clean, and
   `grep -rn "try do" lib/gamio/query lib/gamio/render lib/gamio/analysis lib/gamio/commands lib/gamio/store` prints no lines.
6. **Jason is called in these six production modules, and no others:**
   `Gamio.Facts`, `Gamio.Store.SQLite.Writer`, `Gamio.Store.SQLite.Reader`,
   `Gamio.Query.Params`, `Gamio.Query.Builder` and `Gamio.Interface.CLI`.
   Test code may call `Jason.decode!/1`. Tell:
   `grep -rln "Jason" lib/gamio --include='*.ex' | sort` lists exactly those six files.
7. **One JSON document, nothing on stdout (rule 4).** Commands and pure
   modules write nothing to stdout; the CLI prints the one encoded map. JSON
   is always the default: there is no terminal detection, and no command in
   this build prints text. Tell:
   `grep -rn "IO.puts\|IO.write" lib/gamio/commands lib/gamio/query lib/gamio/render lib/gamio/analysis` prints no lines.
8. **Exqlite is referenced only inside `lib/gamio/store/sqlite/`.** The
   commands call `adapters[:store]`; `Gamio.Store.SQLite` implements every
   `Gamio.Ports.FactStore` callback with `@impl true` and delegates to `Reader`.
   Tell: every `Gamio.Ports.FactStore` callback has an `@impl true` function in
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
11. **Coverage, formatting and Credo.** After writing code in a step, run
    `mix format` on the files listed in that step and no others. Every
    step's **Validate** ends with `mix credo --strict`, whose last line must
    read `found no issues.` Coverage (the `Total` line of `mix test --cover`)
    must not go below the baseline recorded in Preconditions; read the
    `Total` line, not the exit status.
12. **From 001's drifts.** Never write a `~s(...)` sigil around text that
    contains `)`; use `~s{...}` or a double-quoted string. Expected counts
    in a test are derived from the fixture written in the same step. Tests
    never assume `cat` or `git` lives in a particular directory. Do not
    compare `run_id` columns across runs. `Gamio.API` passes the adapters;
    each command computes its db path through `Gamio.Commands.Read`.
13. **Elixir 1.18 is the minimum.** No function or option newer than
    Elixir 1.18 may be used. `String.replace_invalid/1` (Elixir 1.16) is the
    UTF-8 normaliser.
14. **Every string from outside Gamio is valid UTF-8 before it enters a
    result map.** The store reader passes every SQLite text or blob value,
    and every result column name, through `String.replace_invalid/1`, which
    replaces invalid bytes with U+FFFD. `Jason.encode!/1` in the CLI must
    never raise on data. Tell: the reader test "query replaces invalid UTF-8
    with U+FFFD" passes.
15. **Bounded answers.** `query` and `find` page at 100 rows by default (at
    most 1000). `graph` and `module` collapse edges to one entry per
    `{language, from_unit, to_unit, kind}` with a `count`; `graph` returns at
    most `--limit` collapsed edges (default 500, at most 5000) with `total`
    and `truncated`; `module` returns at most 100 incoming and 100 outgoing
    collapsed edges with `incoming_total` and `outgoing_total`. No string in
    an answer is cut short.

### 2.5 Pull requests

Each PR is at most about 300 net new lines of `lib/` code (tests excluded),
and its last step's **Validate** runs the full gate from §2.3, so every PR is
green on its own.

- PR 1 — steps 1–4: the one-item-list fix in the store writer, unknown
  options that name the valid ones, the read-only SQL guard and the static
  schema metadata.
- PR 2 — steps 5–10: `--params` decoding, the exploration fixtures, the empty
  analysis catalog, the shared read plumbing, run resolution and the
  `describe` command.
- PR 3 — steps 11–12: run-scoped, paginated store queries and the `query`
  command.
- PR 4 — steps 13–14: structured find SQL and the `find` command.
- PR 5 — steps 15–16: the module dossier and the `module` command.
- PR 6 — steps 17–20: value-less command-line flags, the Mermaid renderer,
  the graph read and the `graph` command.
- PR 7 — steps 21–22: `gamio help` and the architecture update.

### 2.6 Message catalog

Every string below is the exact text; a step that uses one references its
id. Messages with `(...)` in tests use `~s{...}`.

Command line and API (`Gamio.Interface.CLI`, `Gamio.API`,
`Gamio.Commands.Options`):
- SC1 `Option --NAME takes no value.` (value-less flags `help` and `mermaid`)
- SC2 `Missing command. Run gamio help to list the commands.`
- SC3 `Unknown command: "COMMAND". Run gamio help to list the commands.`
- SC4 `Unknown option --NAME for command "COMMAND". Valid options: OPTIONS.`
  where `OPTIONS` is the command's allowed option names sorted and joined
  by `", "`.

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
- SR6 `Option --NAME needs a positive integer no larger than MAX.` (used for `--limit` with max 1000 or 5000 and `--depth` with max 3 or 5)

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
- SS7 `Run ID has units named "NAME" in several languages: LANGS. Pass --language to choose one.`
- SS8 `Run ID has no group named "NAME".`
- SS9 `Unknown edge kind "NAME" for run ID. Valid edge kinds: KINDS.`
- SS10 `Unknown edge kind "NAME" for run ID. The run declares no edge kinds.`
- SS11 `Run ID has no unit named "NAME" in language "LANG".`
- SS12 `Run ID has no group named "NAME" in language "LANG".`

Describe and Find and Graph:
- SD1 `Unknown topic "TOPIC". Valid topics: tables, edge_kinds, analyses, or table:<one of edge_kinds, edges, group_edges, groups, meta, phase_counts, phase_results, run_sources, runs, source_toolchains, symbols, unit_attributes, units, unresolved>.`
- SF1 `Option --entity is required: edges, groups, symbols, units.`
- SF2 uses SB1 for an unknown entity.
- SGR1 `Invalid scope "SCOPE"; expected all, unit:NAME or group:NAME.`
- SGR2 `Option --direction expects out, in or both.`
- SGR4 `Option --edge-kinds needs a comma-separated list of edge kinds.`

Known limits, documented in `gamio help` and the product doc:
- The command line reads any element that starts with `-` as an option, so
  SQL that starts with a `--` comment cannot be passed to `query`; start the
  SQL with `SELECT` or `WITH`. Any element equal to `--help` turns the
  whole line into `gamio help`.
- `query` pages wrap the caller's SQL; pages are stable only when the SQL
  has an `ORDER BY` that gives every row a unique position.

## 3. Preconditions

Check these before step 1. If one fails, stop and report. Do not fix it.

| Check | Command | Expect |
| --- | --- | --- |
| Clean working tree | `git status --short` | empty output |
| Feature 001 finished | `grep -n "^\*\*Status:\*\* done" .opencode/docs/features/001-facts-store-and-runs.md` | one line printing |
| Feature 002 finished | `grep -n "^\*\*Status:\*\* done" .opencode/docs/features/002-source-beam-and-app-collectors.md` | one line printing |
| Elixir 1.18 minimum | `grep -n 'elixir: "~> 1.18"' mix.exs` | one line printing |
| Collect options of feature 002 | `grep -c '"include-deps"' lib/gamio/commands/collect.ex` | a number of 1 or more (step 2's collect message lists `include-deps`) |
| Base is green | `mix test && mix credo --strict` | exit 0, `0 failures`, `found no issues.`; then `mix test --cover` and record the `Total` line for §2.4 rule 11 |
| Elixir and git present | `mix --version && git --version` | both exit 0 and print versions |
| Store API is available | `grep -n "def columns" deps/exqlite/lib/exqlite/sqlite3.ex` | one line printing |

## 4. Steps

### Step 1 — Store one-item lists as one JSON row

**Covers:** AC8 (attributes keep their list shape)

**Files:**
- edit `lib/gamio/store/sqlite/writer.ex` — `encode_attribute/1`
- edit `test/gamio/store/sqlite/writer_test.exs` — the expected `behaviours` row and one new test

**Do:**
1. Edit the tests first, exactly as below.
2. In `test/gamio/store/sqlite/writer_test.exs`, in the test
   `"write_run stores attribute scalars, lists and objects per the hybrid encoding"`,
   replace the line
   `["behaviours", 0, "string", "GenServer"],`
   with
   `["behaviours", 0, "json", ~s(["GenServer"])],`.
3. Append this test before the final `end` of the module:

```elixir
  test "write_run stores a one-item list as one json row and longer scalar lists as positioned rows" do
    db_path = fresh_db()

    lines = [
      ~s({"record":"header","schema_version":1,"language":"elixir","extractor":"gamio-extract-elixir","extractor_version":"0.1.0","toolchain":{"elixir":"1.20.3","otp":"29"},"root":"/r","created_at":"2026-12-22T10:00:00Z"}),
      ~s({"record":"phase","name":"source","status":"ok","message":null,"counts":{"unit":1}}),
      ~s({"record":"group","name":"g","kind":"otp_app","path":".","external":false}),
      ~s({"record":"unit","name":"M","kind":"module","group":"g","file":"lib/m.ex","line":1,"loc":1,"documented":false,"attributes":{"none":[],"one":["a"],"two":["a","b"]}})
    ]

    {:ok, parsed} = Gamio.Facts.parse(lines)
    assert write(db_path, [parsed]) == {:ok, %{run_id: 1}}

    assert rows(
             db_path,
             "SELECT key, position, value_type, value FROM unit_attributes WHERE unit_name = ? ORDER BY key, position",
             ["M"]
           ) == [
             ["none", 0, "json", "[]"],
             ["one", 0, "json", ~s(["a"])],
             ["two", 0, "string", "a"],
             ["two", 1, "string", "b"]
           ]
  end
```

4. In `lib/gamio/store/sqlite/writer.ex`, directly after the clause
   `defp encode_attribute([]), do: [{0, "json", "[]"}]`, add this clause:

```elixir
  defp encode_attribute([_item] = list), do: json_row(list)
```

   Change nothing else. A one-item list is now one `json` row, so a reader
   can tell `["GenServer"]` (one `json` row) from `"GenServer"` (one
   `string` row).

**Red check:** `mix test test/gamio/store/sqlite/writer_test.exs` after editing the tests and before editing the writer fails the two attribute tests with `["behaviours", 0, "string", "GenServer"]` and `["one", 0, "string", "a"]` in the left side of the comparison.
**Validate:** `mix test test/gamio/store/sqlite/writer_test.exs && mix credo --strict`
**Expect:** exit 0, `5 tests, 0 failures`; Credo's last line reads `found no issues.`
**If it fails:** the new clause must come after the `[]` clause and before `encode_attribute(list) when is_list(list)`; a clause placed after that one never runs.

### Step 2 — Unknown options name the valid options

**Covers:** AC11

**Files:**
- edit `lib/gamio/commands/options.ex` — the private `o1/2` message and its call
- edit `test/gamio/commands/options_test.exs` — the unknown-option assertion
- edit `test/gamio/commands/runs_test.exs` — the unknown-option assertion
- edit `test/gamio/commands/ingest_test.exs` — the unknown-option assertion
- edit `test/gamio/commands/collect_test.exs` — the unknown-option assertion

**Do:**
1. Edit the tests first. Replace each expected message exactly:
   - `test/gamio/commands/options_test.exs`:
     `{:error, ~s(Unknown option --verbose for command "runs".)}` becomes
     `{:error, ~s(Unknown option --verbose for command "runs". Valid options: db, limit.)}`
   - `test/gamio/commands/runs_test.exs`: the same replacement.
   - `test/gamio/commands/ingest_test.exs`:
     `{:error, ~s(Unknown option --nope for command "ingest".)}` becomes
     `{:error, ~s(Unknown option --nope for command "ingest". Valid options: db, root.)}`
   - `test/gamio/commands/collect_test.exs`:
     `{:error, ~s(Unknown option --nope for command "collect".)}` becomes
     `{:error, ~s(Unknown option --nope for command "collect". Valid options: db, include-deps, language, phases, root.)}`
2. In `lib/gamio/commands/options.ex`, change `validate/3` and `o1` so the
   message is SC4. The whole module body after the `@moduledoc` becomes:

```elixir
  @doc """
  Returns the options unchanged when every key is `cwd` or one of `allowed`,
  or the first unknown option named with its command and the valid options.

  Keys are strings: nothing here turns an option name into an atom.
  """
  @spec validate(map(), String.t(), [String.t()]) :: {:ok, map()} | {:error, String.t()}
  def validate(opts, command, allowed) do
    case Enum.sort(Map.keys(opts) -- ["cwd" | allowed]) do
      [] -> {:ok, opts}
      [name | _] -> {:error, o1(name, command, allowed)}
    end
  end

  defp o1(name, command, allowed) do
    valid = allowed |> Enum.sort() |> Enum.join(", ")
    "Unknown option --#{name} for command \"#{command}\". Valid options: #{valid}."
  end
```

**Red check:** `mix test test/gamio/commands/options_test.exs` after editing the tests and before editing the module fails with the old message on the left side.
**Validate:** `mix test test/gamio/commands/options_test.exs test/gamio/commands/runs_test.exs test/gamio/commands/ingest_test.exs test/gamio/commands/collect_test.exs && mix credo --strict`
**Expect:** exit 0, `0 failures`; Credo's last line reads `found no issues.`
**If it fails:** if the collect test lists other option names, feature 002 changed the collect options: stop and report the `Options.validate` line of `lib/gamio/commands/collect.ex`.

### Step 3 — Read-only SQL guard

**Covers:** AC1, AC11

**Files:**
- create `lib/gamio/query/guard.ex`
- create `test/gamio/query/guard_test.exs`

**Do:**
1. Write the test file first, exactly as below.
2. Create `lib/gamio/query/guard.ex` with exactly this code. It is
   security-critical: do not change it. Every character that is not
   whitespace or inside a comment becomes a token, so the returned SQL ends
   at the last real character (numbers, `*`, `?` and operators included).

```elixir
defmodule Gamio.Query.Guard do
  @moduledoc """
  The read-only check for `query`: a pure tokenizer that accepts exactly one
  `SELECT` statement, or one `WITH` statement whose main verb is `SELECT`.

  Comments and quoted text are skipped, so a keyword inside them never
  counts. The store connection is opened read-only as a second defense.
  """

  @empty "The SQL statement is empty."
  @several "Only one SQL statement is allowed."
  @not_read_only "The SQL statement is not read-only; only SELECT and WITH queries are allowed."
  @space [?\s, ?\t, ?\n, ?\r, ?\f]

  @doc """
  Checks one SQL statement and returns it without the comments and
  whitespace around it and without its optional trailing semicolon.
  """
  @spec check(String.t()) :: {:ok, String.t()} | {:error, String.t()}
  def check(sql) when is_binary(sql) do
    with {:ok, tokens} <- tokenize(sql, 0, []),
         {:ok, body} <- single_statement(tokens),
         :ok <- read_only(body) do
      {:ok, slice(sql, body)}
    end
  end

  defp tokenize(sql, pos, acc) when pos >= byte_size(sql), do: {:ok, Enum.reverse(acc)}
  defp tokenize(sql, pos, acc), do: token(sql, pos, rest_of(sql, pos), acc)

  defp rest_of(sql, pos), do: binary_part(sql, pos, byte_size(sql) - pos)

  defp token(sql, pos, <<c, _::binary>>, acc) when c in @space, do: tokenize(sql, pos + 1, acc)

  defp token(sql, pos, <<"--", rest::binary>>, acc) do
    case :binary.match(rest, "\n") do
      {at, 1} -> tokenize(sql, pos + 2 + at + 1, acc)
      :nomatch -> {:ok, Enum.reverse(acc)}
    end
  end

  defp token(sql, pos, <<"/*", rest::binary>>, acc) do
    case :binary.match(rest, "*/") do
      {at, 2} -> tokenize(sql, pos + 2 + at + 2, acc)
      :nomatch -> {:error, @not_read_only}
    end
  end

  defp token(sql, pos, <<q, _::binary>>, acc) when q in [?', ?", ?`] do
    quoted(sql, pos, pos + 1, q, acc)
  end

  defp token(sql, pos, <<?[, rest::binary>>, acc) do
    case :binary.match(rest, "]") do
      {at, 1} -> tokenize(sql, pos + at + 2, [{:literal, nil, pos, pos + at + 2} | acc])
      :nomatch -> {:error, @not_read_only}
    end
  end

  defp token(sql, pos, <<c, _::binary>>, acc) when c in [?(, ?), ?,, ?;] do
    tokenize(sql, pos + 1, [{:symbol, <<c>>, pos, pos + 1} | acc])
  end

  defp token(sql, pos, <<c, _::binary>> = rest, acc)
       when c in ?a..?z or c in ?A..?Z or c == ?_ do
    size = word_size(rest, 0)
    word = sql |> binary_part(pos, size) |> String.upcase()
    tokenize(sql, pos + size, [{:word, word, pos, pos + size} | acc])
  end

  defp token(sql, pos, _rest, acc) do
    tokenize(sql, pos + 1, [{:other, nil, pos, pos + 1} | acc])
  end

  defp quoted(sql, start, pos, q, acc) do
    case rest_of(sql, pos) do
      <<^q, ^q, _::binary>> -> quoted(sql, start, pos + 2, q, acc)
      <<^q, _::binary>> -> tokenize(sql, pos + 1, [{:literal, nil, start, pos + 1} | acc])
      <<_, _::binary>> -> quoted(sql, start, pos + 1, q, acc)
      <<>> -> {:error, @not_read_only}
    end
  end

  defp word_size(<<c, rest::binary>>, size)
       when c in ?a..?z or c in ?A..?Z or c in ?0..?9 or c == ?_ or c == ?$,
       do: word_size(rest, size + 1)

  defp word_size(_rest, size), do: size

  defp single_statement(tokens) do
    body = drop_final_semicolon(tokens)

    cond do
      body == [] -> {:error, @empty}
      Enum.any?(body, &semicolon?/1) -> {:error, @several}
      true -> {:ok, body}
    end
  end

  defp drop_final_semicolon(tokens) do
    case List.last(tokens) do
      {:symbol, ";", _, _} -> Enum.drop(tokens, -1)
      _other -> tokens
    end
  end

  defp semicolon?({:symbol, ";", _, _}), do: true
  defp semicolon?(_token), do: false

  defp read_only([{:word, "SELECT", _, _} | _rest]), do: :ok
  defp read_only([{:word, "WITH", _, _} | rest]), do: rest |> skip_word("RECURSIVE") |> ctes()
  defp read_only(_tokens), do: {:error, @not_read_only}

  defp ctes([{type, _, _, _} | rest]) when type in [:word, :literal] do
    with {:ok, rest} <- optional_group(rest),
         [{:word, "AS", _, _} | rest] <- rest,
         rest = rest |> skip_word("NOT") |> skip_word("MATERIALIZED"),
         [{:symbol, "(", _, _} | rest] <- rest,
         {:ok, rest} <- close(rest, 1) do
      after_cte(rest)
    else
      _other -> {:error, @not_read_only}
    end
  end

  defp ctes(_tokens), do: {:error, @not_read_only}

  defp after_cte([{:symbol, ",", _, _} | rest]), do: ctes(rest)
  defp after_cte([{:word, "SELECT", _, _} | _rest]), do: :ok
  defp after_cte(_tokens), do: {:error, @not_read_only}

  defp optional_group([{:symbol, "(", _, _} | rest]), do: close(rest, 1)
  defp optional_group(tokens), do: {:ok, tokens}

  defp close(tokens, 0), do: {:ok, tokens}
  defp close([], _depth), do: :error
  defp close([{:symbol, "(", _, _} | rest], depth), do: close(rest, depth + 1)
  defp close([{:symbol, ")", _, _} | rest], depth), do: close(rest, depth - 1)
  defp close([_token | rest], depth), do: close(rest, depth)

  defp skip_word([{:word, word, _, _} | rest], word), do: rest
  defp skip_word(tokens, _word), do: tokens

  defp slice(sql, body) do
    {_, _, first, _} = hd(body)
    {_, _, _, last} = List.last(body)
    binary_part(sql, first, last - first)
  end
end
```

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

  test "keeps numbers, operators and placeholders at the end of the SQL" do
    assert Guard.check("SELECT * FROM units WHERE loc > 10;") ==
             {:ok, "SELECT * FROM units WHERE loc > 10"}

    assert Guard.check("SELECT name FROM units WHERE name = ?") ==
             {:ok, "SELECT name FROM units WHERE name = ?"}

    assert Guard.check("SELECT 1 -- ; DROP TABLE units") == {:ok, "SELECT 1"}
    assert Guard.check("/* DELETE */ SELECT 2 /* tail */") == {:ok, "SELECT 2"}
  end

  test "rejects statements that are not read-only naming read-only in the message" do
    for sql <- [
          "DELETE FROM units",
          "UPDATE units SET loc = 0",
          "INSERT INTO units (name) VALUES ('x')",
          "PRAGMA table_info(units)",
          "ATTACH DATABASE 'x.db' AS x",
          "WITH x AS (SELECT 1) DELETE FROM units",
          "WITH x AS (SELECT 1) INSERT INTO units SELECT * FROM x"
        ] do
      assert Guard.check(sql) == {:error, @not_read_only}
    end
  end

  test "rejects unterminated quotes and comments as not read-only" do
    for sql <- ["SELECT 'x", ~s{SELECT "x}, "SELECT [x", "SELECT 1 /* open"] do
      assert Guard.check(sql) == {:error, @not_read_only}
    end
  end

  test "rejects more than one statement" do
    for sql <- [
          "SELECT 1; SELECT 2",
          "SELECT 1; DROP TABLE units",
          "SELECT 1;;",
          "WITH x AS (SELECT 1) SELECT 1; DELETE FROM units"
        ] do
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
**Validate:** `mix test test/gamio/query/guard_test.exs && mix credo --strict`
**Expect:** exit 0, `6 tests, 0 failures`; Credo's last line reads `found no issues.`
**If it fails:** compare the module character by character with the code above; the clause order of `token/4` matters (whitespace, `--`, `/*`, quotes, `[`, symbols, words, everything else).

### Step 4 — Static schema and entity metadata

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
- `symbols`: fields `["language", "unit_name", "name", "arity", "kind", "public", "file", "line_start", "line_end", "loc", "complexity", "documented", "specced"]`; default order `[{"language", "asc"}, {"unit_name", "asc"}, {"name", "asc"}, {"arity", "asc"}, {"kind", "asc"}]`; boolean fields `["public", "documented", "specced"]` (`specced` may also be null, which stays null).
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
    assert Schema.boolean_field?("symbols", "specced")
    refute Schema.boolean_field?("units", "name")
    refute Schema.boolean_field?("nope", "documented")
  end
end
```

**Red check:** `mix test test/gamio/query/schema_test.exs` after writing the test and before writing the module fails with `module Gamio.Query.Schema is not available`.
**Validate:** `mix test test/gamio/query/schema_test.exs && mix compile --warnings-as-errors && mix format --check-formatted && mix test && mix credo --strict`
**Expect:** exit 0; the schema test file reports `5 tests, 0 failures`; the full suite reports `0 failures`; Credo's last line reads `found no issues.`
**If it fails:** count the tables and columns against `lib/gamio/store/sqlite/schema.ex`; a missing table name or a column whose nullable flag disagrees with the DDL makes the metadata or fixture wrong.

### Step 5 — Parameter JSON decoding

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
**Validate:** `mix test test/gamio/query/params_test.exs && mix credo --strict`
**Expect:** exit 0, `4 tests, 0 failures`; Credo's last line reads `found no issues.`
**If it fails:** use `Jason.decode/1`, not `Jason.decode!/1`; a raised `Jason.DecodeError` means the non-bang function was not used.

### Step 6 — Exploration fixtures and test helper

**Covers:** setup

**Files:**
- create `test/fixtures/facts/exploration_v1.jsonl`
- create `test/fixtures/facts/exploration_minimal.jsonl`
- create `test/fixtures/facts/exploration_go.jsonl`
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

4. Create `test/fixtures/facts/exploration_go.jsonl` with exactly these
   eight lines. It holds a second language whose unit `Shop.Accounts` has
   the same name as an elixir unit, and two references from
   `Shop.Accounts` to `Shop.Store` of the same kind, so tests can check
   `--language` and edge collapsing:

```jsonl
{"record":"header","schema_version":1,"language":"go","extractor":"gamio-extract-go","extractor_version":"0.1.0","toolchain":{"go":"1.23"},"root":"/tmp/gamio-exploration-root","created_at":"2026-12-21T10:00:00Z"}
{"record":"phase","name":"source","status":"ok","message":null,"counts":{"unit":2}}
{"record":"edge_kind","name":"call","compile_time":false,"meaning":"a call to another package"}
{"record":"group","name":"shop","kind":"go_module","path":".","external":false}
{"record":"unit","name":"Shop.Accounts","kind":"package","group":"shop","file":null,"line":null,"loc":8,"documented":false,"attributes":{}}
{"record":"unit","name":"Shop.Store","kind":"package","group":"shop","file":null,"line":null,"loc":5,"documented":false,"attributes":{}}
{"record":"edge","kind":"call","from_unit":"Shop.Accounts","from_symbol":null,"to_unit":"Shop.Store","to_symbol":null,"file":"admin.go","line":3}
{"record":"edge","kind":"call","from_unit":"Shop.Accounts","from_symbol":null,"to_unit":"Shop.Store","to_symbol":null,"file":"accounts.go","line":9}
```

5. Create `test/support/exploration.ex` with `@moduledoc` and these
   public functions, each with `@doc` and `@spec`:
   - `facts/0` returns `Gamio.Facts.file()`: read
     `test/fixtures/facts/exploration_v1.jsonl` with `File.read!/1`, split
     on `"\n"`, call `Gamio.Facts.parse/1`, and return the file from its
     `{:ok, file}` result.
   - `minimal_facts/0` returns `Gamio.Facts.file()`: the same for
     `test/fixtures/facts/exploration_minimal.jsonl`.
   - `go_facts/0` returns `Gamio.Facts.file()`: the same for
     `test/fixtures/facts/exploration_go.jsonl`.
   - `seed/1` takes a db path and returns `:ok`: call
     `Gamio.Store.SQLite.Writer.write_run/3` with attrs
     `%{root: "/tmp/gamio-exploration-root", git_sha: "abc123", started_at: "2026-12-21T10:00:00Z", finished_at: "2026-12-21T10:00:01Z"}`
     and `[facts()]`, and return `:ok` when the result is
     `{:ok, %{run_id: _}}`.
   - `seed_minimal/1` takes a db path and returns `:ok`: the same with root
     `"/tmp/gamio-minimal-root"`, git_sha `"def456"`, the same times and
     `[minimal_facts()]`.
   - `seed_mixed/1` takes a db path and returns `:ok`: the same attrs as
     `seed/1` and the two files `[facts(), go_facts()]` in one run.
   - `seed_twice/1` takes a db path, calls `seed/1` twice and returns `:ok`.
   - `golden/1` takes a name and returns the decoded map of
     `test/golden/<name>.json` using `File.read!/1` and `Jason.decode!/1`.
6. Write the tests:

```elixir
defmodule Gamio.Test.ExplorationTest do
  use ExUnit.Case

  alias Gamio.Store.SQLite.Reader
  alias Gamio.Test.{Exploration, Sandbox}

  test "facts/0, minimal_facts/0 and go_facts/0 parse the fixtures with their record counts" do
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

    go = Exploration.go_facts()
    assert go.header.language == "go"
    assert length(go.units) == 2
    assert length(go.edges) == 2
  end

  test "seed/1, seed_twice/1 and seed_mixed/1 write readable runs" do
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

    db_mixed = Path.join(dir, "mixed.db")
    assert Exploration.seed_mixed(db_mixed) == :ok
    assert {:ok, %{runs: [mixed], total: 1}} = Reader.list_runs(db_mixed, 20)
    assert mixed["languages"] == ["elixir", "go"]
  end

  test "golden/1 decodes a golden file" do
    assert Exploration.golden("cli_unknown_command")["ok"] == false
  end
end
```

**Red check:** `mix test test/support/exploration_test.exs` after writing the test and before writing the helper fails with `module Gamio.Test.Exploration is not available`.
**Validate:** `mix test test/support/exploration_test.exs && mix credo --strict`
**Expect:** exit 0, `3 tests, 0 failures`; Credo's last line reads `found no issues.`
**If it fails:** check the fixture line counts and JSON punctuation; `Gamio.Facts.parse/1` rejects a missing required field by naming its line.

### Step 7 — Empty analysis catalog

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
**Validate:** `mix test test/gamio/analysis/catalog_test.exs && mix credo --strict`
**Expect:** exit 0, `1 test, 0 failures`; Credo's last line reads `found no issues.`
**If it fails:** the function head must accept any list; a clause matching only `["elixir"]` fails the second assertion.

### Step 8 — Shared plumbing for read commands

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
**Validate:** `mix test test/gamio/commands/read_test.exs && mix credo --strict`
**Expect:** exit 0, `5 tests, 0 failures`; Credo's last line reads `found no issues.`
**If it fails:** parse integers with `Integer.parse/1` and require the rest to be `""`; `String.to_integer/1` raises on bad input.

### Step 9 — Store run resolution, describe data and UTF-8 cleaning

**Covers:** AC6, AC3

**Files:**
- edit `lib/gamio/ports/fact_store.ex` — add `resolve_run/2` and `describe_run/2` callbacks
- edit `lib/gamio/store/sqlite.ex` — implement both callbacks with `@impl true`
- edit `lib/gamio/store/sqlite/reader.ex` — add `resolve_run/2`, `describe_run/2` and the private helpers below; change the private `query/3`
- edit `test/gamio/store/sqlite/reader_test.exs` — add the new tests

**Do:**
1. Append the tests below to `test/gamio/store/sqlite/reader_test.exs`
   (add `alias Gamio.Test.Exploration` next to the existing aliases).
2. In `lib/gamio/ports/fact_store.ex`, add exactly these callbacks:

```elixir
  @callback resolve_run(Gamio.Context.t(), pos_integer() | nil) ::
              {:ok, map()} | {:error, String.t()}

  @callback describe_run(Gamio.Context.t(), pos_integer()) ::
              {:ok, %{String.t() => list()}} | {:error, String.t()}
```

3. In `lib/gamio/store/sqlite.ex`, implement both callbacks with
   `@impl true`, the same `@spec` as the callback and delegation:
   - `resolve_run(ctx, requested)` calls
     `Reader.resolve_run(ctx.db_path, requested)`;
   - `describe_run(ctx, run_id)` calls
     `Reader.describe_run(ctx.db_path, run_id)`.
4. In `lib/gamio/store/sqlite/reader.ex`:
   1. Change the `@moduledoc` to
      `"Read-only queries over the store: runs, run-scoped queries, module dossiers and graph views."`.
   2. Replace the private `query/3` with the version below. It cleans every
      text value with `String.replace_invalid/1` (§2.4 rule 14), so
      `list_runs/2` is cleaned too.
   3. Add `resolve_run/2`, `describe_run/2` and the private helpers exactly
      as below. Keep the existing functions.

```elixir
  @run_sql "SELECT id, root, git_sha, started_at, finished_at FROM runs"

  @doc """
  Returns the requested run, or the newest run when `requested` is `nil`,
  as a map with its id, root, git sha, times and sorted languages.
  """
  @spec resolve_run(String.t(), pos_integer() | nil) :: {:ok, map()} | {:error, String.t()}
  def resolve_run(db_path, requested) do
    with {:ok, conn} <- SQLite.open_readonly(db_path) do
      result = find_run(conn, db_path, requested)
      Exqlite.Sqlite3.close(conn)
      result
    end
  end

  @doc """
  Returns the run's sorted languages and its declared edge kinds sorted by
  language and name, with `compile_time` as a boolean.
  """
  @spec describe_run(String.t(), pos_integer()) ::
          {:ok, %{String.t() => list()}} | {:error, String.t()}
  def describe_run(db_path, run_id) do
    with {:ok, conn} <- SQLite.open_readonly(db_path) do
      result = read_description(conn, run_id)
      Exqlite.Sqlite3.close(conn)
      result
    end
  end

  defp find_run(conn, db_path, requested) do
    if table?(conn, "runs") do
      read_run(conn, db_path, requested)
    else
      {:error, ss1(db_path)}
    end
  end

  defp read_run(conn, db_path, nil) do
    case read_rows(conn, @run_sql <> " ORDER BY id DESC LIMIT 1", []) do
      {:ok, [row]} -> run_with_languages(conn, row)
      {:ok, []} -> {:error, ss1(db_path)}
      {:error, _message} = error -> error
    end
  end

  defp read_run(conn, db_path, id) do
    case read_rows(conn, @run_sql <> " WHERE id = ?", [id]) do
      {:ok, [row]} -> run_with_languages(conn, row)
      {:ok, []} -> {:error, ss2(db_path, id)}
      {:error, _message} = error -> error
    end
  end

  defp run_with_languages(conn, [id, root, sha, started, finished]) do
    with {:ok, languages} <- run_languages(conn, id) do
      {:ok,
       %{
         "id" => id,
         "root" => root,
         "git_sha" => sha,
         "started_at" => started,
         "finished_at" => finished,
         "languages" => languages
       }}
    end
  end

  defp run_languages(conn, run_id) do
    sql = "SELECT language FROM run_sources WHERE run_id = ? ORDER BY language"

    with {:ok, rows} <- read_rows(conn, sql, [run_id]) do
      {:ok, Enum.map(rows, &hd/1)}
    end
  end

  defp read_description(conn, run_id) do
    sql =
      "SELECT language, name, compile_time, meaning FROM edge_kinds WHERE run_id = ? ORDER BY language, name"

    with {:ok, languages} <- run_languages(conn, run_id),
         {:ok, rows} <- read_rows(conn, sql, [run_id]) do
      {:ok, %{"languages" => languages, "edge_kinds" => Enum.map(rows, &edge_kind/1)}}
    end
  end

  defp edge_kind([language, name, compile_time, meaning]) do
    %{
      "language" => language,
      "name" => name,
      "compile_time" => compile_time == 1,
      "meaning" => meaning
    }
  end

  defp read_rows(conn, sql, params) do
    case query(conn, sql, params) do
      {:ok, rows} -> {:ok, rows}
      {:error, reason} -> {:error, ss4(reason)}
    end
  end

  defp query(conn, sql, params) do
    with {:ok, stmt} <- Exqlite.Sqlite3.prepare(conn, sql),
         :ok <- Exqlite.Sqlite3.bind(stmt, params),
         {:ok, rows} <- Exqlite.Sqlite3.fetch_all(conn, stmt) do
      Exqlite.Sqlite3.release(conn, stmt)
      {:ok, Enum.map(rows, fn row -> Enum.map(row, &clean/1) end)}
    end
  end

  defp clean(value) when is_binary(value), do: String.replace_invalid(value)
  defp clean(value), do: value

  defp ss1(path), do: "No runs in the store at #{path}. Run gamio collect first."
  defp ss2(path, id), do: "The store at #{path} has no run #{id}. Run gamio runs to list them."
  defp ss4(reason), do: "The query failed: #{reason_text(reason)}."

  defp reason_text(reason) when is_binary(reason), do: String.replace_invalid(reason)
  defp reason_text(reason), do: inspect(reason)
```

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
    assert Exploration.seed(db_path) == :ok

    assert Reader.resolve_run(db_path, 9) ==
             {:error, "The store at #{db_path} has no run 9. Run gamio runs to list them."}
  end

  test "describe_run returns run languages and declared edge kinds sorted" do
    {_dir, db_path} = fresh_db()
    assert Exploration.seed(db_path) == :ok

    assert Reader.describe_run(db_path, 1) ==
             {:ok,
              %{
                "languages" => ["elixir"],
                "edge_kinds" => [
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

**Red check:** `mix test test/gamio/store/sqlite/reader_test.exs` after adding the tests and before adding the reader functions fails with `UndefinedFunctionError` for `Reader.resolve_run/2`.
**Validate:** `mix test test/gamio/store/sqlite/reader_test.exs && mix credo --strict`
**Expect:** exit 0, `9 tests, 0 failures`; Credo's last line reads `found no issues.`
**If it fails:** the existing `table?/2` helper is reused by `find_run/3`; a `CompileError` about `query/3` defined twice means the old private `query/3` was kept next to the new one.

### Step 10 — Describe command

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
      `%{"languages" => languages, "edge_kinds" => edge_kinds}`.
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

**Red check:** `mix test test/gamio/commands/describe_test.exs` after writing the tests and the golden file and before creating the command module fails with `Unknown command: "describe"` in the left side of the assertions.
**Validate:** `mix test test/gamio/commands/describe_test.exs && mix compile --warnings-as-errors && mix format --check-formatted && mix test && mix credo --strict`
**Expect:** exit 0; the describe test file reports `7 tests, 0 failures`; the full suite reports `0 failures`; Credo's last line reads `found no issues.`
**If it fails:** compare the golden table data against the step 4 metadata list; a single meaning or nullable difference fails the decoded comparison. The unknown topic message lists table names from `Schema.table_names()` joined by `", "`.

### Step 11 — Run-scoped, paginated store queries

**Covers:** AC1, AC2, AC5, AC6, AC13

**Files:**
- edit `lib/gamio/ports/fact_store.ex` — add the `query/6` callback
- edit `lib/gamio/store/sqlite.ex` — implement `query/6` with `@impl true`
- edit `lib/gamio/store/sqlite/reader.ex` — add `query/6` and its private helpers
- edit `test/gamio/store/sqlite/reader_test.exs` — add the new tests

**Do:**
1. Append the tests below to `test/gamio/store/sqlite/reader_test.exs`.
2. In `lib/gamio/ports/fact_store.ex`, add:

```elixir
  @callback query(
              Gamio.Context.t(),
              pos_integer(),
              String.t(),
              [term()],
              pos_integer(),
              non_neg_integer()
            ) ::
              {:ok,
               %{
                 columns: [String.t()],
                 rows: [map()],
                 total: non_neg_integer(),
                 truncated: boolean()
               }}
              | {:error, String.t()}
```

3. In `lib/gamio/store/sqlite.ex`, implement `query/6` with `@impl true`,
   the same `@spec` as the callback and delegation to
   `Reader.query(ctx.db_path, run_id, sql, params, limit, offset)`.
4. In `lib/gamio/store/sqlite/reader.ex`, add exactly this code. The
   temporary views make unqualified table names see only the selected run
   while `main.<table>` still reaches every run; the views live only in the
   connection's temporary schema. The run id is the only interpolated value
   (an integer, guarded), because SQLite views cannot hold parameters.

```elixir
  @scoped_tables ~w(run_sources phase_results phase_counts source_toolchains edge_kinds groups group_edges units unit_attributes symbols edges unresolved)

  @doc """
  Runs one read-only statement against one run and returns one page of rows
  keyed by column name, the total row count and whether rows remain.

  Unqualified table names see only `run_id`; `main.<table>` sees every run.
  """
  @spec query(String.t(), pos_integer(), String.t(), [term()], pos_integer(), non_neg_integer()) ::
          {:ok, map()} | {:error, String.t()}
  def query(db_path, run_id, sql, params, limit, offset) when is_integer(run_id) do
    with {:ok, conn} <- SQLite.open_readonly(db_path) do
      result = run_query(conn, %{run_id: run_id, sql: sql, params: params}, limit, offset)
      Exqlite.Sqlite3.close(conn)
      result
    end
  end

  defp run_query(conn, %{run_id: run_id, sql: sql, params: params}, limit, offset) do
    count_sql = "SELECT COUNT(*) FROM (" <> sql <> ")"
    page_sql = "SELECT * FROM (" <> sql <> ") LIMIT ? OFFSET ?"

    with :ok <- scope_views(conn, run_id),
         {:ok, columns} <- inspect_statement(conn, sql, length(params)),
         {:ok, [[total]]} <- read_rows(conn, count_sql, params),
         {:ok, rows} <- read_rows(conn, page_sql, params ++ [limit, offset]) do
      {:ok,
       %{
         columns: columns,
         rows: Enum.map(rows, fn row -> columns |> Enum.zip(row) |> Map.new() end),
         total: total,
         truncated: offset + length(rows) < total
       }}
    end
  end

  defp scope_views(conn, run_id) do
    views = [{"runs", "id"} | Enum.map(@scoped_tables, &{&1, "run_id"})]

    Enum.reduce_while(views, :ok, fn {table, column}, :ok ->
      sql =
        "CREATE TEMP VIEW #{table} AS SELECT * FROM main.#{table} WHERE #{column} = #{run_id}"

      case Exqlite.Sqlite3.execute(conn, sql) do
        :ok -> {:cont, :ok}
        {:error, reason} -> {:halt, {:error, ss4(reason)}}
      end
    end)
  end

  defp inspect_statement(conn, sql, given) do
    case Exqlite.Sqlite3.prepare(conn, sql) do
      {:ok, stmt} ->
        result = statement_columns(conn, stmt, given)
        Exqlite.Sqlite3.release(conn, stmt)
        result

      {:error, reason} ->
        {:error, ss4(reason)}
    end
  end

  defp statement_columns(conn, stmt, given) do
    expected = Exqlite.Sqlite3.bind_parameter_count(stmt)

    if expected == given do
      columns_of(conn, stmt)
    else
      {:error, ss3(expected, given)}
    end
  end

  defp columns_of(conn, stmt) do
    case Exqlite.Sqlite3.columns(conn, stmt) do
      {:ok, columns} -> unique_columns(Enum.map(columns, &clean/1))
      {:error, reason} -> {:error, ss4(reason)}
    end
  end

  defp unique_columns(columns) do
    case first_duplicate(columns) do
      nil -> {:ok, columns}
      name -> {:error, ss5(name)}
    end
  end

  defp first_duplicate(names) do
    names
    |> Enum.with_index()
    |> Enum.find_value(fn {name, index} -> if name in Enum.take(names, index), do: name end)
  end

  defp ss3(expected, given), do: "The query expects #{expected} parameter(s), got #{given}."
  defp ss5(name), do: "The query returns duplicate column name \"#{name}\"."
```

   The parameter count and duplicate columns are checked on the caller's
   statement before it is wrapped: the page wrapper adds exactly two
   placeholders (`LIMIT ? OFFSET ?`) and would rename duplicate columns.
5. Add the tests:

```elixir
  test "query scopes table names to the selected run and main reaches all runs" do
    {_dir, db_path} = fresh_db()
    write(db_path, [parsed_file()])
    assert Exploration.seed(db_path) == :ok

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
    assert Exploration.seed(db_path) == :ok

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
    assert Exploration.seed(db_path) == :ok

    assert Reader.query(db_path, 1, "SELECT name AS x, kind AS x FROM units", [], 100, 0) ==
             {:error, ~s{The query returns duplicate column name "x".}}

    assert Reader.query(db_path, 1, "SELECT ? AS a, ? AS b", [1], 100, 0) ==
             {:error, "The query expects 2 parameter(s), got 1."}

    assert Reader.query(db_path, 1, "SELECT ? AS a, ? AS b", [1, 2, 3], 100, 0) ==
             {:error, "The query expects 2 parameter(s), got 3."}

    assert {:error, "The query failed: " <> _rest} =
             Reader.query(db_path, 1, "SELECT FROM units", [], 100, 0)
  end

  test "query replaces invalid UTF-8 with U+FFFD" do
    {_dir, db_path} = fresh_db()
    assert Exploration.seed(db_path) == :ok

    assert {:ok, %{rows: [%{"b" => "\uFFFD"}]}} =
             Reader.query(db_path, 1, "SELECT x'ff' AS b", [], 100, 0)
  end

  test "query leaves the store file unchanged" do
    {dir, db_path} = fresh_db()
    assert Exploration.seed(db_path) == :ok
    before = {File.read!(db_path), dir |> File.ls!() |> Enum.sort()}

    assert {:ok, _result} =
             Reader.query(db_path, 1, "SELECT name FROM units", [], 100, 0)

    assert {File.read!(db_path), dir |> File.ls!() |> Enum.sort()} == before
  end
```

**Red check:** `mix test test/gamio/store/sqlite/reader_test.exs` after adding the tests and before adding `Reader.query/6` fails with `UndefinedFunctionError` for `Reader.query/6`.
**Validate:** `mix test test/gamio/store/sqlite/reader_test.exs && mix credo --strict`
**Expect:** exit 0, `14 tests, 0 failures`; Credo's last line reads `found no issues.`
**If it fails:** if `CREATE TEMP VIEW` returns a read-only error, stop and report (assumption in product doc §2.4); do not open the store writable. If the `WITH` count test fails, stop and report the SQLite error.

### Step 12 — Query command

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
             {:error,
              ~s{Unknown option --verbose for command "query". Valid options: cursor, db, limit, params, run.}}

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

**Red check:** `mix test test/gamio/commands/query_test.exs` after writing the tests and the golden file and before creating the command module fails with `Unknown command: "query"` in the left side of the assertions.
**Validate:** `mix test test/gamio/commands/query_test.exs && mix compile --warnings-as-errors && mix format --check-formatted && mix test && mix credo --strict`
**Expect:** exit 0; the query test file reports `7 tests, 0 failures`; the full suite reports `0 failures`; Credo's last line reads `found no issues.`
**If it fails:** check that `Query` calls `Guard.check/1` before the store and passes `opts["params"]` through `Params.parse/1`; a raw SQL string in `Reader.query/6` fails the wrong-parameter-count test only if the count check is before bind.

### Step 13 — Structured find SQL

**Covers:** AC10, AC11

**Files:**
- create `lib/gamio/query/builder.ex`
- create `test/gamio/query/builder_test.exs`

**Do:**
1. Write the test file first, exactly as below.
2. Create `lib/gamio/query/builder.ex` with exactly this code. Field names
   in the SQL come only from `Gamio.Query.Schema` after validation; every
   value is a bound parameter. Where fields and their operators are sorted
   by name; order entries keep the caller's order.

```elixir
defmodule Gamio.Query.Builder do
  @moduledoc """
  Turns the structured `find` options (`--where`, `--fields`, `--order`)
  into one parameterized SQL statement over one entity.

  Field names come only from `Gamio.Query.Schema`; every value is a bound
  parameter, so no input is ever pasted into the SQL text.
  """

  alias Gamio.Query.Schema

  @comparisons %{"eq" => "=", "ne" => "!=", "lt" => "<", "lte" => "<=", "gt" => ">", "gte" => ">="}

  @sb2 "Option --fields needs a JSON array of field names."
  @sb5 "Option --where needs a JSON object of field conditions."
  @sb8 ~s{Operator "like" in --where needs a string value.}
  @sb9 ~s{Operator "in" in --where needs a non-empty array of values.}
  @sb10 ~s{Option --order needs a JSON array like ["field", "field desc"].}

  @doc """
  Builds the SQL, the bound parameters and the selected fields for one
  entity from the string options `"where"`, `"fields"` and `"order"`.
  """
  @spec find(String.t(), map()) ::
          {:ok, %{sql: String.t(), params: [term()], fields: [String.t()]}}
          | {:error, String.t()}
  def find(entity, opts) do
    case Schema.entity(entity) do
      nil -> {:error, sb1(entity)}
      spec -> build(entity, spec, opts)
    end
  end

  defp build(entity, spec, opts) do
    with {:ok, fields} <- fields(entity, spec, opts["fields"]),
         {:ok, clauses, params} <- where(entity, spec, opts["where"]),
         {:ok, order} <- order(entity, spec, opts["order"]) do
      {:ok, %{sql: sql(entity, fields, clauses, order), params: params, fields: fields}}
    end
  end

  defp fields(_entity, spec, nil), do: {:ok, spec.fields}

  defp fields(entity, spec, raw) do
    case Jason.decode(raw) do
      {:ok, [_ | _] = names} -> check_fields(entity, spec, names)
      _other -> {:error, @sb2}
    end
  end

  defp check_fields(entity, spec, names) do
    cond do
      not Enum.all?(names, &is_binary/1) -> {:error, @sb2}
      duplicate = first_duplicate(names) -> {:error, sb3(duplicate)}
      unknown = Enum.find(names, &(&1 not in spec.fields)) -> {:error, sb4(unknown, entity)}
      true -> {:ok, names}
    end
  end

  defp first_duplicate(names) do
    names
    |> Enum.with_index()
    |> Enum.find_value(fn {name, index} -> if name in Enum.take(names, index), do: name end)
  end

  defp where(_entity, _spec, nil), do: {:ok, [], []}

  defp where(entity, spec, raw) do
    case Jason.decode(raw) do
      {:ok, conditions} when is_map(conditions) ->
        conditions |> Enum.sort() |> conditions(entity, spec, [], [])

      _other ->
        {:error, @sb5}
    end
  end

  defp conditions([], _entity, _spec, clauses, params), do: {:ok, clauses, params}

  defp conditions([{field, value} | rest], entity, spec, clauses, params) do
    if field in spec.fields do
      with {:ok, new_clauses, new_params} <- condition(field, value) do
        conditions(rest, entity, spec, clauses ++ new_clauses, params ++ new_params)
      end
    else
      {:error, sb4(field, entity)}
    end
  end

  defp condition(field, nil), do: {:ok, [quoted(field) <> " IS NULL"], []}

  defp condition(field, value) when is_map(value) and map_size(value) == 0,
    do: {:error, sb6(field)}

  defp condition(field, value) when is_map(value),
    do: value |> Enum.sort() |> operators(field, [], [])

  defp condition(field, value) when is_list(value), do: {:error, sb6(field)}
  defp condition(field, value), do: {:ok, [quoted(field) <> " = ?"], [bound(value)]}

  defp operators([], _field, clauses, params), do: {:ok, clauses, params}

  defp operators([{op, value} | rest], field, clauses, params) do
    with {:ok, clause, new_params} <- operator(op, field, value) do
      operators(rest, field, clauses ++ [clause], params ++ new_params)
    end
  end

  defp operator("eq", field, nil), do: {:ok, quoted(field) <> " IS NULL", []}
  defp operator("ne", field, nil), do: {:ok, quoted(field) <> " IS NOT NULL", []}

  defp operator("like", field, value) when is_binary(value),
    do: {:ok, quoted(field) <> " LIKE ?", [value]}

  defp operator("like", _field, _value), do: {:error, @sb8}
  defp operator("in", field, [_ | _] = values), do: in_clause(field, values)
  defp operator("in", _field, _value), do: {:error, @sb9}

  defp operator(op, field, value) do
    cond do
      not Map.has_key?(@comparisons, op) -> {:error, sb7(op)}
      scalar?(value) -> {:ok, quoted(field) <> " " <> @comparisons[op] <> " ?", [bound(value)]}
      true -> {:error, sb6(field)}
    end
  end

  defp in_clause(field, values) do
    if Enum.all?(values, &scalar?/1) do
      marks = Enum.map_join(values, ", ", fn _value -> "?" end)
      {:ok, quoted(field) <> " IN (" <> marks <> ")", Enum.map(values, &bound/1)}
    else
      {:error, sb6(field)}
    end
  end

  defp scalar?(value), do: is_binary(value) or is_number(value) or is_boolean(value)

  defp bound(true), do: 1
  defp bound(false), do: 0
  defp bound(value), do: value

  defp order(_entity, spec, nil), do: {:ok, spec.default_order}

  defp order(entity, spec, raw) do
    case Jason.decode(raw) do
      {:ok, [_ | _] = entries} -> order_entries(entries, entity, spec, [])
      _other -> {:error, @sb10}
    end
  end

  defp order_entries([], _entity, _spec, acc), do: {:ok, Enum.reverse(acc)}

  defp order_entries([entry | rest], entity, spec, acc) do
    with {:ok, pair} <- order_entry(entry, entity, spec) do
      order_entries(rest, entity, spec, [pair | acc])
    end
  end

  defp order_entry(entry, entity, spec) when is_binary(entry) do
    case String.split(entry) do
      [field] -> order_field(field, "asc", entity, spec)
      [field, direction] -> order_direction(field, direction, entity, spec)
      _other -> {:error, @sb10}
    end
  end

  defp order_entry(_entry, _entity, _spec), do: {:error, @sb10}

  defp order_direction(field, direction, entity, spec) do
    case String.downcase(direction) do
      dir when dir in ["asc", "desc"] -> order_field(field, dir, entity, spec)
      _other -> {:error, sb11(direction, field)}
    end
  end

  defp order_field(field, dir, entity, spec) do
    if field in spec.fields, do: {:ok, {field, dir}}, else: {:error, sb4(field, entity)}
  end

  defp sql(entity, fields, clauses, order) do
    select = "SELECT " <> Enum.map_join(fields, ", ", &quoted/1) <> " FROM " <> quoted(entity)
    filter = if clauses == [], do: "", else: " WHERE " <> Enum.join(clauses, " AND ")

    sort =
      " ORDER BY " <>
        Enum.map_join(order, ", ", fn {field, dir} -> quoted(field) <> " " <> String.upcase(dir) end)

    select <> filter <> sort
  end

  defp quoted(name), do: ~s{"#{name}"}

  defp sb1(entity),
    do: ~s{Unknown entity "#{entity}". Valid entities: edges, groups, symbols, units.}

  defp sb3(field), do: ~s{Option --fields lists field "#{field}" more than once.}
  defp sb4(field, entity), do: ~s{Unknown field "#{field}" for entity "#{entity}".}
  defp sb6(field), do: ~s{Invalid value for field "#{field}" in --where.}

  defp sb7(op),
    do: ~s{Unknown operator "#{op}" in --where; allowed: eq, ne, lt, lte, gt, gte, like, in.}

  defp sb11(direction, field),
    do: ~s{Invalid order direction "#{direction}" for field "#{field}"; use asc or desc.}
end
```

3. Write the tests:

```elixir
defmodule Gamio.Query.BuilderTest do
  use ExUnit.Case, async: true

  alias Gamio.Query.Builder

  test "find/2 with no filters selects default fields in the default order" do
    assert {:ok, result} = Builder.find("units", %{})

    assert result.fields ==
             ["language", "name", "kind", "group_name", "file", "line", "loc", "documented"]

    assert result.params == []

    assert result.sql ==
             ~s{SELECT "language", "name", "kind", "group_name", "file", "line", "loc", "documented" FROM "units" ORDER BY "language" ASC, "name" ASC}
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

    assert Builder.find("units", %{"where" => ~s({"loc":{}})}) ==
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
**Validate:** `mix test test/gamio/query/builder_test.exs && mix credo --strict`
**Expect:** exit 0, `6 tests, 0 failures`; Credo's last line reads `found no issues.`
**If it fails:** compare the module with the code above; where fields and operators are sorted before joining (the expected SQL orders `loc` operators `gte` before `lt`).

### Step 14 — Find command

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
      fields keep their values. `specced` is a boolean field that may be
      `nil`, which stays `nil`.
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

    assert {:ok, %{data: specced}} =
             call(db, dir, %{
               "run" => "1",
               "entity" => "symbols",
               "where" => ~s({"unit_name":"Shop.Accounts"}),
               "fields" => ~s(["name","specced"])
             })

    assert specced["rows"] == [
             %{"name" => "create_user", "specced" => false},
             %{"name" => "find_user", "specced" => true},
             %{"name" => "validate", "specced" => nil}
           ]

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

**Red check:** `mix test test/gamio/commands/find_test.exs` after writing the tests and the golden file and before creating the command module fails with `Unknown command: "find"` in the left side of the assertions.
**Validate:** `mix test test/gamio/commands/find_test.exs && mix compile --warnings-as-errors && mix format --check-formatted && mix test && mix credo --strict`
**Expect:** exit 0; the find test file reports `7 tests, 0 failures`; the full suite reports `0 failures`; Credo's last line reads `found no issues.`
**If it fails:** confirm boolean conversion happens on returned rows (ids `1/0` must become `true/false`), that `Read.no_args/2` runs before entity validation, and that missing entity uses SF1 while an unknown entity uses SB1.

### Step 15 — Module dossier read

**Covers:** AC7, AC8

**Files:**
- edit `lib/gamio/ports/fact_store.ex` — add the `module_info/4` callback
- edit `lib/gamio/store/sqlite.ex` — implement `module_info/4` with `@impl true`
- edit `lib/gamio/store/sqlite/reader.ex` — add `module_info/4` and its private helpers
- edit `test/gamio/store/sqlite/reader_test.exs` — add the new tests

**Do:**
1. Append the tests below to `test/gamio/store/sqlite/reader_test.exs`.
2. In `lib/gamio/ports/fact_store.ex`, add:

```elixir
  @callback module_info(
              Gamio.Context.t(),
              pos_integer(),
              String.t(),
              %{depth: pos_integer(), language: String.t() | nil}
            ) :: {:ok, map()} | {:error, String.t()}
```

3. In `lib/gamio/store/sqlite.ex`, implement `module_info/4` with
   `@impl true`, the same `@spec` as the callback and delegation to
   `Reader.module_info(ctx.db_path, run_id, name, opts)`.
4. In `lib/gamio/store/sqlite/reader.ex`, add exactly this code. The
   helpers `find_unit/4`, `with_language/3`, `edge_rows/3`,
   `collapse_edges/1`, `reach/4`, `unit_summaries/2` and `keep_units/2` are
   reused by `graph/3` in step 19.

```elixir
  @edge_cap 100

  @units_sql "SELECT language, name, kind, group_name, file, line, loc FROM units WHERE run_id = ? ORDER BY language, name"

  @doc """
  Returns everything known about one unit of the run: its facts and
  attributes, its symbols, its collapsed incoming and outgoing edges (at most
  100 each, with their totals), the unresolved references that name it and
  the unit summaries within `depth` hops in either direction.

  `language` chooses between units that share a name; `nil` accepts a name
  that only one language holds.
  """
  @spec module_info(String.t(), pos_integer(), String.t(), map()) ::
          {:ok, map()} | {:error, String.t()}
  def module_info(db_path, run_id, name, %{depth: depth, language: language}) do
    with {:ok, conn} <- SQLite.open_readonly(db_path) do
      result = read_module(conn, run_id, name, depth, language)
      Exqlite.Sqlite3.close(conn)
      result
    end
  end

  defp read_module(conn, run_id, name, depth, language) do
    edges_sql =
      "SELECT language, kind, from_unit, to_unit, file, line FROM edges WHERE run_id = ? AND language = ? ORDER BY from_unit, to_unit, kind, file, line"

    with {:ok, lang} <- find_unit(conn, run_id, name, language),
         {:ok, unit} <- unit_facts(conn, run_id, lang, name),
         {:ok, symbols} <- unit_symbols(conn, run_id, lang, name),
         {:ok, rows} <- edge_rows(conn, edges_sql, [run_id, lang]),
         {:ok, unresolved} <- unit_unresolved(conn, run_id, lang, name),
         {:ok, units} <- unit_summaries(conn, run_id) do
      keys = [{lang, name}] |> reach(rows, "both", depth) |> MapSet.delete({lang, name})

      {:ok,
       Map.merge(edge_lists(rows, name), %{
         "unit" => unit,
         "symbols" => symbols,
         "unresolved" => unresolved,
         "neighbors" => keep_units(units, keys)
       })}
    end
  end

  defp edge_lists(rows, name) do
    outgoing = rows |> Enum.filter(&(&1["from_unit"] == name)) |> collapse_edges()
    incoming = rows |> Enum.filter(&(&1["to_unit"] == name)) |> collapse_edges()

    %{
      "outgoing" => Enum.take(outgoing, @edge_cap),
      "outgoing_total" => length(outgoing),
      "incoming" => Enum.take(incoming, @edge_cap),
      "incoming_total" => length(incoming)
    }
  end

  defp find_unit(conn, run_id, name, language) do
    {sql, params} =
      with_language(
        "SELECT language FROM units WHERE run_id = ? AND name = ?",
        [run_id, name],
        language
      )

    case read_rows(conn, sql <> " ORDER BY language", params) do
      {:ok, [[found]]} -> {:ok, found}
      {:ok, []} -> {:error, no_unit(run_id, name, language)}
      {:ok, rows} -> {:error, ss7(run_id, name, Enum.map(rows, &hd/1))}
      {:error, _message} = error -> error
    end
  end

  defp with_language(sql, params, nil), do: {sql, params}
  defp with_language(sql, params, language), do: {sql <> " AND language = ?", params ++ [language]}

  defp unit_facts(conn, run_id, language, name) do
    unit_sql =
      "SELECT kind, group_name, file, line, loc, documented FROM units WHERE run_id = ? AND language = ? AND name = ?"

    attribute_sql =
      "SELECT key, position, value_type, value FROM unit_attributes WHERE run_id = ? AND language = ? AND unit_name = ? ORDER BY key, position"

    params = [run_id, language, name]

    with {:ok, [[kind, group, file, line, loc, documented]]} <- read_rows(conn, unit_sql, params),
         {:ok, attributes} <- read_rows(conn, attribute_sql, params) do
      {:ok,
       %{
         "language" => language,
         "name" => name,
         "kind" => kind,
         "group" => group,
         "file" => file,
         "line" => line,
         "loc" => loc,
         "documented" => documented == 1,
         "attributes" => decode_attributes(attributes)
       }}
    end
  end

  defp decode_attributes(rows) do
    rows
    |> Enum.chunk_by(fn [key | _rest] -> key end)
    |> Map.new(fn [[key | _rest] | _more] = group -> {key, attribute_value(group)} end)
  end

  defp attribute_value([[_key, _position, type, value]]), do: decode_value(type, value)

  defp attribute_value(group),
    do: Enum.map(group, fn [_key, _position, type, value] -> decode_value(type, value) end)

  defp decode_value("string", value), do: value
  defp decode_value("integer", value), do: String.to_integer(value)
  defp decode_value("boolean", value), do: value == "true"
  defp decode_value("null", _value), do: nil
  defp decode_value("json", value), do: Jason.decode!(value)

  defp unit_symbols(conn, run_id, language, name) do
    sql =
      "SELECT name, arity, kind, public, file, line_start, line_end, loc, complexity, documented, specced FROM symbols WHERE run_id = ? AND language = ? AND unit_name = ? ORDER BY name, arity, kind"

    with {:ok, rows} <- read_rows(conn, sql, [run_id, language, name]) do
      {:ok, Enum.map(rows, &symbol_map(language, &1))}
    end
  end

  defp symbol_map(language, [name, arity, kind, public, file, first, last, loc, complexity, documented, specced]) do
    %{
      "language" => language,
      "name" => name,
      "arity" => arity,
      "kind" => kind,
      "public" => public == 1,
      "file" => file,
      "line_start" => first,
      "line_end" => last,
      "loc" => loc,
      "complexity" => complexity,
      "documented" => documented == 1,
      "specced" => flag(specced)
    }
  end

  defp flag(nil), do: nil
  defp flag(value), do: value == 1

  defp unit_unresolved(conn, run_id, language, name) do
    sql =
      "SELECT language, phase, ref, reason, file, line FROM unresolved WHERE run_id = ? AND language = ? ORDER BY phase, ref, file, line"

    with {:ok, rows} <- read_rows(conn, sql, [run_id, language]) do
      matching =
        for [lang, phase, ref, reason, file, line] <- rows,
            ref == name or String.starts_with?(ref, name <> "."),
            do: %{
              "language" => lang,
              "phase" => phase,
              "ref" => ref,
              "reason" => reason,
              "file" => file,
              "line" => line
            }

      {:ok, matching}
    end
  end

  defp edge_rows(conn, sql, params) do
    with {:ok, rows} <- read_rows(conn, sql, params) do
      {:ok,
       Enum.map(rows, fn [language, kind, from, to, file, line] ->
         %{
           "language" => language,
           "kind" => kind,
           "from_unit" => from,
           "to_unit" => to,
           "file" => file,
           "line" => line
         }
       end)}
    end
  end

  defp collapse_edges(rows) do
    rows
    |> Enum.group_by(&{&1["language"], &1["from_unit"], &1["to_unit"], &1["kind"]})
    |> Enum.map(fn {{language, from, to, kind}, refs} ->
      first = Enum.min_by(refs, &{&1["file"], &1["line"] || 0})

      %{
        "language" => language,
        "kind" => kind,
        "from_unit" => from,
        "to_unit" => to,
        "count" => length(refs),
        "file" => first["file"],
        "line" => first["line"]
      }
    end)
    |> Enum.sort_by(&{&1["language"], &1["from_unit"], &1["to_unit"], &1["kind"]})
  end

  defp reach(seeds, edges, direction, depth) do
    steps = Enum.flat_map(edges, &steps(&1, direction))
    seed_set = MapSet.new(seeds)
    grow(seed_set, seed_set, steps, depth)
  end

  defp steps(edge, direction) do
    from = {edge["language"], edge["from_unit"]}
    to = {edge["language"], edge["to_unit"]}

    case direction do
      "out" -> [{from, to}]
      "in" -> [{to, from}]
      "both" -> [{from, to}, {to, from}]
    end
  end

  defp grow(visited, _frontier, _steps, 0), do: visited

  defp grow(visited, frontier, steps, depth) do
    found =
      for {source, target} <- steps,
          MapSet.member?(frontier, source),
          not MapSet.member?(visited, target),
          into: MapSet.new(),
          do: target

    if MapSet.size(found) == 0 do
      visited
    else
      grow(MapSet.union(visited, found), found, steps, depth - 1)
    end
  end

  defp unit_summaries(conn, run_id) do
    with {:ok, rows} <- read_rows(conn, @units_sql, [run_id]) do
      {:ok,
       Enum.map(rows, fn [language, name, kind, group, file, line, loc] ->
         %{
           "language" => language,
           "name" => name,
           "kind" => kind,
           "group" => group,
           "file" => file,
           "line" => line,
           "loc" => loc
         }
       end)}
    end
  end

  defp keep_units(units, keys) do
    Enum.filter(units, &MapSet.member?(keys, {&1["language"], &1["name"]}))
  end

  defp no_unit(run_id, name, nil), do: ~s{Run #{run_id} has no unit named "#{name}".}

  defp no_unit(run_id, name, language),
    do: ~s{Run #{run_id} has no unit named "#{name}" in language "#{language}".}

  defp ss7(run_id, name, languages) do
    ~s{Run #{run_id} has units named "#{name}" in several languages: } <>
      Enum.join(languages, ", ") <> ". Pass --language to choose one."
  end
```

5. Add the tests:

```elixir
  test "module_info returns unit facts, attributes, symbols, collapsed edges and unresolved references" do
    {_dir, db_path} = fresh_db()
    assert Exploration.seed(db_path) == :ok

    assert {:ok, dossier} =
             Reader.module_info(db_path, 1, "Shop.Accounts", %{depth: 1, language: nil})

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

    assert dossier["outgoing"] == [
             %{
               "language" => "elixir",
               "kind" => "remote_call",
               "from_unit" => "Shop.Accounts",
               "to_unit" => "Shop.Billing",
               "count" => 1,
               "file" => "lib/shop/accounts.ex",
               "line" => 7
             }
           ]

    assert dossier["outgoing_total"] == 1
    assert Enum.map(dossier["incoming"], & &1["from_unit"]) == ["Shop.Billing", "Shop.Inventory"]
    assert dossier["incoming_total"] == 2

    assert [unresolved] = dossier["unresolved"]
    assert unresolved["ref"] == "Shop.Accounts.legacy/0"
    assert unresolved["reason"] == "function not found"
    assert unresolved["line"] == 18

    assert Enum.map(dossier["neighbors"], & &1["name"]) == ["Shop.Billing", "Shop.Inventory"]
  end

  test "module_info reconstructs nested attribute JSON" do
    {_dir, db_path} = fresh_db()
    assert Exploration.seed(db_path) == :ok

    assert {:ok, dossier} =
             Reader.module_info(db_path, 1, "Shop.Billing", %{depth: 1, language: nil})

    assert dossier["unit"]["attributes"] == %{
             "meta" => %{"owner" => "core"},
             "tags" => ["a", "b"]
           }
  end

  test "module_info depth adds farther neighbours" do
    {_dir, db_path} = fresh_db()
    assert Exploration.seed(db_path) == :ok

    assert {:ok, one} =
             Reader.module_info(db_path, 1, "Shop.Accounts", %{depth: 1, language: nil})

    assert Enum.map(one["neighbors"], & &1["name"]) == ["Shop.Billing", "Shop.Inventory"]

    assert {:ok, two} =
             Reader.module_info(db_path, 1, "Shop.Accounts", %{depth: 2, language: nil})

    assert Enum.map(two["neighbors"], & &1["name"]) ==
             ["Shop.Billing", "Shop.Inventory", "Shop.Ledger"]
  end

  test "module_info errors for an unknown unit naming it and the run" do
    {_dir, db_path} = fresh_db()
    assert Exploration.seed(db_path) == :ok

    assert Reader.module_info(db_path, 1, "Nope", %{depth: 1, language: nil}) ==
             {:error, ~s{Run 1 has no unit named "Nope".}}
  end

  test "module_info chooses a language and collapses repeated edges" do
    {_dir, db_path} = fresh_db()
    assert Exploration.seed_mixed(db_path) == :ok

    assert Reader.module_info(db_path, 1, "Shop.Accounts", %{depth: 1, language: nil}) ==
             {:error,
              ~s{Run 1 has units named "Shop.Accounts" in several languages: elixir, go. Pass --language to choose one.}}

    assert Reader.module_info(db_path, 1, "Shop.Accounts", %{depth: 1, language: "rust"}) ==
             {:error, ~s{Run 1 has no unit named "Shop.Accounts" in language "rust".}}

    assert {:ok, dossier} =
             Reader.module_info(db_path, 1, "Shop.Accounts", %{depth: 1, language: "go"})

    assert dossier["unit"]["language"] == "go"
    assert dossier["unit"]["file"] == nil

    assert dossier["outgoing"] == [
             %{
               "language" => "go",
               "kind" => "call",
               "from_unit" => "Shop.Accounts",
               "to_unit" => "Shop.Store",
               "count" => 2,
               "file" => "accounts.go",
               "line" => 9
             }
           ]

    assert dossier["incoming"] == []
    assert dossier["incoming_total"] == 0
    assert Enum.map(dossier["neighbors"], & &1["name"]) == ["Shop.Store"]
  end
```

**Red check:** `mix test test/gamio/store/sqlite/reader_test.exs` after adding the tests and before adding `Reader.module_info/4` fails with `UndefinedFunctionError` for `Reader.module_info/4`.
**Validate:** `mix test test/gamio/store/sqlite/reader_test.exs && mix credo --strict`
**Expect:** exit 0, `19 tests, 0 failures`; Credo's last line reads `found no issues.`
**If it fails:** compare the helpers with the code above. A `"behaviours" => "GenServer"` mismatch means step 1's writer clause is missing. A collapsed edge whose `line` is 3 means `Enum.min_by/2` sorted by line before file.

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
   1. `Options.validate(opts, "module", ["depth", "language", "run", "db"])`.
   2. `Read.one_arg(args, "module", "the unit name")` gives the unit name.
   3. `Read.bounded_positive(opts, "depth", 1, 3)` gives the depth.
   4. Build the context, resolve the run, and call
      `adapters[:store].module_info(ctx, run["id"], name, %{depth: depth, language: opts["language"]})`.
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

  test "returns unit facts, attributes, symbols, collapsed edges and unresolved references" do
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
    assert outgoing["to_unit"] == "Shop.Billing"
    assert outgoing["count"] == 1
    assert data["outgoing_total"] == 1
    assert data["incoming_total"] == 2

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

  test "--language chooses between units that share a name" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "facts.db")
    :ok = Exploration.seed_mixed(db)

    assert call(db, dir, ["Shop.Accounts"]) ==
             {:error,
              ~s{Run 1 has units named "Shop.Accounts" in several languages: elixir, go. Pass --language to choose one.}}

    assert {:ok, %{data: data}} = call(db, dir, ["Shop.Accounts"], %{"language" => "go"})
    assert data["unit"]["language"] == "go"
    assert [%{"to_unit" => "Shop.Store", "count" => 2}] = data["outgoing"]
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

    assert call(db, dir, ["Shop.Accounts"], %{"run" => "1", "format" => "json"}) ==
             {:error,
              ~s{Unknown option --format for command "module". Valid options: db, depth, language, run.}}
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
      {"language": "elixir", "kind": "import", "from_unit": "Shop.Billing", "to_unit": "Shop.Accounts", "count": 1, "file": "lib/shop/billing.ex", "line": 1},
      {"language": "elixir", "kind": "remote_call", "from_unit": "Shop.Inventory", "to_unit": "Shop.Accounts", "count": 1, "file": "lib/shop/inventory.ex", "line": 5}
    ],
    "incoming_total": 2,
    "outgoing": [
      {"language": "elixir", "kind": "remote_call", "from_unit": "Shop.Accounts", "to_unit": "Shop.Billing", "count": 1, "file": "lib/shop/accounts.ex", "line": 7}
    ],
    "outgoing_total": 1,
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

**Red check:** `mix test test/gamio/commands/module_test.exs` after writing the tests and the golden file and before creating the command module fails with `Unknown command: "module"` in the left side of the assertions.
**Validate:** `mix test test/gamio/commands/module_test.exs && mix compile --warnings-as-errors && mix format --check-formatted && mix test && mix credo --strict`
**Expect:** exit 0; the module test file reports `9 tests, 0 failures`; the full suite reports `0 failures`; Credo's last line reads `found no issues.`
**If it fails:** check symbol order (`name`, `arity`, `kind`), incoming edge order (`from_unit`), the totals, and that `unresolved` matches only refs equal to the unit name or prefixed by `name <> "."`.

### Step 17 — Value-less command-line flags

**Covers:** AC9, AC11

**Files:**
- edit `lib/gamio/interface/cli.ex` — `@flags`, `assign/4`, `take_value/4`
- edit `test/gamio/interface/cli_test.exs` — two new tests

**Do:**
1. Append these two tests before the final `end` of
   `test/gamio/interface/cli_test.exs`:

```elixir
  test "parse/2 reads a value-less flag as true without taking the next element" do
    assert CLI.parse("graph", ["--mermaid", "--depth", "2"]) ==
             {:ok, [], %{"mermaid" => "true", "depth" => "2"}}

    assert CLI.parse("module", ["--mermaid", "Shop.Accounts"]) ==
             {:ok, ["Shop.Accounts"], %{"mermaid" => "true"}}
  end

  test "parse/2 rejects a value given to a value-less flag" do
    assert CLI.parse("graph", ["--mermaid=x"]) == {:error, "Option --mermaid takes no value."}
  end
```

2. In `lib/gamio/interface/cli.ex`:
   1. Under the aliases add
      `@flags ["help", "mermaid"]`
      with the comment line `# Options that never take a value: present means "true".` above it.
   2. Replace `assign/4` and `take_value/4` with exactly:

```elixir
  defp assign(element, rest, args, opts) do
    [head, value] = String.split(element, "=", parts: 2)
    name = String.replace_prefix(head, "--", "")

    cond do
      not valid_name?(name) -> {:error, o7(element)}
      name in @flags -> {:error, o8(name)}
      true -> walk(rest, args, Map.put(opts, name, value))
    end
  end

  defp take_value(element, rest, args, opts) do
    name = String.replace_prefix(element, "--", "")

    cond do
      not valid_name?(name) -> {:error, o7(element)}
      name in @flags -> walk(rest, args, Map.put(opts, name, "true"))
      true -> next_value(name, rest, args, opts)
    end
  end
```

   3. Add the message helper after `o7/1`:
      `defp o8(name), do: "Option --#{name} takes no value."`

**Red check:** `mix test test/gamio/interface/cli_test.exs` after adding the tests and before editing the CLI fails the two new tests (`--mermaid` takes `--depth` as its value).
**Validate:** `mix test test/gamio/interface/cli_test.exs && mix credo --strict`
**Expect:** exit 0, `12 tests, 0 failures`; Credo's last line reads `found no issues.`
**If it fails:** `@flags` must be checked before `next_value/4`; a `"mermaid" => "--depth"` option means the flag branch is missing.

### Step 18 — Mermaid renderer

**Covers:** AC9

**Files:**
- create `lib/gamio/render/mermaid.ex`
- create `test/gamio/render/mermaid_test.exs`

**Do:**
1. Write the test file first, exactly as below.
2. Create `lib/gamio/render/mermaid.ex` with exactly this code. It draws one
   arrow per collapsed edge (`graph/3` already collapsed them):

```elixir
defmodule Gamio.Render.Mermaid do
  @moduledoc """
  Renders graph data (`nodes` and collapsed `edges`) as Mermaid flowchart
  text. Pure: it reads only its argument.
  """

  @doc """
  Returns the Mermaid text: a `flowchart LR` header, one node line per node
  sorted by language and name (ids `n0`, `n1`, ...), then one arrow per edge
  labelled with its kind, sorted by language, from, to and kind.
  """
  @spec graph(map()) :: String.t()
  def graph(%{"nodes" => nodes, "edges" => edges}) do
    sorted = Enum.sort_by(nodes, &{&1["language"], &1["name"]})

    ids =
      sorted
      |> Enum.with_index()
      |> Map.new(fn {node, index} -> {{node["language"], node["name"]}, "n#{index}"} end)

    node_lines =
      Enum.map(sorted, fn node ->
        id = Map.fetch!(ids, {node["language"], node["name"]})
        "  " <> id <> "[\"" <> escape(node["name"]) <> "\"]"
      end)

    edge_lines =
      edges
      |> Enum.sort_by(&{&1["language"], &1["from_unit"], &1["to_unit"], &1["kind"]})
      |> Enum.map(fn edge ->
        from = Map.fetch!(ids, {edge["language"], edge["from_unit"]})
        to = Map.fetch!(ids, {edge["language"], edge["to_unit"]})
        "  #{from} -->|#{escape(edge["kind"])}| #{to}"
      end)

    Enum.join(["flowchart LR" | node_lines ++ edge_lines], "\n")
  end

  defp escape(text), do: String.replace(text, ["\"", "|"], "'")
end
```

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
          "count" => 1,
          "file" => "lib/shop/billing.ex",
          "line" => 1
        },
        %{
          "language" => "elixir",
          "kind" => "remote_call",
          "from_unit" => "Shop.Accounts",
          "to_unit" => "Shop.Billing",
          "count" => 3,
          "file" => "lib/shop/accounts.ex",
          "line" => 7
        }
      ]
    }

    assert Mermaid.graph(data) ==
             Enum.join(
               [
                 "flowchart LR",
                 ~s{  n0["Shop.Accounts"]},
                 ~s{  n1["Shop.Billing"]},
                 "  n0 -->|remote_call| n1",
                 "  n1 -->|import| n0"
               ],
               "\n"
             )
  end

  test "graph/1 returns just the header for an empty graph" do
    assert Mermaid.graph(%{"nodes" => [], "edges" => []}) == "flowchart LR"
  end

  test "graph/1 replaces double quotes and pipes in labels" do
    data = %{
      "nodes" => [%{"language" => "elixir", "name" => ~s{A"B|C}}],
      "edges" => []
    }

    assert Mermaid.graph(data) == ~s{flowchart LR\n  n0["A'B'C"]}
  end
end
```

**Red check:** `mix test test/gamio/render/mermaid_test.exs` after writing the test and before writing the module fails with `module Gamio.Render.Mermaid is not available`.
**Validate:** `mix test test/gamio/render/mermaid_test.exs && mix credo --strict`
**Expect:** exit 0, `3 tests, 0 failures`; Credo's last line reads `found no issues.`
**If it fails:** node ids start at `n0`; the header line has no indentation and node and edge lines start with two spaces.

### Step 19 — Graph read

**Covers:** AC9, AC11

**Files:**
- edit `lib/gamio/ports/fact_store.ex` — add the `graph/3` callback
- edit `lib/gamio/store/sqlite.ex` — implement `graph/3` with `@impl true`
- edit `lib/gamio/store/sqlite/reader.ex` — add `graph/3` and its private helpers
- edit `test/gamio/store/sqlite/reader_test.exs` — add the new tests

**Do:**
1. Append the tests below to `test/gamio/store/sqlite/reader_test.exs`.
2. In `lib/gamio/ports/fact_store.ex`, add:

```elixir
  @callback graph(Gamio.Context.t(), pos_integer(), map()) ::
              {:ok, map()} | {:error, String.t()}
```

3. In `lib/gamio/store/sqlite.ex`, implement `graph/3` with `@impl true`,
   the same `@spec` as the callback and delegation to
   `Reader.graph(ctx.db_path, run_id, opts)`.
4. In `lib/gamio/store/sqlite/reader.ex`, add exactly this code. `opts` is
   a map with the atom keys `scope` (`:all`, `{:unit, name}` or
   `{:group, name}`), `direction` (`"out"`, `"in"` or `"both"`), `depth`
   (1..5), `edge_kinds` (a sorted list of names or `nil` for every declared
   kind), `language` (a string or `nil`) and `limit` (1..5000). It reuses
   the helpers added in step 15.

```elixir
  @doc """
  Reads part of the run's dependency graph: unit summaries as nodes and
  collapsed edges (one per language, from, to and kind, with `count` and the
  first reference's `file` and `line`) whose two ends are both nodes.

  At most `limit` edges are returned in (language, from, to, kind) order;
  `total` counts them all and `truncated` says whether some were left out.
  """
  @spec graph(String.t(), pos_integer(), map()) :: {:ok, map()} | {:error, String.t()}
  def graph(db_path, run_id, opts) do
    with {:ok, conn} <- SQLite.open_readonly(db_path) do
      result = read_graph(conn, run_id, opts)
      Exqlite.Sqlite3.close(conn)
      result
    end
  end

  defp read_graph(conn, run_id, opts) do
    with {:ok, kinds} <- allowed_kinds(conn, run_id, opts.edge_kinds),
         {:ok, units} <- unit_summaries(conn, run_id),
         {:ok, rows} <- kind_edges(conn, run_id, kinds),
         {:ok, keys} <- node_keys(conn, run_id, opts, units, rows) do
      edges = rows |> Enum.filter(&both_in?(&1, keys)) |> collapse_edges()

      {:ok,
       %{
         "nodes" => keep_units(units, keys),
         "edges" => Enum.take(edges, opts.limit),
         "total" => length(edges),
         "truncated" => length(edges) > opts.limit
       }}
    end
  end

  defp both_in?(edge, keys) do
    MapSet.member?(keys, {edge["language"], edge["from_unit"]}) and
      MapSet.member?(keys, {edge["language"], edge["to_unit"]})
  end

  defp allowed_kinds(conn, run_id, requested) do
    sql = "SELECT DISTINCT name FROM edge_kinds WHERE run_id = ? ORDER BY name"

    with {:ok, rows} <- read_rows(conn, sql, [run_id]) do
      check_kinds(run_id, Enum.map(rows, &hd/1), requested)
    end
  end

  defp check_kinds(_run_id, declared, nil), do: {:ok, declared}

  defp check_kinds(run_id, declared, requested) do
    case Enum.find(requested, &(&1 not in declared)) do
      nil -> {:ok, requested}
      unknown when declared == [] -> {:error, ss10(unknown, run_id)}
      unknown -> {:error, ss9(unknown, run_id, declared)}
    end
  end

  defp kind_edges(_conn, _run_id, []), do: {:ok, []}

  defp kind_edges(conn, run_id, kinds) do
    marks = Enum.map_join(kinds, ", ", fn _kind -> "?" end)

    sql =
      "SELECT language, kind, from_unit, to_unit, file, line FROM edges WHERE run_id = ? AND kind IN (" <>
        marks <> ") ORDER BY language, from_unit, to_unit, kind, file, line"

    edge_rows(conn, sql, [run_id | kinds])
  end

  defp node_keys(_conn, _run_id, %{scope: :all, language: nil}, units, _rows) do
    {:ok, MapSet.new(units, &{&1["language"], &1["name"]})}
  end

  defp node_keys(_conn, _run_id, %{scope: :all, language: language}, units, _rows) do
    keys = for unit <- units, unit["language"] == language, into: MapSet.new(), do: {language, unit["name"]}
    {:ok, keys}
  end

  defp node_keys(conn, run_id, %{scope: {:unit, name}} = opts, _units, rows) do
    with {:ok, language} <- find_unit(conn, run_id, name, opts.language) do
      {:ok, reach([{language, name}], rows, opts.direction, opts.depth)}
    end
  end

  defp node_keys(conn, run_id, %{scope: {:group, name}} = opts, _units, rows) do
    with {:ok, seeds} <- group_seeds(conn, run_id, name, opts.language) do
      {:ok, reach(seeds, rows, opts.direction, opts.depth)}
    end
  end

  defp group_seeds(conn, run_id, name, language) do
    {group_sql, group_params} =
      with_language("SELECT language FROM groups WHERE run_id = ? AND name = ?", [run_id, name], language)

    {unit_sql, unit_params} =
      with_language(
        "SELECT language, name FROM units WHERE run_id = ? AND group_name = ?",
        [run_id, name],
        language
      )

    case read_rows(conn, group_sql, group_params) do
      {:ok, []} -> {:error, no_group(run_id, name, language)}
      {:ok, _groups} -> unit_keys(conn, unit_sql, unit_params)
      {:error, _message} = error -> error
    end
  end

  defp unit_keys(conn, sql, params) do
    with {:ok, rows} <- read_rows(conn, sql, params) do
      {:ok, Enum.map(rows, fn [language, name] -> {language, name} end)}
    end
  end

  defp no_group(run_id, name, nil), do: ~s{Run #{run_id} has no group named "#{name}".}

  defp no_group(run_id, name, language),
    do: ~s{Run #{run_id} has no group named "#{name}" in language "#{language}".}

  defp ss9(kind, run_id, declared) do
    ~s{Unknown edge kind "#{kind}" for run #{run_id}. Valid edge kinds: } <>
      Enum.join(declared, ", ") <> "."
  end

  defp ss10(kind, run_id),
    do: ~s{Unknown edge kind "#{kind}" for run #{run_id}. The run declares no edge kinds.}
```

5. Add the tests:

```elixir
  defp graph_opts(overrides) do
    Map.merge(
      %{scope: :all, direction: "both", depth: 1, edge_kinds: nil, language: nil, limit: 500},
      overrides
    )
  end

  test "graph returns all units and collapsed edges sorted for scope all" do
    {_dir, db_path} = fresh_db()
    assert Exploration.seed(db_path) == :ok

    assert {:ok, graph} = Reader.graph(db_path, 1, graph_opts(%{}))

    assert Enum.map(graph["nodes"], & &1["name"]) ==
             ["Shop.Accounts", "Shop.Billing", "Shop.Inventory", "Shop.Ledger"]

    assert length(graph["edges"]) == 5
    assert graph["total"] == 5
    assert graph["truncated"] == false

    assert hd(graph["edges"]) == %{
             "language" => "elixir",
             "kind" => "remote_call",
             "from_unit" => "Shop.Accounts",
             "to_unit" => "Shop.Billing",
             "count" => 1,
             "file" => "lib/shop/accounts.ex",
             "line" => 7
           }
  end

  test "graph scopes to a unit with direction and depth" do
    {_dir, db_path} = fresh_db()
    assert Exploration.seed(db_path) == :ok

    opts = graph_opts(%{scope: {:unit, "Shop.Inventory"}, direction: "out"})
    assert {:ok, graph} = Reader.graph(db_path, 1, opts)

    assert Enum.map(graph["nodes"], & &1["name"]) ==
             ["Shop.Accounts", "Shop.Inventory", "Shop.Ledger"]

    assert Enum.map(graph["edges"], &{&1["from_unit"], &1["to_unit"]}) ==
             [{"Shop.Inventory", "Shop.Accounts"}, {"Shop.Inventory", "Shop.Ledger"}]

    assert {:ok, deep} = Reader.graph(db_path, 1, %{opts | depth: 2})
    assert length(deep["nodes"]) == 4
    assert length(deep["edges"]) == 5

    assert {:ok, inc} = Reader.graph(db_path, 1, %{opts | direction: "in"})
    assert Enum.map(inc["nodes"], & &1["name"]) == ["Shop.Billing", "Shop.Inventory"]
    assert length(inc["edges"]) == 1
  end

  test "graph scopes to a group and filters edge kinds" do
    {_dir, db_path} = fresh_db()
    assert Exploration.seed(db_path) == :ok

    assert {:ok, graph} = Reader.graph(db_path, 1, graph_opts(%{scope: {:group, "shop"}}))
    assert length(graph["nodes"]) == 4
    assert length(graph["edges"]) == 5

    assert {:ok, %{"nodes" => [], "edges" => [], "total" => 0}} =
             Reader.graph(db_path, 1, graph_opts(%{scope: {:group, "dep"}}))

    assert {:ok, filtered} = Reader.graph(db_path, 1, graph_opts(%{edge_kinds: ["import"]}))
    assert length(filtered["nodes"]) == 4
    assert [edge] = filtered["edges"]
    assert edge["kind"] == "import"
  end

  test "graph errors name unknown units, groups and edge kinds" do
    {_dir, db_path} = fresh_db()
    assert Exploration.seed(db_path) == :ok

    assert Reader.graph(db_path, 1, graph_opts(%{scope: {:unit, "Nope"}})) ==
             {:error, ~s{Run 1 has no unit named "Nope".}}

    assert Reader.graph(db_path, 1, graph_opts(%{scope: {:group, "nope"}})) ==
             {:error, ~s{Run 1 has no group named "nope".}}

    assert Reader.graph(db_path, 1, graph_opts(%{scope: {:group, "shop"}, language: "go"})) ==
             {:error, ~s{Run 1 has no group named "shop" in language "go".}}

    assert Reader.graph(db_path, 1, graph_opts(%{edge_kinds: ["nope"]})) ==
             {:error, ~s{Unknown edge kind "nope" for run 1. Valid edge kinds: import, remote_call.}}
  end

  test "graph handles a run without edge kinds" do
    {_dir, db_path} = fresh_db()
    assert Exploration.seed_minimal(db_path) == :ok

    assert {:ok, %{"nodes" => [%{"name" => "Solo.Mod"}], "edges" => []}} =
             Reader.graph(db_path, 1, graph_opts(%{}))

    assert Reader.graph(db_path, 1, graph_opts(%{edge_kinds: ["import"]})) ==
             {:error, ~s{Unknown edge kind "import" for run 1. The run declares no edge kinds.}}
  end

  test "graph collapses repeated edges, caps them with a limit and filters by language" do
    {_dir, db_path} = fresh_db()
    assert Exploration.seed_mixed(db_path) == :ok

    assert {:ok, graph} = Reader.graph(db_path, 1, graph_opts(%{}))
    assert length(graph["nodes"]) == 6
    assert graph["total"] == 6
    assert graph["truncated"] == false

    assert List.last(graph["edges"]) == %{
             "language" => "go",
             "kind" => "call",
             "from_unit" => "Shop.Accounts",
             "to_unit" => "Shop.Store",
             "count" => 2,
             "file" => "accounts.go",
             "line" => 9
           }

    assert {:ok, capped} = Reader.graph(db_path, 1, graph_opts(%{limit: 2}))
    assert length(capped["edges"]) == 2
    assert capped["total"] == 6
    assert capped["truncated"] == true

    assert {:ok, go} = Reader.graph(db_path, 1, graph_opts(%{language: "go"}))
    assert Enum.map(go["nodes"], & &1["name"]) == ["Shop.Accounts", "Shop.Store"]
    assert length(go["edges"]) == 1

    assert Reader.graph(db_path, 1, graph_opts(%{scope: {:unit, "Shop.Accounts"}})) ==
             {:error,
              ~s{Run 1 has units named "Shop.Accounts" in several languages: elixir, go. Pass --language to choose one.}}

    assert {:ok, scoped} =
             Reader.graph(db_path, 1, graph_opts(%{scope: {:unit, "Shop.Accounts"}, language: "go"}))

    assert Enum.map(scoped["nodes"], & &1["name"]) == ["Shop.Accounts", "Shop.Store"]
  end
```

**Red check:** `mix test test/gamio/store/sqlite/reader_test.exs` after adding the tests and before adding `Reader.graph/3` fails with `UndefinedFunctionError` for `Reader.graph/3`.
**Validate:** `mix test test/gamio/store/sqlite/reader_test.exs && mix credo --strict`
**Expect:** exit 0, `25 tests, 0 failures`; Credo's last line reads `found no issues.`
**If it fails:** scope all includes isolated units; a scoped search keeps its starting unit among the nodes; check that `kind_edges/3` binds `[run_id | kinds]` in that order.

### Step 20 — Graph command

**Covers:** AC9, AC6, AC11, AC12, AC13

**Files:**
- create `lib/gamio/commands/graph.ex`
- edit `lib/gamio/api.ex` — add the `Graph` alias and the `"graph"` clause
- create `test/gamio/commands/graph_test.exs`
- create `test/golden/graph.json`

**Do:**
1. Write the test file and the golden file first, exactly as below.
2. Create `lib/gamio/commands/graph.ex` with `@moduledoc` and
   `@spec run([String.t()], map(), keyword()) :: {:ok, map()} | {:error, String.t()}`.
   Implement `run/3`:
   1. `Options.validate(opts, "graph", ["scope", "direction", "depth", "edge-kinds", "language", "limit", "mermaid", "run", "db"])`
      and `Read.no_args(args, "graph")`. Option keys are written with
      hyphens because the command line keeps `--edge-kinds` as
      `"edge-kinds"`.
   2. Parse `opts["scope"]` (default `"all"`): `"all"` gives
      `{:ok, :all}`; `"unit:" <> name` with a non-empty name gives
      `{:ok, {:unit, name}}`; `"group:" <> name` with a non-empty name gives
      `{:ok, {:group, name}}`; anything else returns SGR1.
   3. Parse `opts["direction"]` (default `"both"`): `"out"`, `"in"` or
      `"both"` pass; anything else returns SGR2.
   4. `Read.bounded_positive(opts, "depth", 1, 5)` gives depth;
      `Read.bounded_positive(opts, "limit", 500, 5000)` gives limit.
   5. Parse `opts["edge-kinds"]`: absent gives `{:ok, nil}`; present splits
      the string on `","` (`String.split(value, ",")`), trims each item
      (`String.trim/1`), returns SGR4 when any item is empty, otherwise
      returns the unique sorted item list.
   6. `mermaid? = Map.has_key?(opts, "mermaid")`. The command line sets the
      value-less flag `--mermaid` to `"true"`.
   7. Build the context, resolve the run, and call
      `adapters[:store].graph(ctx, run["id"], %{scope: scope, direction: direction, depth: depth, edge_kinds: edge_kinds, language: opts["language"], limit: limit})`
      to get `graph`, a map with `"nodes"`, `"edges"`, `"total"` and
      `"truncated"`.
   8. `data = Map.put(graph, "run_id", run["id"])`; when `mermaid?` is
      true, add `"mermaid" => Gamio.Render.Mermaid.graph(graph)`.
   9. Return `{:ok, %{data: data, warnings: []}}`.
3. In `lib/gamio/api.ex`, add `Graph` to the command alias list and the
   matching clause calling `Graph.run(args, opts, @adapters)` with the same
   `"cwd"` check as the `"runs"` clause.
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

  test "scope all returns every unit as nodes and every collapsed edge sorted" do
    {dir, db} = seed()
    assert {:ok, %{data: data, warnings: []}} = call(db, dir, %{"run" => "1"})

    assert data["run_id"] == 1

    assert Enum.map(data["nodes"], & &1["name"]) ==
             ["Shop.Accounts", "Shop.Billing", "Shop.Inventory", "Shop.Ledger"]

    assert length(data["edges"]) == 5
    assert data["total"] == 5
    assert data["truncated"] == false
    first = hd(data["edges"])
    assert first["from_unit"] == "Shop.Accounts"
    assert first["to_unit"] == "Shop.Billing"
    assert first["kind"] == "remote_call"
    assert first["count"] == 1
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

    incoming = Map.put(opts, "direction", "in")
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
             call(db, dir, %{"run" => "1", "edge-kinds" => "import"})

    assert length(filtered["nodes"]) == 4
    assert [edge] = filtered["edges"]
    assert edge["kind"] == "import"
  end

  test "--mermaid keeps nodes and edges and adds the text" do
    {dir, db} = seed()
    assert {:ok, %{data: data}} = call(db, dir, %{"run" => "1", "mermaid" => "true"})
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

  test "--limit caps collapsed edges and --language chooses between units that share a name" do
    dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(dir) end)
    db = Path.join(dir, "facts.db")
    :ok = Exploration.seed_mixed(db)

    assert {:ok, %{data: capped}} = call(db, dir, %{"limit" => "2"})
    assert length(capped["edges"]) == 2
    assert capped["total"] == 6
    assert capped["truncated"] == true

    assert call(db, dir, %{"scope" => "unit:Shop.Accounts"}) ==
             {:error,
              ~s{Run 1 has units named "Shop.Accounts" in several languages: elixir, go. Pass --language to choose one.}}

    assert {:ok, %{data: go}} =
             call(db, dir, %{"scope" => "unit:Shop.Accounts", "language" => "go"})

    assert Enum.map(go["nodes"], & &1["name"]) == ["Shop.Accounts", "Shop.Store"]
    assert [%{"count" => 2, "file" => "accounts.go", "line" => 9}] = go["edges"]
  end

  test "rejects bad scope, direction, depth, limit, edge-kinds, options and arguments" do
    {dir, db} = seed()
    base = %{"run" => "1"}

    assert call(db, dir, Map.put(base, "scope", "nope")) ==
             {:error, ~s{Invalid scope "nope"; expected all, unit:NAME or group:NAME.}}

    assert call(db, dir, Map.put(base, "direction", "sideways")) ==
             {:error, "Option --direction expects out, in or both."}

    assert call(db, dir, Map.put(base, "depth", "6")) ==
             {:error, "Option --depth needs a positive integer no larger than 5."}

    assert call(db, dir, Map.put(base, "limit", "5001")) ==
             {:error, "Option --limit needs a positive integer no larger than 5000."}

    assert call(db, dir, Map.put(base, "edge-kinds", "import,,remote_call")) ==
             {:error, "Option --edge-kinds needs a comma-separated list of edge kinds."}

    assert call(db, dir, Map.put(base, "format", "mermaid")) ==
             {:error,
              ~s{Unknown option --format for command "graph". Valid options: db, depth, direction, edge-kinds, language, limit, mermaid, run, scope.}}

    assert call(db, dir, Map.put(base, "scope", "unit:Nope")) ==
             {:error, ~s{Run 1 has no unit named "Nope".}}

    assert call(db, dir, Map.put(base, "scope", "group:nope")) ==
             {:error, ~s{Run 1 has no group named "nope".}}

    assert call(db, dir, Map.put(base, "edge-kinds", "nope")) ==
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

    assert {:ok, %{data: newest}} = call(db, dir)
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

    assert call(empty, dir) ==
             {:error, "No runs in the store at #{empty}. Run gamio collect first."}
  end

  test "graph matches the golden file and the --mermaid flag works from the command line" do
    {_dir, db} = seed()
    {json, status} = CLI.run(["graph", "--scope", "all", "--db", db, "--run", "1"])
    assert status == 0
    assert Jason.decode!(json) == Exploration.golden("graph")

    {mermaid_json, 0} = CLI.run(["graph", "--mermaid", "--db", db, "--run", "1"])
    assert Jason.decode!(mermaid_json)["data"]["mermaid"] =~ "flowchart LR"
  end

  test "graph leaves the store unchanged" do
    {dir, db} = seed()
    before = snapshot(db, dir)
    assert {:ok, _result} = call(db, dir, %{"run" => "1", "mermaid" => "true"})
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
      {"language": "elixir", "name": "Shop.Accounts", "kind": "module", "group": "shop", "file": "lib/shop/accounts.ex", "line": 1, "loc": 20},
      {"language": "elixir", "name": "Shop.Billing", "kind": "module", "group": "shop", "file": "lib/shop/billing.ex", "line": 1, "loc": 15},
      {"language": "elixir", "name": "Shop.Inventory", "kind": "module", "group": "shop", "file": "lib/shop/inventory.ex", "line": 1, "loc": 12},
      {"language": "elixir", "name": "Shop.Ledger", "kind": "module", "group": "shop", "file": "lib/shop/ledger.ex", "line": 1, "loc": 10}
    ],
    "edges": [
      {"language": "elixir", "kind": "remote_call", "from_unit": "Shop.Accounts", "to_unit": "Shop.Billing", "count": 1, "file": "lib/shop/accounts.ex", "line": 7},
      {"language": "elixir", "kind": "import", "from_unit": "Shop.Billing", "to_unit": "Shop.Accounts", "count": 1, "file": "lib/shop/billing.ex", "line": 1},
      {"language": "elixir", "kind": "remote_call", "from_unit": "Shop.Billing", "to_unit": "Shop.Inventory", "count": 1, "file": "lib/shop/billing.ex", "line": 6},
      {"language": "elixir", "kind": "remote_call", "from_unit": "Shop.Inventory", "to_unit": "Shop.Accounts", "count": 1, "file": "lib/shop/inventory.ex", "line": 5},
      {"language": "elixir", "kind": "remote_call", "from_unit": "Shop.Inventory", "to_unit": "Shop.Ledger", "count": 1, "file": "lib/shop/inventory.ex", "line": 7}
    ],
    "total": 5,
    "truncated": false
  }
}
```

**Red check:** `mix test test/gamio/commands/graph_test.exs` after writing the tests and the golden file and before creating the command module fails with `Unknown command: "graph"` in the left side of the assertions.
**Validate:** `mix test test/gamio/commands/graph_test.exs && mix compile --warnings-as-errors && mix format --check-formatted && mix test && mix credo --strict`
**Expect:** exit 0; the graph test file reports `9 tests, 0 failures`; the full suite reports `0 failures`; Credo's last line reads `found no issues.`
**If it fails:** `edge-kinds` absent is `nil` (all kinds) and an explicit list is sorted unique; the Mermaid key is added only when `"mermaid"` is a key of the options; an option named `edge_kinds` with an underscore is unreachable from the command line.

### Step 21 — `gamio help`

**Covers:** AC14, AC11

**Files:**
- edit `lib/gamio/api.ex` — `commands/0`, the `"help"` clause, the missing and unknown command messages, the `@moduledoc`
- edit `lib/gamio/interface/cli.ex` — `run/1` turns any `--help` into `help`
- edit `test/gamio/api_test.exs` — two messages and one new test
- edit `test/gamio/interface/cli_test.exs` — three messages and one new test
- edit `test/golden/cli_unknown_command.json` — the new unknown-command message
- create `test/golden/help.json`

**Do:**
1. Edit the tests and golden files first:
   1. In `test/gamio/api_test.exs` and `test/gamio/interface/cli_test.exs`,
      replace every `~s(Unknown command: "__no_such_command__".)` with
      `~s(Unknown command: "__no_such_command__". Run gamio help to list the commands.)`
      and every `"Missing command."` with
      `"Missing command. Run gamio help to list the commands."`.
   2. Replace the whole content of `test/golden/cli_unknown_command.json`
      with:

```json
{
  "ok": false,
  "error": "Unknown command: \"__no_such_command__\". Run gamio help to list the commands."
}
```

   3. Append this test to `test/gamio/api_test.exs`:

```elixir
  test "help lists every command sorted by name" do
    assert {:ok, %{data: %{"commands" => commands}, warnings: []}} = API.run("help", [], %{})

    assert Enum.map(commands, & &1["name"]) ==
             ["collect", "describe", "find", "graph", "help", "ingest", "module", "query", "runs"]

    assert commands == API.commands()
  end
```

   4. Append this test to `test/gamio/interface/cli_test.exs`:

```elixir
  test "help, --help and a command with --help print the help golden with status 0" do
    golden = "test/golden/help.json" |> File.read!() |> Jason.decode!()

    for argv <- [["help"], ["--help"], ["runs", "--help"], ["query", "SELECT 1", "--help"]] do
      {json, status} = CLI.run(argv)
      assert status == 0
      assert Jason.decode!(json) == golden
    end
  end
```

   5. Create `test/golden/help.json` with exactly this content:

```json
{
  "ok": true,
  "data": {
    "commands": [
      {
        "name": "collect",
        "summary": "Run the language extractors on a clean git repository and store one run.",
        "usage": "gamio collect [--root PATH] [--language LANG] [--phases LIST] [--include-deps true|false] [--db PATH]",
        "options": [
          {"name": "db", "value": "PATH", "default": "<cwd>/.gamio/facts.db", "description": "The store file."},
          {"name": "include-deps", "value": "true|false", "default": "false", "description": "Also record the facts of dependencies (elixir only)."},
          {"name": "language", "value": "LANG", "default": null, "description": "Collect only this language; default: every language detected under the root."},
          {"name": "phases", "value": "LIST", "default": "source,beam,groups", "description": "Comma-separated extractor phases (elixir only)."},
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

2. In `lib/gamio/api.ex`:
   1. Replace the `@moduledoc` sentence that names the registered commands
      with `All commands are registered: collect, describe, find, graph, help, ingest, module, query and runs; commands/0 lists them for gamio help.`
   2. Change the `run(nil, _args, _opts)` clause to return
      `{:error, "Missing command. Run gamio help to list the commands."}`.
   3. Add this clause directly before the final catch-all clause:

```elixir
  def run("help", _args, _opts), do: {:ok, %{data: %{"commands" => commands()}, warnings: []}}
```

   4. Change the final catch-all clause to:

```elixir
  def run(command, _args, _opts) do
    {:error, "Unknown command: #{inspect(command)}. Run gamio help to list the commands."}
  end
```

   5. Add `commands/0` and its helpers exactly as below, after the last
      `run/3` clause. The option lists must stay equal to each command's
      `Options.validate/3` allowed list.

```elixir
  @doc """
  Lists every command with its summary, usage and options, sorted by name.
  `gamio help` prints this list; `test/golden/help.json` protects it.
  """
  @spec commands() :: [map()]
  def commands do
    [
      command(
        "collect",
        "Run the language extractors on a clean git repository and store one run.",
        "gamio collect [--root PATH] [--language LANG] [--phases LIST] [--include-deps true|false] [--db PATH]",
        [db_option(), option("include-deps", "true|false", "false", "Also record the facts of dependencies (elixir only)."), option("language", "LANG", nil, "Collect only this language; default: every language detected under the root."), option("phases", "LIST", "source,beam,groups", "Comma-separated extractor phases (elixir only)."), option("root", "PATH", "<cwd>", "The project root to collect.")]
      ),
      command(
        "describe",
        "Describe the store tables and columns, the run's edge kinds and the analyses for its languages.",
        "gamio describe [--topic TOPIC] [--run ID] [--db PATH]",
        [db_option(), run_option(), option("topic", "TOPIC", nil, "One of tables, edge_kinds, analyses or table:NAME; default: everything.")]
      ),
      command(
        "find",
        "Find units, symbols, edges or groups of one run with a structured filter, without SQL.",
        "gamio find --entity NAME [--where JSON] [--fields JSON] [--order JSON] [--limit N] [--cursor N] [--run ID] [--db PATH]",
        [option("cursor", "N", "0", "Offset of the first row; pass the next value of the previous answer."), db_option(), option("entity", "NAME", nil, "Required: edges, groups, symbols or units."), option("fields", "JSON", nil, "JSON array of field names; default: every field of the entity."), option("limit", "N", "100", "Rows per page, 1 to 1000."), option("order", "JSON", nil, "JSON array like [\"field\", \"field desc\"]; default: the entity's natural order."), run_option(), option("where", "JSON", nil, "JSON object mapping a field to a value, or to {\"op\": value} with op eq, ne, lt, lte, gt, gte, like or in.")]
      ),
      command(
        "graph",
        "Part of the run's dependency graph as unit nodes and collapsed edges, optionally with Mermaid text.",
        "gamio graph [--scope all|unit:NAME|group:NAME] [--direction out|in|both] [--depth N] [--edge-kinds LIST] [--language LANG] [--limit N] [--mermaid] [--run ID] [--db PATH]",
        [db_option(), option("depth", "N", "1", "Hops from a unit or group scope, 1 to 5."), option("direction", "out|in|both", "both", "Which edges to follow from a unit or group scope."), option("edge-kinds", "LIST", nil, "Comma-separated edge kinds; default: every kind the run declares."), option("language", "LANG", nil, "Only units of this language; also chooses between units that share a name."), option("limit", "N", "500", "Maximum collapsed edges, 1 to 5000; the answer gives total and truncated."), option("mermaid", nil, nil, "Flag without a value: add the graph as Mermaid text under the mermaid key."), run_option(), option("scope", "all|unit:NAME|group:NAME", "all", "The part of the graph to return.")]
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
        [db_option(), option("root", "PATH", nil, "The project root; default: the root named in the facts file.")]
      ),
      command(
        "module",
        "Everything known about one unit: facts, attributes, symbols, collapsed edges, unresolved references and neighbours.",
        "gamio module NAME [--depth N] [--language LANG] [--run ID] [--db PATH]",
        [db_option(), option("depth", "N", "1", "Neighbour hops, 1 to 3."), option("language", "LANG", nil, "Choose units of this language when several languages share a name."), run_option()]
      ),
      command(
        "query",
        "Run one read-only SELECT or WITH statement with ? parameters against one run. Start the SQL with SELECT or WITH, not a -- comment; add ORDER BY for stable pages.",
        "gamio query SQL [--params JSON] [--limit N] [--cursor N] [--run ID] [--db PATH]",
        [option("cursor", "N", "0", "Offset of the first row; pass the next value of the previous answer."), db_option(), option("limit", "N", "100", "Rows per page, 1 to 1000."), option("params", "JSON", nil, "JSON array of values for the ? placeholders, in order."), run_option()]
      ),
      command(
        "runs",
        "List runs newest first with a stale flag against the current git HEAD.",
        "gamio runs [--limit N] [--db PATH]",
        [db_option(), option("limit", "N", "20", "Maximum runs to list.")]
      )
    ]
  end

  defp command(name, summary, usage, options) do
    %{"name" => name, "summary" => summary, "usage" => usage, "options" => options}
  end

  defp option(name, value, default, description) do
    %{"name" => name, "value" => value, "default" => default, "description" => description}
  end

  defp db_option, do: option("db", "PATH", "<cwd>/.gamio/facts.db", "The store file.")
  defp run_option, do: option("run", "ID", "newest", "The run to read; gamio runs lists them.")
```

3. In `lib/gamio/interface/cli.ex`, make the first line of `run/1`
   `argv = if "--help" in argv, do: ["help"], else: argv` and add this
   sentence to its `@doc`: `Any element equal to "--help" turns the whole
   line into the help command.`

**Red check:** `mix test test/gamio/api_test.exs test/gamio/interface/cli_test.exs` after editing the tests and golden files and before editing the code fails the message assertions and `UndefinedFunctionError` for `Gamio.API.commands/0`.
**Validate:** `mix test test/gamio/api_test.exs test/gamio/interface/cli_test.exs && mix compile --warnings-as-errors && mix format --check-formatted && mix test && mix credo --strict`
**Expect:** exit 0; the two files report `17 tests, 0 failures`; the full suite reports `0 failures`; Credo's last line reads `found no issues.`
**If it fails:** compare `commands/0` with `test/golden/help.json` entry by entry; a decoded difference names the command. If a command's option list differs from its `Options.validate/3` allowed list, stop and report both lists.

### Step 22 — Update architecture.md

**Covers:** docs

**Files:**
- edit `.opencode/docs/architecture.md`

**Do:**
Each edit below names the line or bullet to find by its first words. If one
of them is not in the file, stop and report the nearest lines; do not
reword anything else.
1. Run `mix test` and note the number `NNN` of tests in the summary line;
   run `mix test --cover` and note the `Total` percentage `NN.NN` and
   today's date `YYYY-MM-DD` for item 9.
2. In §1's current-state table, replace the row that starts with
   `| Read-only exploration commands` so its last cell reads `built`:
   `| Read-only exploration commands (\`describe\`, \`query\`, \`find\`, \`module\`, \`graph\`) and \`gamio help\` | built |`.
3. In §1, replace the whole bullet that starts with `- Last reconciled:`
   (all its lines) with one line:
   `- Last reconciled: YYYY-MM-DD, after feature 003 (the read-only exploration commands and \`gamio help\`).`
4. In §3 "Domain", replace the whole bullet that starts with
   ``- `Gamio.Commands.Collect`, `Gamio.Commands.Ingest`, `Gamio.Commands.Runs` —``
   with:

   ```
   - `Gamio.Commands.Collect`, `Gamio.Commands.Ingest`, `Gamio.Commands.Runs`,
     `Gamio.Commands.Describe`, `Gamio.Commands.Query`, `Gamio.Commands.Find`,
     `Gamio.Commands.Module`, `Gamio.Commands.Graph` — one module per command,
     under `lib/gamio/commands/`; `Gamio.Commands.Options` validates their
     options and `Gamio.Commands.Read` holds the read commands' shared
     context, run selection and numeric option helpers. `Gamio.API.commands/0`
     is the one list of commands and options that `gamio help` prints.
   - `Gamio.Query.Guard`, `Gamio.Query.Schema`, `Gamio.Query.Params` and
     `Gamio.Query.Builder` — pure query helpers under `lib/gamio/query/`:
     the read-only statement check, the static table and find-entity
     metadata, `--params` decoding, and structured find SQL (feature 003).
   ```

5. In §3 "Ports", replace the line
   ``- `Gamio.Ports.FactStore` — implemented by the SQLite store.``
   with
   ``- `Gamio.Ports.FactStore` — implemented by the SQLite store: writes runs and serves the read-only exploration reads (run resolution, describe data, run-scoped queries, module dossiers and graph views with collapsed edges).``
   After the `Gamio.Analysis` bullet paragraph (ending `(feature 004).`),
   add the bullet:
   ``- `Gamio.Analysis.Catalog` — lists the analyses matching a run's languages; returns `[]` until feature 004 fills it. File: `lib/gamio/analysis/catalog.ex` (feature 003).``
6. In §3 "Renderers", replace the bullet that starts with
   ``- `lib/gamio/render/markdown.ex` and `lib/gamio/render/mermaid.ex` — text``
   (all its lines) with
   ``- `Gamio.Render.Mermaid` (`lib/gamio/render/mermaid.ex`) — Mermaid text for `graph --mermaid`, built by feature 003 and reused by feature 005; `Gamio.Render.Markdown` (`lib/gamio/render/markdown.ex`) arrives with feature 005.``
7. In §4's table, replace the rule cell of the row that starts with
   `| Query guard and builder` with
   `Enforces read-only SQL, holds the static table and find-entity metadata, decodes option JSON and builds SQL with parameters from a structured query. No database access of its own`.
   Replace the rule cell of the row that starts with `| Analyses` with
   `One module per catalog analysis, implementing \`Gamio.Analysis\`, plus \`Gamio.Analysis.Catalog\` listing them. Returns data; never renders, never touches a database or a file`.
8. In §5, replace the whole bullet that starts with
   `- Jason is called in exactly` (all its lines) with:

   ```
   - Jason is called in exactly six modules: `Gamio.Facts` decodes facts-file
     lines, `Gamio.Store.SQLite.Writer` encodes the JSON rows of
     `unit_attributes`, `Gamio.Store.SQLite.Reader` decodes those JSON rows
     back into unit attributes, `Gamio.Query.Params` decodes `--params`,
     `Gamio.Query.Builder` decodes `--where`, `--fields` and `--order`, and
     the interface edge encodes the output document (decision D-9). No other
     module calls `Jason`. Do not use Elixir's built-in `JSON` module
     (decision D-5). Test code may decode with `Jason.decode!/1`, because
     golden outputs are compared after decoding (section 7).
   ```

9. In §6's command table, replace the parameter cell of these rows:
   - row starting ``| `query` `` → `` `sql`, `params`, `limit` (default 100, at most 1000), `cursor`, `run` ``
   - row starting ``| `find` `` → `` `entity`, `where`, `fields`, `order`, `limit` (default 100, at most 1000), `cursor`, `run` ``
   - row starting ``| `module` `` → `` `name`, `depth` (default 1, at most 3), `language`, `run` ``
   - row starting ``| `graph` `` → `` `scope`, `direction`, `depth`, `edge-kinds`, `language`, `limit` (default 500, at most 5000), `mermaid` (flag), `run` ``
10. In §7, replace the coverage figure in the sentence that contains
    `mix test --cover`, ` on ` and a date (today `87.82% on 2026-12-11`)
    with `NN.NN% on YYYY-MM-DD`. Replace the sentence that starts with
    `Today's suite:` up to its golden-file list with
    `Today's suite: NNN tests under \`test/gamio/\` and \`test/support/\`, plus the golden files \`test/golden/cli_unknown_command.json\`, \`test/golden/help.json\`, \`test/golden/describe.json\`, \`test/golden/find.json\`, \`test/golden/graph.json\`, \`test/golden/module.json\` and \`test/golden/query.json\`, compared after decoding;`
    keeping whatever text followed the old golden-file list.
11. In §8, in the "Ownership and the write boundary" bullet, after
    `error saying the statement is not read-only.` insert, on the same
    line, ` The exploration commands' temporary views live only in the connection's temporary schema and never touch the file.`

**Validate:** `grep -n "Read-only exploration commands.*built" .opencode/docs/architecture.md && grep -n "Gamio.Commands.Read" .opencode/docs/architecture.md && grep -n "Gamio.Query.Guard" .opencode/docs/architecture.md && grep -n "Gamio.Analysis.Catalog" .opencode/docs/architecture.md && grep -n "Gamio.Render.Mermaid" .opencode/docs/architecture.md && grep -n "Jason is called in exactly six modules" .opencode/docs/architecture.md && grep -n "temporary views live only in the connection" .opencode/docs/architecture.md && grep -n "test/golden/help.json" .opencode/docs/architecture.md && mix compile --warnings-as-errors && mix format --check-formatted && mix test && mix credo --strict`
**Expect:** every grep matches at least one line, the full suite reports `0 failures`, the command exits 0 and Credo's last line reads `found no issues.`
**If it fails:** stop and report the exact surrounding lines that differ; do not reword architecture beyond the eleven edits above.

## 5. Final validation

Run every check in order after the last step. All must pass. Paste the
summary line of each.

| # | Command | Expect |
| --- | --- | --- |
| 1 | `mix format --check-formatted` | exit 0 |
| 2 | `mix credo --strict` | exit 0, last line `found no issues.` |
| 3 | `mix compile --warnings-as-errors` | exit 0 |
| 4 | `mix test` | exit 0, `0 failures` |
| 5 | `mix test --cover` | prints a `Total` line at least the baseline recorded in Preconditions (read the `Total` line; the exit status follows ExUnit's 90% threshold rule in architecture §7) |
| 6 | `mix escript.build` | exit 0, `./gamio` exists |
| 7 | `./gamio __no_such_command__` | exit 1, one JSON document with `"ok":false` and an `"error"` that ends with `Run gamio help to list the commands.` |
| 8 | `./gamio --help` | exit 0, one JSON document with `"ok":true` and `"commands"` |
| 9 | `mix docs` | exit 0, `doc/index.html` exists |
| 10 | `grep -rln "Jason" lib/gamio --include='*.ex'` | exactly six lines naming `lib/gamio/facts.ex`, `lib/gamio/interface/cli.ex`, `lib/gamio/query/builder.ex`, `lib/gamio/query/params.ex`, `lib/gamio/store/sqlite/reader.ex` and `lib/gamio/store/sqlite/writer.ex` |
| 11 | `grep -rn "Exqlite" lib/gamio/commands lib/gamio/query lib/gamio/render lib/gamio/analysis lib/gamio/ports lib/gamio/facts.ex lib/gamio/api.ex` | no lines |
| 12 | `grep -rn "to_atom" lib test/support` | no lines |
| 13 | `grep -rn "File\.\|System\.\|Mix\.\|Exqlite" lib/gamio/query lib/gamio/render lib/gamio/analysis lib/gamio/commands` | no lines |
| 14 | `grep -rn "try do" lib/gamio/query lib/gamio/render lib/gamio/analysis lib/gamio/commands lib/gamio/store` | no lines |
| 15 | `grep -rn "Elixir\|elixir" lib/gamio/query lib/gamio/render lib/gamio/analysis lib/gamio/commands/describe.ex lib/gamio/commands/query.ex lib/gamio/commands/find.ex lib/gamio/commands/module.ex lib/gamio/commands/graph.ex` | no lines |
| 16 | `grep -rn "IO.puts\|IO.write" lib/gamio/commands lib/gamio/query lib/gamio/render lib/gamio/analysis` | no lines |
| 17 | `grep -n '"edge_kinds"' lib/gamio/commands/graph.ex` | no lines (the graph option key is `"edge-kinds"`, with a hyphen) |
| 18 | `grep -n "Read-only exploration commands.*built" .opencode/docs/architecture.md` | one line printing |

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
| AC8 | `Gamio.Commands.ModuleTest` "returns unit facts, attributes, symbols, collapsed edges and unresolved references", "reconstructs nested attributes from JSON rows", "depth adds neighbours within the requested hops" and "--language chooses between units that share a name"; `Gamio.Store.SQLite.WriterTest` one-item list test | `mix test test/gamio/commands/module_test.exs test/gamio/store/sqlite/writer_test.exs` | exit 0 |
| AC9 | `Gamio.Commands.GraphTest` scope, direction, depth, edge-kinds, limit, language and `--mermaid` tests, `Gamio.Render.MermaidTest` "renders sorted nodes and edges as Mermaid text" and `Gamio.Interface.CLITest` value-less flag tests | `mix test test/gamio/commands/graph_test.exs test/gamio/render/mermaid_test.exs test/gamio/interface/cli_test.exs` | exit 0 |
| AC10 | `Gamio.Commands.FindTest` "filters units with where, fields and order and converts booleans", "filters symbols, edges and groups with operators" and "paginates find rows with total and next" | `mix test test/gamio/commands/find_test.exs` | exit 0 |
| AC11 | Validation tests in `test/gamio/query/{guard,params,builder}_test.exs`, `test/gamio/commands/{options,read}_test.exs` and each of the five command test files | `mix test test/gamio/query/guard_test.exs test/gamio/query/schema_test.exs test/gamio/query/params_test.exs test/gamio/query/builder_test.exs test/gamio/commands/options_test.exs test/gamio/commands/read_test.exs test/gamio/commands/describe_test.exs test/gamio/commands/query_test.exs test/gamio/commands/find_test.exs test/gamio/commands/module_test.exs test/gamio/commands/graph_test.exs` | exit 0 |
| AC12 | Golden tests in `test/gamio/commands/describe_test.exs`, `query_test.exs`, `find_test.exs`, `module_test.exs` and `graph_test.exs` | `mix test test/gamio/commands/describe_test.exs test/gamio/commands/query_test.exs test/gamio/commands/find_test.exs test/gamio/commands/module_test.exs test/gamio/commands/graph_test.exs` | exit 0 |
| AC13 | "leaves the store unchanged" tests in the five command test files and `Gamio.Store.SQLite.ReaderTest` "query leaves the store file unchanged" | `mix test test/gamio/commands/describe_test.exs test/gamio/commands/query_test.exs test/gamio/commands/find_test.exs test/gamio/commands/module_test.exs test/gamio/commands/graph_test.exs test/gamio/store/sqlite/reader_test.exs` | exit 0 |
| AC14 | `Gamio.APITest` "help lists every command sorted by name" and `Gamio.Interface.CLITest` "help, --help and a command with --help print the help golden with status 0" | `mix test test/gamio/api_test.exs test/gamio/interface/cli_test.exs` | exit 0 |
