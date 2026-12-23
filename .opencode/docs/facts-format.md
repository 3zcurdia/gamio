# Gamio — Facts file format and extractor protocol

The contract between an **extractor** (a program that reads one language's
project) and Gamio's **core** (the store, the queries, the analyses and the
command line). It is the only way facts enter the store (decision D-13 in
`architecture.md`). An extractor author needs this file and nothing else.

- Schema version: **1** (final: feature 001 built the reader, feature 002 builds the first writer, the Elixir extractor).
- Reference languages: **Elixir** (built) and **Go** (not built). Every change
  to this schema is checked against both, so that it does not encode one
  language's ideas as everyone's.
- Owner: this file changes in the same change as the reader. A change that
  removes or renames a field, or changes its meaning, increases
  `schema_version`. Adding an optional field or a new record type does not.

---

## 1. File

- UTF-8 text, one JSON object per line (JSON Lines), `\n` line endings.
- The first line is the `header` record. Every other line is one record.
- Every record has a `"record"` key naming its type.
- Values are strings, integers, booleans, `null`, lists and objects only.
  Names of modules, functions, packages and kinds are always strings.
- Paths are relative to the project root, with `/` separators.
- Lines are 1-based; `null` when unknown.
- **Deterministic order:** records appear grouped by type in the order of
  section 2, and sorted by their natural key inside each group. The same
  project state and options produce a byte-identical file, apart from
  `header.created_at`.

## 2. Records

### `header` (exactly one, first line)

| Field | Type | Meaning |
| --- | --- | --- |
| `schema_version` | integer | `1` |
| `language` | string | lower-case language id: `elixir`, `go`, … |
| `extractor` | string | the extractor's name, e.g. `gamio-extract-elixir` |
| `extractor_version` | string | its version |
| `toolchain` | object | versions of the tools it used, e.g. `{"elixir": "1.20.3", "otp": "29"}` |
| `root` | string | absolute path of the project root it read |
| `created_at` | string | UTC time, ISO 8601 |

### `phase`

One per extraction phase, whether it ran or not. Key: `name`.

| Field | Type | Meaning |
| --- | --- | --- |
| `name` | string | e.g. `source`, `beam`, `groups`, `xref` |
| `status` | string | `ok`, `failed` or `skipped` |
| `message` | string or null | why it failed or was skipped; also notes side effects such as "recompiled the project" |
| `counts` | object | records written by this phase, e.g. `{"unit": 41, "symbol": 380}` |

### `edge_kind`

Declares every edge kind the file uses, so `describe` can explain it. Key:
`name`.

| Field | Type | Meaning |
| --- | --- | --- |
| `name` | string | e.g. `remote_call`, `import` |
| `compile_time` | boolean | whether a change to the target forces the source to recompile |
| `meaning` | string | one sentence for people and agents |
| `dependency` | boolean, optional | `false` for a kind that is not a code dependency (for example an alias or an Ecto association); absent means `true`. Coupling analyses, report graphs and diff edge counts use only dependency kinds unless a kind is asked for by name. Added 2026-12-22 for feature 005; optional, so `schema_version` stays 1. |

### `group`

A unit of build and release: an OTP application, an umbrella child, a Go
module. Key: `name`.

| Field | Type | Meaning |
| --- | --- | --- |
| `name` | string | e.g. `my_app`, `github.com/acme/shop` |
| `kind` | string | e.g. `otp_app`, `go_module` |
| `path` | string | its directory, relative to root (`.` for the root) |
| `external` | boolean | `true` for a dependency, `false` for the project's own code |

### `group_edge`

Key: `from`, `to`, `kind`.

| Field | Type | Meaning |
| --- | --- | --- |
| `from`, `to` | string | group names |
| `kind` | string | e.g. `dependency`, `in_umbrella`, `require` |

### `unit`

The language's unit of code organisation: an Elixir module, a Go package.
Key: `name`.

| Field | Type | Meaning |
| --- | --- | --- |
| `name` | string | fully qualified, e.g. `MyApp.Accounts`, `github.com/acme/shop/cart` |
| `kind` | string | e.g. `module`, `protocol`, `impl`, `package` |
| `group` | string | the group it belongs to |
| `file` | string or null | the file that defines it; `null` when it spans several (a Go package) |
| `line` | integer or null | where the definition starts |
| `loc` | integer | lines of code, without blank and comment lines |
| `documented` | boolean | whether it has documentation |
| `attributes` | object | language-specific facts, e.g. `{"behaviours": ["GenServer"], "struct": true}`; `"test": true` marks a unit of test code in any language |

### `symbol`

A named, callable or type-level definition inside a unit. Key: `unit`,
`name`, `arity`, `kind`.

| Field | Type | Meaning |
| --- | --- | --- |
| `unit` | string | the unit's name |
| `name` | string | e.g. `create_user`, `(*Cart).Add` |
| `arity` | integer or null | number of parameters where the language identifies by it (Elixir); `null` otherwise |
| `kind` | string | e.g. `def`, `defp`, `defmacro`, `func`, `method`, `type` |
| `public` | boolean | exported or not |
| `file` | string | |
| `line_start`, `line_end` | integer | |
| `loc` | integer | lines of code |
| `complexity` | integer or null | cyclomatic complexity; `null` when not computed |
| `documented` | boolean | |
| `specced` | boolean or null | whether a type signature is written; `null` when the language always has one (Go) |

### `edge`

A reference from one unit (or symbol) to another. Key: every field except
`line`.

| Field | Type | Meaning |
| --- | --- | --- |
| `kind` | string | declared by an `edge_kind` record |
| `from_unit` | string | |
| `from_symbol` | object or null | `{"name": …, "arity": …}` when known |
| `to_unit` | string | |
| `to_symbol` | object or null | as above |
| `file` | string | where the reference is written |
| `line` | integer or null | |

### `unresolved`

A reference the extractor could not resolve. Never dropped silently. Key:
`phase`, `file`, `line`, `ref`.

| Field | Type | Meaning |
| --- | --- | --- |
| `phase` | string | the phase that met it |
| `ref` | string | the text or name it could not resolve |
| `reason` | string | why |
| `file`, `line` | string, integer or null | where |

### coverage

A line-coverage observation for one unit or one symbol. Natural key: unit and
symbol.

| Field | Type | Meaning |
| --- | --- | --- |
| `unit` | string | the unit's name; must name a `unit` record in the same file |
| `symbol` | object or null | `{"name": string, "arity": integer, "kind": string}`; null for the unit row |
| `covered_lines` | integer | executable lines with a non-zero call count |
| `relevant_lines` | integer | executable lines recorded by the coverage data |

### issue

One imported tool issue. Natural key: check, severity, module, file, line,
message.

| Field | Type | Meaning |
| --- | --- | --- |
| `check` | string | name of the check that reported the issue |
| `severity` | string | severity from the tool's category |
| `module` | string or null | module the issue belongs to; null when unknown |
| `file` | string | file where the issue was reported |
| `line` | integer | line where the issue was reported |
| `message` | string | issue message |

Record order: header, phase, edge_kind, group, group_edge, unit, symbol, edge,
unresolved, coverage, issue.

## 3. Reading rules (what the core does)

- A file whose `header.schema_version` the core does not know is rejected
  whole, with a message naming the version.
- A record type the core does not know, or a field it does not know, is
  ignored and reported as a warning; this keeps newer extractors usable by
  older cores within one schema version.
- Every field listed in section 2 is required unless marked optional; a field whose type allows
  `null` may hold `null` but must be present.
- A record that misses a required field, holds a field of the wrong type, or
  references a unit or group the file does not define, fails ingestion of the
  whole file with a message naming the line number. Nothing from that file is
  stored.
- The first non-blank line must be the `header` record, and only the first;
  a `phase.status` outside `ok`, `failed` or `skipped` fails the whole file.
- A record whose natural key (the key named in section 2) repeats an earlier
  record of the same type, and an `edge` whose `kind` no `edge_kind` record
  declares, fail ingestion of the whole file with a message naming the line
  number.
- Blank lines are skipped; line numbers in messages always refer to the
  original file. Records may appear in any order; the core stores them in the
  type order of section 2.
- Strings stay strings. The core never turns a value from this file into an
  atom (design rule 11).

## 4. Extractor protocol

How `gamio collect` finds and runs an extractor.

1. **Language detection.** The core looks for marker files in the root:
   `mix.exs` → `elixir`, `go.mod` → `go`. `--language NAME` overrides it. A
   repository with several markers gets one extractor run per language, all
   ingested into the same run.
2. **Built-in or external.** `elixir` is built in (section 5). For any other
   language, the core runs the executable `gamio-extract-<language>` found on
   `PATH`. When none is found, `collect` answers with a message naming the
   executable it looked for.
3. **Invocation.** `gamio-extract-<language> --root <absolute root> --out
   <absolute file>`, with the working directory set to the root and the
   arguments passed as a list, never through a shell.
4. **Result.** Exit status 0 means the facts file is complete; its `phase`
   records may still report failed phases. Any other status means the
   extraction failed: the file is ignored and the captured output is part of
   the error message. Stdout and stderr are free-form and never parsed.
5. **`--version`** prints the extractor's version on one line.
6. **Side effects.** An extractor never edits the project's files. It may
   write what the language's own build writes (`_build`, the Go build
   cache), and a phase that does so says it in its `message`.

## 5. The built-in Elixir extractor

- Plain Elixir source under `priv/extractors/elixir/`, embedded in Gamio at
  compile time and written to a temporary directory when needed (decision
  D-14).
- Runs inside the target with `mix run --no-start`, so it is compiled by the
  target's own Elixir and sees the target's Mix project. It uses only public
  APIs (`Mix.Project`, the public `--tracer` option of `mix compile`,
  `:beam_lib`, `Code.fetch_docs/1`) and no dependency; it writes JSON with
  Elixir's built-in `JSON` module (Elixir 1.18 or newer).
- Parses source with `Code.string_to_quoted/2` and
  `static_atoms_encoder: fn token, _meta -> {:ok, token} end`, and turns the
  atoms that `:beam_lib` returns into strings before writing them.
- Records definitions wherever the module body holds them, also below `if` and
  `for`. It skips `quote`, whose code belongs to another module. A definition
  or module whose name is computed (`def unquote(name)(…)`) is `unresolved`.
- The `tests` phase reads every `.ex` and `.exs` file below the `test_paths` of
  the project and its umbrella children, and marks their modules with the
  attribute `test`. It reads source only: the references from tests into the
  project are not recorded.
- Marks a callback, which is a function with `@impl` or a public function of a
  `defimpl`, as `documented` and `specced`: its behaviour or protocol documents
  and types it.
- With dependencies included, the xref phase also compiles the sources of each
  direct dependency with the tracer, in memory only, so `_build` keeps what Mix
  wrote. A dependency that does not compile this way is `unresolved`.
- Its optional importer phases are coverage (one or more Erlang .coverdata
  files read with OTP :cover), credo (JSON exported by mix credo --format json) and ecto (source
  AST); ecto declares and writes the `ecto_*` edge kinds and marks each schema
  module with the attribute `ecto_schema`.

## 6. Language mappings

| Concept | Elixir (built) | Go (reference, not built) |
| --- | --- | --- |
| group | OTP application, umbrella child (`otp_app`) | Go module from `go.mod` (`go_module`) |
| group_edge | `deps` in `mix.exs`, `in_umbrella` | `require` in `go.mod` |
| unit | module, protocol, impl | package |
| symbol | `def`, `defp`, `defmacro`, `defmacrop` with arity | `func`, `method`, `type`; arity `null` |
| edge kinds | `remote_call`, `import`, `alias`, `require`, `struct`, `macro`, `behaviour`, `reference`, `ecto_belongs_to`, `ecto_has_many`, `ecto_has_one`, `ecto_many_to_many` | `import`, `call`, `implements`, `embeds` |
| compile-time edges | `require`, `macro`, `struct`, `behaviour`, `import` of macros (`alias` alone is not) | none (only `import`, at build time) |
| natural sources | source AST, `.beam` chunks, compiler tracer | `golang.org/x/tools/go/packages` with types, `go/callgraph` |
| attributes example | `behaviours`, `struct`, `exceptions` | `interfaces_implemented` |

Elixir edge kind `alias`: compile_time false, dependency false; an alias only
shortens a name. Elixir edge kind `reference`: compile_time false, dependency
true; a module named as a value, written only when no other dependency kind
links the two modules. Both are described as of 2026-12-23.

Elixir edge kinds `ecto_belongs_to`, `ecto_has_many`, `ecto_has_one` and
`ecto_many_to_many`: compile_time false, dependency false. `from_symbol` holds
the name of the association with arity null, so two associations to the same
schema are two edges. Runs collected before 2026-12-23 hold one kind,
`ecto_assoc`, without a name; `data.ecto_graph` still reads it.

The attribute `test` is the one attribute the core reads: analyses, `graph`,
`report` and `diff` leave out the units that carry `"test": true` unless the
caller passes `--include-tests`.

Facts of the language that are not here go into `unit.attributes`, so the
store schema never grows one language's columns.
