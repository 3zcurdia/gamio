# Build: 002 — Source, BEAM and app collectors

**Product doc:** `.opencode/docs/features/002-source-beam-and-app-collectors.md`
**Planned:** 2026-12-21 at commit 33c13fe
**Steps:** 11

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
   dependency it does not list; a validation fails 3 times; a step asks for
   a human check.
10. A report gives: the step number, the instruction, what you found (file and
    line, or the command output), and the smallest change that would fix it.
    Then wait for the user.
11. Function bodies are the only thing you design. Keep them short, readable
    top to bottom, and in the style of the files in §2.2.

## 2. Context

### 2.1 Goal

Give `gamio collect` a built-in Elixir extractor: on an Elixir project with
no Gamio dependency and no compilation by Gamio, collect records the
project's applications, source units and symbols, and compiled-module
attributes, through the three phases `groups`, `source` and `beam`, with
the `phases` and `include_deps` options deciding subsets. The owner and the
agent collect facts about projects they must not modify and read each
phase's status, counts and unresolved references in the one JSON answer.

### 2.2 Read before step 1

- `lib/gamio/extract/runner.ex` — nearest existing shape: the 600-second
  `Task.async`/`Task.yield` timeout pattern, captured-output trimming
  (2000 characters plus `" ... (truncated)"`), the `x3`/`x4` error-message
  wording the launcher mirrors, temp-dir naming
  (`gamio-<unique integer>`), and `cleanup/1`.
- `lib/gamio/commands/collect.ex` — the `with` chain this build extends:
  `Options.validate/3` allowed keys, `ensure_clean` before detection,
  `resolve/1` over `Gamio.Extract.executable/1`, `Runner.start/3`,
  phase-failure rejection, the summary shape whose `counts` map already
  carries `unresolved`, and coded private helpers (`o3a`, `p2`).
- `lib/gamio/commands/runs.ex` — option-value parsing style: `Map.fetch`,
  one exact error message per bad value (`Option --limit needs...`).
- `lib/gamio/facts.ex` — the reader contract the writer must satisfy:
  required fields and types per record, natural keys (duplicates reject),
  dangling unit/group references reject, record order in the built file.
- `test/gamio/commands/collect_test.exs` — test style to copy: `Sandbox`
  helpers, `on_exit` removal, fake PATH executables, exact-message
  assertions, and the hermetic PATH helper (`:/bin:/usr/bin` included,
  from 001 drift D6).
- `test/support/sandbox.ex` — `tmp_dir/0`, `git_repo/0`, `commit/1` and
  `commit/2`, `path_with_git/0`, `write_executable/3`; the new fixture
  generator builds on these and reuses `commit/1` for `track/1`.
- `lib/gamio/interface/native_libs.ex` — compile-time
  `Mix.Project.config()[:version]`, temp-directory write-then-rename
  style, and bang functions (`File.mkdir_p!`) inside a function that
  returns `{:ok, _} | {:error, _}` only at its own boundary.
- `.opencode/docs/facts-format.md` — sections 1, 2, 4, 5 and 6 state the
  record fields, the invocation protocol for external extractors (unchanged
  by this build), the built-in extractor rules (own JSON encoder,
  `static_atoms_encoder`, public APIs only), and the Elixir edge kinds
  (none written by this feature).
- `.opencode/docs/architecture.md` — section 5 rules 8, 11, 12 and 15,
  the Elixir specifics on the extractor (no dependency, 1.17-compatible,
  formatter inputs), section 7 testing contract, and section 8 on running
  the target's build.

### 2.3 Commands

| Purpose | Command | Pass |
| --- | --- | --- |
| Run one test file | `mix test test/gamio/extract/elixir_test.exs` | exit 0, all tests in the file pass |
| Run all tests | `mix test` | exit 0, summary line reports 0 failures |
| Lint | `mix credo --strict` | exit 0, no violations |
| Format check | `mix format --check-formatted` | exit 0 |
| Typecheck or build | `mix compile --warnings-as-errors` | exit 0 |
| Build escript | `mix escript.build` | exit 0, `./gamio` exists |
| Build docs | `mix docs` | exit 0 |

Focused runs while working: `mix test test/gamio/extract/elixir_test.exs`,
`mix test test/gamio/commands/collect_test.exs`,
`mix test test/support/elixir_project_test.exs`.

### 2.4 Conventions

1. Dependencies point inward (rule 1): only `lib/gamio/extract/` runs
   external programs or names Mix; `lib/gamio/commands/collect.ex` calls
   the launcher and `Gamio.Extract.Runner` and nothing else external.
2. Outside the target except its own build (rule 8): the extractor reads
   through public APIs only — `Mix.Project.config/0`,
   `Mix.Project.apps_paths/0`, `Mix.Project.deps_paths/0`,
   `Mix.Project.in_project/4`, `Mix.Project.build_path/0` if needed,
   `:beam_lib.chunks/2`, `Code.fetch_docs/1` — and never the private
   `Mix.Dep.*` functions. Tell: `grep -rn "Mix.Dep" lib priv` prints
   nothing.
3. Language-neutral core (rule 15): no Elixir syntax, file names or Mix
   calls outside `lib/gamio/extract/` and `priv/extractors/`. Tell:
   `grep -rn "Mix.Project" lib/gamio --include='*.ex' | grep -v extract`
   prints nothing (the launcher's own compile-time version read in
   `lib/gamio/extract/elixir.ex` is inside the extract layer).
4. No string becomes an atom (rule 11): no `String.to_atom/1`,
   `String.to_existing_atom/1` or `List.to_atom/1` anywhere in the diff;
   atoms read from beam chunks become strings with `Atom.to_string/1`,
   and source tokens stay strings through `static_atoms_encoder`. Tell:
   `grep -rn "to_atom" lib priv test/support` prints nothing.
5. Failures are values (rule 12): the launcher and collect return
   `{:ok, value}` or `{:error, plain string}`. The single exception is
   inside the target-run entry script, which rescues each phase into a
   `failed` phase record (Step 4 writes that rescue; it is the protocol's
   failed-phase channel, not core code).
6. Every module has `@moduledoc` (real text, or `@moduledoc false` for
   internal ones) and every public function in `lib/` has `@doc` and
   `@spec`. Extractor modules under `priv/extractors/elixir/` carry
   `@moduledoc false` and no `@doc`/`@spec` (they are not Gamio's API);
   Credo still checks them (Step 1).
7. Deterministic output (rule 9): records are sorted by natural key
   before writing, JSON object keys are sorted by the encoder, and no
   record order depends on map iteration or filesystem order. Tell: the
   two-runs test in Step 8 passes on every run.
8. One JSON document (rule 4): nothing in `lib/` or `priv/` writes to
   stdout; the extractor script writes only its facts file, and Mix output
   is captured by the launcher. Tell:
   `grep -rn "IO.puts" lib priv/extractors` prints nothing.
9. Elixir `~> 1.17` only (decision D-4): no built-in `JSON` module (it
   starts at 1.18), no function or option introduced after 1.17. Tell: the
   CI row for 1.17.3 in Final validation.
10. Tests mirror `lib/` and coverage does not go down (section 7): new
    public functions in `lib/` are covered by the new test files; compare
    the `Total` line of `mix test --cover` recorded in Preconditions with
    Final validation, and expect the later number to be at least the
    earlier (read the `Total` line, not the exit status).
11. From 001's drifts: never write a `~s(...)` sigil around text that
    contains `)`; expected counts in a test are derived by counting the
    fixture written in the same step; no test assumes `cat` or `git`
    lives in a particular directory (hermetic PATH always includes git's
    own directory plus `:/bin:/usr/bin`).

## 3. Preconditions

Check these before step 1. If one fails, stop and report. Do not fix it.

| Check | Command | Expect |
| --- | --- | --- |
| Clean working tree | `git status --short` | empty output |
| Feature 001 finished | `grep -n "building" .opencode/docs/features/001-facts-store-and-runs.md` | no lines (its status is `done`) |
| Base is green | `mix test` | exit 0, 0 failures; then `mix test --cover` and record the `Total` line for §2.4 rule 10 |
| `--no-compile` exists on `mix run` | `mix run --help \| grep -n -- "--no-compile"` | one line naming `--no-compile` |
| Mix and git present | `mix --version && git --version` | both exit 0 and print versions |

## 4. Steps

### Step 1 — Formatter and Credo cover the extractor sources

**Covers:** setup (AC8's gates)

**Files:**
- edit `.formatter.exs`
- create `.credo.exs` (only under Do.3's first branch)

**Do:**
1. Run `mix run --help | grep -n -- "--no-compile"`. If it prints no line,
   stop and report (product doc §2.4 names this risk; do not substitute
   another invocation).
2. Set the `inputs` list in `.formatter.exs` to exactly:
   `["{mix,.formatter}.exs", "{config,lib,test}/**/*.{ex,exs}", "priv/extractors/**/*.{ex,exs}"]`.
3. Credo inclusion, two branches. Branch one: if `.credo.exs` does not
   exist, run `mix credo.gen.config`, then read the generated
   `files.included` list. If that list already contains `"priv/"` or
   `"priv/extractors/"`, change nothing else in the file. If it contains
   neither, insert `"priv/extractors/"` into `files.included` immediately
   after the `"apps/"` entry (or, when there is no `"apps/"` entry, at the
   end of the list). Branch two: if `.credo.exs` exists, apply the same
   read-and-insert rule to its `files.included` list.
4. Change nothing else in either file: generated Credo checks, strictness
   flags and update-check settings stay as generated.

**Validate:** `mix format --check-formatted && mix credo --strict && grep -n "priv" .formatter.exs .credo.exs`
**Expect:** exit 0; format and Credo pass on the existing tree; grep prints
the `.formatter.exs` inputs line containing `priv/extractors/**/*.{ex,exs}`
and a `.credo.exs` `files.included` line containing `priv`.
**If it fails:** stop and report with the generated `.credo.exs` included
list quoted; do not weaken checks in the config to reach a pass.

### Step 2 — Generated fixture projects for extractor tests

**Covers:** setup (AC1, AC2, AC3, AC4, AC5, AC6, AC7, AC9, AC10, AC12 fixtures)

**Files:**
- create `test/support/elixir_project.ex`
- create `test/support/elixir_project_test.exs`

**Do:**
1. Write the tests first, exactly these three, in module
   `Gamio.Test.ElixirProjectTest` (`use ExUnit.Case`, alias
   `Gamio.Test.{ElixirProject, Sandbox}`):
   - `"single_project writes the single-app file tree"` — `root =
     Sandbox.tmp_dir()`, `on_exit` removal, `ElixirProject.single_project(root)`,
     then assert the sorted relative file list under root equals:
     `[".gitignore", "config/config.exs", "lib/sample_app.ex",
     "lib/sample_app/accounts.ex", "lib/sample_app/greeter.ex",
     "lib/sample_app/macros.ex", "lib/sample_app/repo.ex",
     "lib/sample_app/worker.ex", "mix.exs", "mix.lock"]`.
   - `"umbrella_project writes root and child files"` — same shape; the
     sorted list equals `[".gitignore", "apps/sample_a/lib/sample_a.ex",
     "apps/sample_a/mix.exs", "apps/sample_b/lib/sample_b.ex",
     "apps/sample_b/mix.exs", "mix.exs", "mix.lock"]`.
   - `"path_dep_project and runtime_project add their marker files"` —
     generate both into separate tmp dirs; assert
     `dep_app/mix.exs` exists and the main `mix.exs` contains
     `{:dep_app, path: "dep_app"}` in the first, and `config/runtime.exs`
     exists and contains `GAMIO_TEST_MISSING_ENV` in the second.
2. Run `mix test test/support/elixir_project_test.exs`; the new tests fail
   because the module does not exist. That is the red check.
3. Create `Gamio.Test.ElixirProject` with `@moduledoc "Generates dep-free
   Mix projects on disk for extractor and collect tests."` and exactly
   these public functions (bodies are the four numbered behaviours):
   - `@spec single_project(String.t()) :: :ok` — writes the ten files of
     Do.5 (single).
   - `@spec umbrella_project(String.t()) :: :ok` — writes the seven files
     of Do.5 (umbrella).
   - `@spec path_dep_project(String.t()) :: :ok` — writes the single-app
     files with `mix.exs` deps replaced by
     `[{:dep_app, path: "dep_app"}]`, plus `dep_app/mix.exs` and
     `dep_app/lib/dep_app.ex` from Do.5.
   - `@spec runtime_project(String.t()) :: :ok` — writes the single-app
     files plus `config/runtime.exs` from Do.5.
   - `@spec compile_project(String.t()) :: :ok` — runs
     `System.cmd("mix", ["compile"], cd: root)`; on `{_output, 0}` returns
     `:ok`; on any other result raises `RuntimeError` whose message is the
     captured output. Tests call this only where beam facts are expected.
   - `@spec track(String.t()) :: :ok` — runs
     `System.cmd("git", ["add", "-A"], cd: root)` asserting `{_out, 0}`,
     then `Gamio.Test.Sandbox.commit(root)`.
   - One private `write_files(root, files)` used by all four generators:
     for each `{relative, content}` in the map, `File.mkdir_p!(dirname)`
     then `File.write!/2`, returning `:ok`. Every content string is
     exactly the Do.5 text for its file: its first line is the
     `defmodule` line shown there, with no leading blank line (when a
     heredoc carries the text, the newline after the opening delimiter
     is not part of the content).
4. Every generated project also writes `.gitignore` with content
   `"/_build/\n/.gamio/\n"` and `mix.lock` with content `"%{}\n"`, so
   collect's clean-tree check stays clean during and after extraction.
5. File contents, verbatim. Shared `mix.exs` for the single app (path-dep
   variant replaces only the `deps: []` line):

```elixir
defmodule SampleApp.MixProject do
  use Mix.Project

  def project do
    [
      app: :sample_app,
      version: "0.1.0",
      elixir: "~> 1.17",
      start_permanent: Mix.env() == :prod,
      deps: []
    ]
  end

  def application do
    [extra_applications: []]
  end
end
```

`config/config.exs` is `"import Config\n"`. `lib/sample_app.ex` is:

```elixir
defmodule SampleApp do
  @moduledoc "Sample application."
end
```

`lib/sample_app/accounts.ex` is:

```elixir
defmodule SampleApp.Accounts do
  @moduledoc "Sample accounts."

  @doc "Creates a user."
  @spec create_user(map()) :: {:ok, map()} | {:error, atom()}
  def create_user(attrs) do
    if attrs == %{} do
      {:error, :empty}
    else
      {:ok, %{user: helper(attrs)}}
    end
  end

  def validate(user) when is_map(user) do
    :ok
  end

  def validate(_user) do
    :error
  end

  @doc false
  defp helper(attrs) do
    normalize(attrs)
  end

  defp normalize(attrs) do
    attrs
  end
end
```

`lib/sample_app/greeter.ex` is:

```elixir
defmodule SampleApp.Greeter do
  @moduledoc "Sample greeter."

  @spec greet(String.t(), String.t()) :: String.t()
  def greet(name, greeting \\ "hello") do
    greeting <> " " <> name
  end
end
```

`lib/sample_app/macros.ex` is:

```elixir
defmodule SampleApp.Macros do
  @moduledoc "Sample macros."

  defmacro twice(expr) do
    quote do
      {unquote(expr), unquote(expr)}
    end
  end
end
```

`lib/sample_app/repo.ex` is:

```elixir
defmodule SampleApp.Repo do
  @moduledoc "Sample repo."

  defstruct [:url]

  @doc "Inserts a row."
  def insert(_row) do
    :ok
  end
end
```

`lib/sample_app/worker.ex` is:

```elixir
defmodule SampleApp.Worker do
  @moduledoc "Sample worker."

  use GenServer

  @impl true
  def init(arg) do
    {:ok, arg}
  end
end
```

Umbrella root `mix.exs` is:

```elixir
defmodule SampleUmbrella.MixProject do
  use Mix.Project

  def project do
    [
      apps_path: "apps",
      version: "0.1.0",
      elixir: "~> 1.17",
      start_permanent: Mix.env() == :prod,
      deps: deps()
    ]
  end

  defp deps do
    [
      {:sample_a, in_umbrella: true},
      {:sample_b, in_umbrella: true}
    ]
  end
end
```

`apps/sample_a/mix.exs` and `apps/sample_b/mix.exs` follow the single-app
shape with `app: :sample_a` (respectively `:sample_b`), module names
`SampleA.MixProject` (respectively `SampleB.MixProject`), `application/0`
returning `[extra_applications: []]`, and `deps: []` for sample_a and
`deps: [{:sample_a, in_umbrella: true}]` for sample_b.
`apps/sample_a/lib/sample_a.ex`:

```elixir
defmodule SampleA do
  @moduledoc "Sample A."

  def hello do
    :world
  end
end
```

`apps/sample_b/lib/sample_b.ex`:

```elixir
defmodule SampleB do
  @moduledoc "Sample B."

  def hello do
    SampleA.hello()
  end
end
```

`dep_app/mix.exs` follows the single-app shape with `app: :dep_app` and
module `DepApp.MixProject`. `dep_app/lib/dep_app.ex`:

```elixir
defmodule DepApp do
  @moduledoc "Sample dependency."

  def ping do
    :pong
  end
end
```

`config/runtime.exs` (runtime variant only) is
`"import Config\n\n_ = System.fetch_env!(\"GAMIO_TEST_MISSING_ENV\")\n"`.

**Red check:** before Do.3, `mix test test/support/elixir_project_test.exs`
fails with an undefined-module error for `Gamio.Test.ElixirProject`.
**Validate:** `mix test test/support/elixir_project_test.exs && mix format --check-formatted`
**Expect:** exit 0; 3 tests pass, 0 failures; format clean.
**If it fails:** compare the generated file list from the failure output
with Do.1's lists; a mismatch means a wrong relative path or a missing
file in Do.5 — fix the generator map, not the test lists.

### Step 3 — Extractor JSON encoder and facts assembly modules

**Covers:** setup (building blocks for AC1–AC10)

**Files:**
- create `priv/extractors/elixir/json.ex`
- create `priv/extractors/elixir/facts.ex`

**Do:**
1. Create `FactsExtractor.JSON` with `@moduledoc false` and one public
   function `@spec encode(term()) :: String.t()` named `encode/1`, with
   this numbered behaviour and no other public functions:
   1. `nil` encodes as `null`; `true` as `true`; `false` as `false`.
   2. An integer encodes with `Integer.to_string/1`.
   3. A binary encodes as a JSON string: backslash to `\\`, double quote
      to `\"`, newline to `\n`, carriage return to `\r`, tab to `\t`, and
      any other codepoint below 32 to `\u00xx` with four lower-case hex
      digits; every other codepoint passes through unchanged.
   4. A list encodes as `[` + comma-joined encoded items + `]`.
   5. A map encodes as `{` + comma-joined `"key":value` pairs + `}` with
      keys sorted ascending as strings and each key encoded by rule 3;
      every map key is a binary.
   6. Any other term raises `ArgumentError` with a message starting
     `"FactsExtractor.JSON cannot encode"`.
2. Create `FactsExtractor.Facts` with `@moduledoc false` and exactly
   these public functions:
   - `@spec header(String.t(), String.t()) :: map()` — returns the header
     record map with `"record" => "header"`, `"schema_version" => 1`,
     `"language" => "elixir"`, `"extractor" => "gamio-extract-elixir"`,
     `"extractor_version"` from the second argument, `"toolchain" =>
     %{"elixir" => System.version(), "otp" => to_string(:erlang.system_info(:otp_release))}`,
     `"root"` from the first argument, and `"created_at"` from
     `DateTime.utc_now() |> DateTime.to_iso8601()`.
   - `@spec phase(String.t(), String.t(), String.t() | nil, map()) :: map()`
     — returns a phase record map with the four named fields.
   - `@spec write(String.t(), map(), [map()], [map()], [map()], [map()],
     [map()], [map()]) :: :ok` — arguments are `(path, header, phases,
     groups, group_edges, units, symbols, unresolved)`. Behaviour:
     sort each list by its natural key (phase by `"name"`; group by
     `"name"`; group_edge by `{"from", "to", "kind"}`; unit by `"name"`;
     symbol by `{"unit", "name", arity, "kind"}` with a `nil` arity
     sorting as `-1`; unresolved by `{"phase", file_or_empty,
     line_or_zero, "ref"}`), drop later records whose natural key repeats
     an earlier one, encode header then phases then groups then
     group_edges then units then symbols then unresolved with
     `FactsExtractor.JSON.encode/1`, join with `"\n"`, append one final
     `"\n"`, and write the result with `File.write!/2`.
3. Probe both modules from the shell before moving on (Do.4). This step
   has no Gamio test file: the modules run inside the target, and Step 4's
   launcher test exercises them end to end.
4. Run exactly:
   `elixir -e 'Code.require_file("priv/extractors/elixir/json.ex"); IO.puts(FactsExtractor.JSON.encode(%{"b" => 1, "a" => [true, nil, "x\ny"]}))'`
   then
   `elixir -e 'Code.require_file("priv/extractors/elixir/json.ex"); Code.require_file("priv/extractors/elixir/facts.ex"); FactsExtractor.Facts.write("tmp/facts_probe.jsonl", FactsExtractor.Facts.header("/r", "0.1.0"), [FactsExtractor.Facts.phase("source", "ok", nil, %{"unit" => 1})], [], [], [], [], [])'`
   then `head -n 2 tmp/facts_probe.jsonl && rm tmp/facts_probe.jsonl`.

**Validate:** `mix format priv/extractors/elixir/json.ex priv/extractors/elixir/facts.ex && mix credo --strict priv/extractors/elixir/json.ex priv/extractors/elixir/facts.ex`
**Expect:** the two `elixir -e` probes print
`{"a":[true,null,"x\ny"],"b":1}` and a two-line file whose first line
contains `"language":"elixir"` and `"schema_version":1` and whose second
line is the `source` phase record; format and Credo exit 0.
**If it fails:** stop and report with the probe output; a key-order or
escaping mismatch is a Do.1/Do.2 bug in this step's files — fix and probe
again (at most 3 attempts).

### Step 4 — Launcher module and extractor entry skeleton

**Covers:** AC1 (plumbing), AC12 (launcher failure channel)

**Files:**
- create `lib/gamio/extract/elixir.ex`
- create `priv/extractors/elixir/extractor.exs`
- create `test/gamio/extract/elixir_test.exs`

**Do:**
1. Write the test first, in module `Gamio.Extract.ElixirTest`
   (`use ExUnit.Case`, aliases `Gamio.Extract.Elixir`,
   `Gamio.Test.{ElixirProject, Sandbox}`), with helper functions
   `decode_records(path)` (reads the file, splits on `"\n"` with empty
   strings dropped, decodes each line with `Jason.decode!/1`),
   `records_named(records, name)` (filters `"record" == name`), and
   `phases_by_name(records)` (maps phase name to its record), and this
   test:
   - `"run/3 writes a header and skipped phases through the entry skeleton"` —
     generate `single_project` into a tmp root; call
     `Elixir.run(root, Path.join(root, "out.jsonl"))` asserting
     `{:ok, out}`; decode; assert the header map has
     `"language" == "elixir"`, `"extractor" == "gamio-extract-elixir"`,
     `"extractor_version" == "0.1.0"`, `"root" == root`,
     `"toolchain" == %{"elixir" => System.version(), "otp" => otp}` where
     `otp` is `to_string(:erlang.system_info(:otp_release))` computed in
     the test; assert phase names sorted are `["beam", "groups",
     "source"]`, every status is `"skipped"` and every message is
     `"not requested"` (the skeleton state this step ships); assert no
     path matches `priv`-side leftovers by checking
     `Path.wildcard(Path.join(System.tmp_dir!(), "gamio-extract-elixir-*")) == []`.
2. Run `mix test test/gamio/extract/elixir_test.exs`; it fails because
   `Gamio.Extract.Elixir` does not exist. That is the red check.
3. Create `Gamio.Extract.Elixir` in `lib/gamio/extract/elixir.ex`:
   `@moduledoc` explaining it is the built-in extractor's launcher, the
   version attribute `@version Mix.Project.config()[:version]`, one
   `@external_resource` line per file that exists after this step
   (`extractor.exs`, `json.ex`, `facts.ex`), each
   `Path.expand("../../../priv/extractors/elixir/<name>", __DIR__)`; plus
   the module attribute `@sources` holding `{basename,
   File.read!(path)}` pairs for exactly those files (Steps 5–7 each
   append their file to both lists). Public
   function, with `@doc` and
   `@spec run(String.t(), String.t(), keyword()) :: {:ok, String.t()} | {:error, String.t()}`:
   1. Read `opts[:phases]` (list of strings, default
      `["source", "beam", "groups"]`), `opts[:include_deps]` (boolean,
      default `false`), `opts[:timeout]` (seconds, default 600) and
      `opts[:dir]` (sources directory; see rule 5).
   2. The sources directory is `opts[:dir]`, or when absent
      `Path.join(System.tmp_dir!(), "gamio-extract-elixir-" <>
      Integer.to_string(System.unique_integer([:positive, :monotonic])))`.
   3. `File.mkdir_p!` the sources directory (bound to `dir` in code),
      then write every `{basename, content}` of `@sources` into it with
      `File.write!/2`.
   4. Find Mix with `System.find_executable("mix")`; when it returns
      `nil`, return
      `{:error, "The extractor for \"elixir\" needs the mix executable on PATH."}`.
   5. Run, with `cd: root` and `stderr_to_stdout: true`, the argument
      list `["run", "--no-start", "--no-compile",
      Path.join(dir, "extractor.exs"), "--root", root, "--out", out,
      "--phases", Enum.join(phases, ","), "--include-deps",
      to_string(include_deps), "--extractor-version", @version]` inside
      the same `Task.async`/`Task.yield(timeout * 1000)`/
      `Task.shutdown(task, :brutal_kill)` pattern as
      `Gamio.Extract.Runner.run_one/4` (read it in §2.2 and copy the
      pattern). Exit 0 returns `{:ok, out}`; a non-zero exit returns
      `{:error, "The extractor for \"elixir\" (mix) exited with status
      #{status}: #{output_text}"}` where `output_text` trims trailing
      whitespace, cuts at 2000 characters and appends
      `" ... (truncated)"` only when the trimmed output is longer; a
      timeout returns
      `{:error, "The extractor for \"elixir\" (mix) timed out after #{timeout} seconds."}`.
   6. When `opts[:dir]` was not supplied, remove the sources directory
      with `File.rm_rf!/1` on every path (success, launcher error, missing
      Mix). When it was supplied, leave removal to the caller. The
      caller's `out` path is never removed by this module.
4. Create `priv/extractors/elixir/extractor.exs` (the entry skeleton for
   this step):
   1. Parse `System.argv()` as `--key value` pairs into a string-keyed map
      (later steps rely on keys `root`, `out`, `phases`, `include-deps`,
      `extractor-version`).
   2. `Code.require_file("json.ex", __DIR__)` and the same for
      `"facts.ex"`, in that order.
   3. Build the header with `FactsExtractor.Facts.header(root,
      args["extractor-version"])` and three phase records named
      `source`, `beam`, `groups`, each status `"skipped"`, message
      `"not requested"`, counts `%{}`.
   4. Call `FactsExtractor.Facts.write(out, header, phases, [], [], [],
      [], [], [])` (groups, group_edges, units, symbols and unresolved
      all empty in the skeleton). The script prints nothing and exits 0
      by falling off the end.
5. Steps 5–7 replace Do.4's fixed skipped phases with real dispatch; the
   launcher (Do.3) does not change shape again except its embedded-file
   lists.

**Red check:** before Do.3, the Do.1 test fails with an undefined-module
error for `Gamio.Extract.Elixir`.
**Validate:** `mix test test/gamio/extract/elixir_test.exs`
**Expect:** exit 0; 1 test passes. The test runs the real `mix run` in the
target, so a pass proves the `--no-compile` invocation, the embedded
write, and the JSON/header shape together.
**If it fails:** read the assertion diff; if the error is a Mix usage
error naming `--no-compile`, stop and report (the §2.4 risk). If the
error is the launcher's own message, fix Do.3/Do.4 wiring (paths, argv
names) in this step's files only.

### Step 5 — Groups phase

**Covers:** AC4, AC5 (dependency trigger), AC10 (groups half)

**Files:**
- create `priv/extractors/elixir/groups.ex`
- edit `priv/extractors/elixir/extractor.exs` — require and dispatch
- edit `lib/gamio/extract/elixir.ex` — embedded-file lists only
- edit `test/gamio/extract/elixir_test.exs` — add tests

**Do:**
1. Add tests first:
   - `"groups phase records the single application and no edges"` —
     `single_project`, run with `phases: ["groups"]`; assert group
     records equal `[%{"record" => "group", "name" => "sample_app",
     "kind" => "otp_app", "path" => ".", "external" => false}]`,
     group_edge records `[]`, groups phase `%{"status" => "ok",
     "counts" => %{"group" => 1}}`, and source/beam phases still
     `"skipped"`/`"not requested"` at this step.
   - `"groups phase records umbrella children and their dependency edge"` —
     `umbrella_project`, compile it, run `phases: ["groups"]`; assert
     groups equal sample_a (`"path" => "apps/sample_a"`) and sample_b
     (`"apps/sample_b"`), both kind `otp_app`, external `false`; assert
     group_edges equal exactly one record
     `%{"record" => "group_edge", "from" => "sample_b", "to" => "sample_a",
     "kind" => "dependency"}` and no `in_umbrella` record (the generated
     umbrella root declares no `app:`).
   - `"an unrecorded dependency is unresolved and recorded groups exclude it"` —
     `path_dep_project`, run `phases: ["groups"]` with defaults; assert
     groups are only `sample_app` and unresolved records equal exactly
     `[%{"record" => "unresolved", "phase" => "groups", "ref" =>
     "dep_app", "reason" => "dependency group \"dep_app\" is not recorded; run collect with --include-deps to record it", "file" => "mix.exs", "line" => nil}]`
     (written with a `~s{...}` sigil). Run again with
     `include_deps: true` into a second out file; assert a `dep_app`
     group with `"external" => true` and `"path" => "dep_app"`, a
     `sample_app -> dep_app` dependency edge, and no unresolved records.
2. Run the test file; the three new tests fail (groups phase still
   skipped). Red check.
3. Create `FactsExtractor.Groups` (`@moduledoc false`) with one public
   function `@spec collect(String.t(), boolean()) :: {map(), [map()],
   [map()], [map()]}` returning `{internal, group_records,
   group_edge_records, unresolved_records}`. `internal` is a map with
   key `"groups"` holding a list of internal group maps, each with
   string keys `"name"`, `"path"`, `"external"` (boolean), `"dir"`
   (absolute directory), `"app"` (the Mix app atom's string name, same
   as `"name"` here), `"deps"` (list of dependency name strings in
   declaration order) and `"elixirc_paths"` (list of strings or `nil`).
   Numbered behaviour:
   1. Read the root project with `Mix.Project.config/0`: `app`, `deps`,
      `elixirc_paths`, and `Mix.Project.apps_paths/0` (a map from app
      atom to path) and `Mix.Project.deps_paths/0` (app atom to path).
   2. Own groups: when the root config has an `app`, one group named by
      it at path `"."`, dir `root`, external `false`. For each
      `apps_paths` entry (sorted by app name), read the child config with
      `Mix.Project.in_project(app_atom, child_dir, fn _ ->
      Mix.Project.config() end)` where `child_dir` is the entry path
      expanded against `root`; the group name is the app atom's string,
      path is the entry path made relative to `root`, external `false`.
      When `apps_paths` is empty there are no child groups.
   3. Dependency groups, only when the second argument is `true`: the
      declared dependency names are the union, in first-seen order, of
      every own group's `deps` names. For each name, the group path is
      `Mix.Project.deps_paths/0`'s path for that app (falling back to
      `"deps/" <> name` when absent), expanded against `root` and made
      relative to `root` when the expansion is inside `root`, else the
      expansion as-is; external `true`; dir is that expansion; a
      dependency group's own `deps` and `elixirc_paths` are read with
      `Mix.Project.in_project/3` when its directory contains a
      `mix.exs`, and are `[]` and `nil` when it does not. Its `deps`
      names do not add further groups (one level only).
   4. Group records: one per group above, `"record" => "group"`,
      `"kind" => "otp_app"`, with the group's name, path and external.
   5. Group edges: for each child group when a root group exists, one
      record `child -> root` of kind `"in_umbrella"` (the generated
      umbrella fixture has no root group, so its tests see none). For
      each own group and each of its dependency names: when a group with
      that name is in the recorded set, one record `group -> dep` of
      kind `"dependency"`; when it is not, no edge and instead one
      unresolved record (rule 6). Duplicate edges collapse in
      `Facts.write/8`.
   6. Unresolved records (rule 5's missing branch): `"record" =>
      "unresolved"`, `"phase" => "groups"`, `"ref" => dep_name`,
      `"reason" => "dependency group \"#{dep_name}\" is not recorded;
      run collect with --include-deps to record it"`, `"file"` is the
      owning app's mix.exs path relative to root (`"mix.exs"` for the
      root group, `"apps/<app>/mix.exs"` for a child), `"line" => nil`.
4. Edit the entry script: after the json/facts requires, add
   `Code.require_file("groups.ex", __DIR__)`; keep the header build;
   replace the three fixed skipped phases with dispatch in which the
   `groups` phase runs `FactsExtractor.Groups.collect(root,
   include_deps)` when `"groups"` is in the requested set (parsed from
   `args["phases"]` by splitting on `","`), records its counts as
   `%{"group" => length(groups), "group_edge" => length(edges),
   "unresolved" => length(unresolved)}` with status `"ok"` and message
   `nil`, and marks source/beam `"skipped"`/`"not requested"` as before.
   Store the internal map for Steps 6–7 (thread it into variables the
   later dispatch will use; do not change the launcher).
5. Edit the launcher's two embedded-file lists to add `groups.ex` (one
   `@external_resource` line and one `@sources` pair). No other launcher
   change.

**Red check:** before Do.3, the three new tests fail on the skipped
groups phase.
**Validate:** `mix test test/gamio/extract/elixir_test.exs`
**Expect:** exit 0; 4 tests pass (the Step 4 skeleton test now asserts
groups records where it previously read only phases — update its phase
assertions in this step to the dispatched behaviour: with no `phases:`
option the launcher requests all three, so groups is `"ok"` and
source/beam remain `"skipped"`; rename the test to
`"run/3 writes a header, groups records and skipped later phases through the entry"`).
**If it fails:** the likeliest cause is an `apps_paths`/`in_project`
return shape differing from Do.3's assumptions on this toolchain; the
failing assertion or Mix error names it. Fix only the reads in
`groups.ex`; if `Mix.Project.in_project` has no 3-arity form on this
toolchain, stop and report that fact instead of inventing a variant.

### Step 6 — Source phase

**Covers:** AC2, AC7 (source half)

**Files:**
- create `priv/extractors/elixir/source.ex`
- edit `priv/extractors/elixir/extractor.exs` — require and dispatch
- edit `lib/gamio/extract/elixir.ex` — embedded-file lists only
- edit `test/gamio/extract/elixir_test.exs` — add tests

**Do:**
1. Add tests first:
   - `"source phase records merged symbols with complexity and doc/spec flags"` —
     `single_project` (not compiled), run with `phases: ["source"]`;
     assert groups phase `"ok"` with message
     `"recorded to support the requested phases"` (Do.4 rule 3), source
     phase `"ok"` with counts `%{"symbol" => 9, "unit" => 6}`, beam phase
     `"skipped"`/`"not requested"`; assert the full sorted symbol record
     list equals these nine maps (every map also carries
     `"record" => "symbol"` and `"specced"` as shown):
     - `create_user`, arity 1, kind `def`, public true,
       `lib/sample_app/accounts.ex`, lines 6–12, loc 7, complexity 2,
       documented true, specced true
     - `validate`, arity 1, kind `def`, public true, accounts, lines
       14–20, loc 6, complexity 1, documented false, specced false
     - `helper`, arity 1, kind `defp`, public false, accounts, lines
       23–25, loc 3, complexity 1, documented false, specced false
     - `normalize`, arity 1, kind `defp`, public false, accounts, lines
       27–29, loc 3, complexity 1, documented false, specced false
     - `greet`, arity 1, kind `def`, public true,
       `lib/sample_app/greeter.ex`, lines 5–7, loc 3, complexity 1,
       documented false, specced true
     - `greet`, arity 2, same fields as greet/1
     - `twice`, arity 1, kind `defmacro`, public true,
       `lib/sample_app/macros.ex`, lines 4–8, loc 5, complexity 1,
       documented false, specced false
     - `insert`, arity 1, kind `def`, public true,
       `lib/sample_app/repo.ex`, lines 7–9, loc 3, complexity 1,
       documented true, specced false
     - `init`, arity 1, kind `def`, public true,
       `lib/sample_app/worker.ex`, lines 7–9, loc 3, complexity 1,
       documented false, specced false

     Assert the unit records equal (name, kind `module`, group
     `sample_app`, file, line 1, loc, documented true, attributes `%{}`):
     `SampleApp` (`lib/sample_app.ex`, loc 3), `SampleApp.Accounts`
     (loc 25), `SampleApp.Greeter` (loc 7), `SampleApp.Macros` (loc 8),
     `SampleApp.Repo` (loc 8), `SampleApp.Worker` (loc 8).
2. Run the test file; the new test fails (source still skipped). Red check.
3. Create `FactsExtractor.Source` (`@moduledoc false`) with one public
   function `@spec collect(String.t(), map()) :: {[map()], [map()],
   [map()]}` returning `{units, symbols, unresolved}` (`units` and
   `symbols` are record maps; `unresolved` uses phase `"source"`).
   Numbered behaviour:
   1. For each internal group (from Step 5) in name order, take its
      `"elixirc_paths"` (default `["lib"]` when `nil`), expand each entry
      against the group `"dir"`, and collect `**/*.ex` files under each,
      sorted. A file's record path is `Path.relative_to(file, root)`.
   2. Read each file once; keep its lines (`String.split(content, "\n")`)
      for loc counting. Parse with
      `Code.string_to_quoted(content, static_atoms_encoder: fn token, _meta -> {:ok, token} end, token_metadata: true)`.
      On `{:error, {meta, message, _}}` emit unresolved with
      `"ref"` = relative path, `"reason" => "cannot parse: " <> message`
      (first line only), `"file"` = relative path, `"line" => meta[:line]`,
      and continue with the next file.
   3. Walk top-level statements. A module-forming statement is
      `{:defmodule, _, [alias_ast, [do: body]]}` (kind `"module"`),
      `{:defprotocol, _, [alias_ast, [do: body]]}` (kind `"protocol"`),
      or `{:defimpl, _, [protocol_ast, [for: impl_ast, do: body]]}` (kind
      `"impl"`, name = protocol name <> `"."` <> impl name). Names come
      from `{:__aliases__, _, parts}` joined with `"."` (the static
      encoder leaves parts as strings); a name nested inside another
      module-forming statement is prefixed with the outer full name.
      Every other top-level statement is ignored.
   4. Inside a module body, statements are the `do` value normalised to a
      list (nil to `[]`, a block to its expressions, one expression to
      `[expr]`). Scan them in order tracking pending `@doc` and `@spec`:
      an attribute statement `{:@, _, [{name, _, args}]}` with name
      `"doc"` sets pending documented (true when its first argument is a
      binary, false when it is `false` or `"false"`); name `"spec"` sets
      pending specced true (any argument form); every other attribute
      leaves both pending values unchanged.
   5. A definition statement head is one of `def`, `defp`, `defmacro`,
      `defmacrop`. Normalise its arguments: when the first argument is a
      `{:when, _, [call | _guards]}` node, the call is that node's first
      element, else the first argument. The call is
      `{function_name, _, params}` with the name as a string (static
      encoder) and `params` either `nil` (arity 0) or a list. The
      remaining arguments end with a keyword list that may carry `do:`,
      `rescue:`, `catch:`, `else:`, `after:` bodies; a statement with no
      `do:` body is a function head.
   6. Group definition statements by `{name, kind}` in encounter order.
      The documentation/spec flags of a group come from the pending
      values captured at its first statement (rule 4 clears both pending
      values after assigning them to a new group; a later clause of the
      same group ignores pending values). Expanded arities come from the
      group's first statement only: required = params that are not
      `{:\\, _, _}` nodes, total = length of params (`nil` params count
      as 0), arities = every integer from required to total inclusive.
      Emit one symbol record per expanded arity. Its `"public"` is true
      for `def`/`defmacro`, false otherwise. Its `"line_start"` is the
      smallest statement line meta in the group; `"line_end"` is the
      largest end line, where a statement's end line is its meta
      `:end_line` when present, else the largest `:line` or `:end_line`
      anywhere in that statement's subtree (found by `Macro.prewalk/2`).
      `"loc"` sums, over the group's statements, the non-blank,
      non-comment-only lines (a line whose trimmed form is `""` or starts
      with `"#"`) inside each statement's first-to-last line span of its
      file. `"complexity"` is `1` plus the sum over statements of the
      decision count in rule 7, counted over the whole statement node.
   7. Decision count, by `Macro.prewalk/2` over the statement node,
      accumulating: `{:if, _, _}` +1; `{:unless, _, _}` +1;
      `{:case, _, [_, [do: clauses]]}` + the number of clauses in the
      normalised clause list; `{:cond, _, [[do: clauses]]}` + clause
      count; `{:&&, _, _}`, `{:||, _, _}`, `{:and, _, _}`, `{:or, _, _}`
      +1 each; a keyword `rescue:` or `catch:` body list belonging to a
      definition + its clause count (count the keyword entries when the
      walk visits the definition node, reading its trailing keyword
      list); `{:for, _, [generators, _]}` + the number of generator-list
      entries that are not `{:<-, _, _}` nodes (filters);
      `{:with, _, args}` + the number of clauses in its `else:` body, or
      0 when there is no `else:`; `{:fn, _, clauses}` + max(count - 1, 0).
      Every other node +0. Walk continues into children after counting
      a node, so nested decisions inside a counted construct also count.
   8. Unit record per module name: `"kind"` from rule 3, `"group"` the
      owning internal group's name, `"file"` the relative path when every
      module-forming statement for that name sits in one file else `nil`,
      `"line"` the first statement's line in that file else `nil`,
      `"loc"` the sum over its statements of non-blank/non-comment lines
      in each statement span, `"documented"` true when any statement's
      `@moduledoc` argument is a binary (false/`"false"`/absent = false),
      `"attributes" => %{}`. The same symbol (unit, name, arity, kind)
      from two files merges: first file in sorted order keeps `"file"`,
      `"line_start"` and `"line_end"`; `loc` and complexity sum;
      documented/specced are true when any contributing clause has them.
4. Entry dispatch: add `Code.require_file("source.ex", __DIR__)`. Parsed
   requested phases come from `args["phases"]` split on `","`. The
   internal groups collection runs whenever the requested set contains
   `"source"` or `"beam"` or `"groups"`. Phase records:
   - groups: when `"groups"` was requested, status `"ok"`, message
     `nil`; when it ran only to support source/beam, status `"ok"`,
     message `"recorded to support the requested phases"`; counts from
     its records either way. When requested set is only `"beam"` or only
     `"source"`, groups records are written and counted (units name
     their group; omitting them would make the facts file unloadable).
   - source: when requested and groups did not fail, run
     `FactsExtractor.Source.collect(root, internal)` and bind its three
     returns to script-level variables named `source_units`,
     `source_symbols` and `source_unresolved` (Step 7 reads
     `source_units`); status `"ok"`, message `nil`, counts
     `%{"unit" => n_units, "symbol" => n_symbols,
     "unresolved" => n_unresolved}` (include `"unresolved"` only when
     greater than 0). When not requested: `"skipped"`, `"not requested"`,
     counts `%{}`, and `source_units` is `[]`.
   - beam stays `"skipped"`/`"not requested"` in this step.
   - When the groups collection raises (see Step 4's rescue rule in
     Do.5), groups is `"failed"` with the exception message, source and
     beam (requested or not) are `"skipped"` with message
     `"groups phase failed"`, counts `%{}`, and no unit/symbol records
     are written.
5. Rescue rule (applies from this step on; Step 7's beam dispatch uses
   the same shape): each phase's call site in the entry script is wrapped
   in `try ... rescue error ->` producing a failed phase record with
   message `Exception.message(error)` and empty outputs for that phase,
   and the script still writes the facts file and exits 0. Later phases
   that need a failed phase's internal data follow rule 4's groups
   example (recorded skipped). The launcher, facts, json and groups
   files do not gain rescues.
6. Edit the launcher's embedded-file lists to add `source.ex`. No other
   launcher change. Also update the Step 4 skeleton test's groups
   assertions if it reads phases: with default phases, groups is `"ok"`,
   source still `"skipped"` at this step; keep the test name from Step 5.

**Red check:** before Do.3, the new test fails because source records are
absent.
**Validate:** `mix test test/gamio/extract/elixir_test.exs`
**Expect:** exit 0; 5 tests pass, including exact line spans — this step
proves the rule-6 end-line algorithm against the fixture.
**If it fails:** diff the symbol list first. A span-only mismatch (start
or end lines off, everything else equal) means the end-line rule in Do.3.6
did not recover the `end` line on this toolchain: stop and report the
actual meta the parser produced for the `create_user` statement
(reproduce with `elixir -e` calling `Code.string_to_quoted/2` with the
Do.3.2 options) instead of adjusting expected lines.

### Step 7 — Beam phase

**Covers:** AC3, AC7

**Files:**
- create `priv/extractors/elixir/beam.ex`
- edit `priv/extractors/elixir/extractor.exs` — require and dispatch
- edit `lib/gamio/extract/elixir.ex` — embedded-file lists only
- edit `test/gamio/extract/elixir_test.exs` — add tests

**Do:**
1. Add tests first:
   - `"beam phase writes behaviours, struct and exports"` —
     `single_project`, `compile_project`, run with
     `phases: ["beam"]`; assert no symbol records; assert by unit name:
     `SampleApp.Repo` attributes `"struct" == true`,
     `"behaviours" == []`, `"insert/1"` in exports;
     `SampleApp.Worker` `"behaviours" == ["GenServer"]`,
     `"struct" == false`, `"init/1"` in exports;
     `SampleApp.Accounts` `"struct" == false`, `"behaviours" == []`;
     beam phase `"ok"` with counts `%{"unit" => 6}` (the six compiled
     modules). Beam-only units also carry `"loc" == 0` and `"line" ==
     nil` in this mode because no source ran.
   - `"beam phase creates a unit for a compiled module whose source is gone"` —
     `single_project`, `compile_project`, delete
     `lib/sample_app/macros.ex`, run `phases: ["beam"]`; assert a
     `SampleApp.Macros` unit exists with `"file" ==
     "lib/sample_app/macros.ex"`, `"line" == nil`, `"loc" == 0`,
     `"documented" == true`, group `sample_app`.
   - `"an uncompiled project skips the beam phase and still records source"` —
     `single_project` without compiling, run with
     `phases: ["source", "beam"]`; assert beam phase equals status
     `"skipped"`, message `"compiled files are missing"`, counts `%{}`;
     assert 6 units and 9 symbols from source.
2. Run the test file; the new tests fail (beam still skipped). Red check.
3. Create `FactsExtractor.Beam` (`@moduledoc false`) with one public
   function `@spec collect(String.t(), map(), [map()]) :: {[map()],
   non_neg_integer(), [map()]}` taking `(root, internal_groups,
   source_units)` and returning `{final_units, touched_count,
   unresolved}`. Numbered behaviour:
   1. Beam files: for each internal group in name order,
      `Path.wildcard(Path.join([root, "_build", "*", "lib", group_name,
      "ebin", "*.beam"]))`, all sorted together. When the combined list
      is empty, the entry (Do.4) records the phase skipped instead of
      calling this function — this function assumes at least one file.
   2. For each beam path in sorted order, call
      `:beam_lib.chunks(String.to_charlist(path), [:attributes, :exports,
      :compile_info])`. On `{:error, _, reason}` emit unresolved with
      `"phase" => "beam"`, `"ref"` = beam path relative to root,
      `"reason" => "cannot read beam file: " <> inspect(reason)`,
      `"file"` = that relative path, `"line" => nil`, and continue.
   3. On `{:ok, {module_atom, chunks}}`: the module name is
      `Atom.to_string(module_atom)` with a leading `"Elixir."` removed
      when present. Behaviours are `Keyword.get(chunks[:attributes],
      :behaviour, [])` mapped through the same atom-to-string rule and
      sorted. Exports are the `chunks[:exports]` list of
      `{name_atom, arity}` mapped to `"#{name}/#{arity}"` strings
      (name via `Atom.to_string/1`) and sorted. `"struct"` is true
      exactly when a `"__struct__/0"` string is among the exports
      (before sorting). Attributes map:
      `%{"behaviours" => behaviours, "struct" => struct_bool,
      "exports" => exports}`.
   4. Deduplicate by module name: the first beam in sorted order wins;
      later beams naming an already-seen module are ignored entirely
      (no second unit, no unresolved).
   5. Merge into a source unit of the same name when one exists: replace
      its `"attributes"` with the beam attributes map, keep every other
      field. Otherwise create a unit: `"kind"` is `"protocol"` when
      `"__protocol__/1"` is among the exports, else `"module"`;
      `"group"` is the name of the internal group whose ebin directory
      held the file; `"file"` is the `compile_info` `:source` value
      (a charlist) converted with `to_string/1`, expanded, and made
      relative to root when inside root, else `nil`; `"line" => nil`;
      `"loc" => 0`; `"documented"` by rule 6; `"attributes"` as above.
   6. Documented by docs chunk: call `Code.fetch_docs(path)`; true
      exactly when it returns `{:docs, docs}` and
      `Map.get(docs, :module)` is a tuple whose second element is a
      binary; false on every other result (including any error tuple).
      `Code.fetch_docs/1` accepts a `.beam` path and loads no code.
   7. `touched_count` counts merged plus created units.
4. Entry dispatch: add `Code.require_file("beam.ex", __DIR__)`. After the
   source call, when `"beam"` is requested and groups did not fail:
   compute the beam file list by the Do.3.1 rule in the entry (same
   wildcard expression); when it is empty, record beam `"skipped"` /
   `"compiled files are missing"` / `%{}` and write no beam units; else
   call `FactsExtractor.Beam.collect(root, internal, source_units)`
   (source_units is `[]` when source was not requested), set the final
   unit list to its return, record beam `"ok"` / `nil` / counts
   `%{"unit" => touched}` plus `"unresolved"` when greater than 0. When
   `"beam"` is not requested: `"skipped"` / `"not requested"` / `%{}`.
   The written units are the beam-returned list (source units enriched,
   or beam-created when source did not run). Wrap the beam call in the
   Step 6 rescue rule.
5. Edit the launcher's embedded-file lists to add `beam.ex`. No other
   launcher change.

**Red check:** before Do.3, the three new tests fail (beam skipped or
missing attributes).
**Validate:** `mix test test/gamio/extract/elixir_test.exs`
**Expect:** exit 0; 8 tests pass.
**If it fails:** if a chunk name in Do.3.2 is wrong for this OTP, the
`:beam_lib.chunks/2` result in the failure shows the available chunk
shape — fix the call in `beam.ex` only, and only to the documented chunk
names (`:attributes`, `:exports`, `:compile_info`). If
`Code.fetch_docs/1` returns a shape the rule-6 reader misjudges, stop and
report the returned shape for the macros fixture beam.

### Step 8 — Golden file, determinism, unchanged-target and parse tests

**Covers:** AC6, AC9, AC5 (parse trigger)

**Files:**
- create `test/golden/elixir_single.jsonl`
- edit `test/gamio/extract/elixir_test.exs` — add tests and helpers

**Do:**
1. Add helpers to the test module: `normalize(records)` maps each decoded
   record; for the header record it replaces `"root"` with
   `"/fixture/root"`, `"toolchain"` with
   `%{"elixir" => "0.0.0", "otp" => "0"}`, and `"created_at"` with
   `"2000-01-01T00:00:00Z"`; every other record passes through unchanged.
   `hash_files(root, relatives)` returns a map from relative path to
   `:crypto.hash(:sha256, File.read!(path)) |> Base.encode16()`.
2. Add tests:
   - `"extracting twice matches apart from created_at and the golden file"` —
     `single_project`, `compile_project`, run default phases to
     `out1.jsonl` and `out2.jsonl`; decode both; assert
     `delete_created_at(decoded1) == delete_created_at(decoded2)` where
     the helper deletes only `"created_at"` from each header; assert
     `normalize(decoded1)` equals the decoded lines of
     `test/golden/elixir_single.jsonl` read via
     `Path.expand("test/golden/elixir_single.jsonl")`.
   - `"the target's mix.exs, sources and mix.lock are unchanged by a run"` —
     `single_project`; hash `["mix.exs", "mix.lock", "config/config.exs",
     "lib/sample_app.ex", "lib/sample_app/accounts.ex",
     "lib/sample_app/greeter.ex", "lib/sample_app/macros.ex",
     "lib/sample_app/repo.ex", "lib/sample_app/worker.ex"]`; run default
     phases; assert the hashes after equal the hashes before.
   - `"an unparsable source file is unresolved and other files still record"` —
     `single_project`, then write
     `lib/sample_app/broken.ex` with content
     `"defmodule SampleApp.Broken do\n  def broken( do\n"`; run
     `phases: ["source"]`; assert exactly one unresolved record with
     `"phase" => "source"`, `"ref" => "lib/sample_app/broken.ex"`,
     `"file" => "lib/sample_app/broken.ex"`, a non-nil `"line"`, and
     `"reason"` starting with `"cannot parse"` (assert with
     `String.starts_with?/2`, since the parser's wording is the
     toolchain's); assert 6 units still recorded. This works because
     the launcher passes `--no-compile`: Mix never compiles the broken
     file, the extractor's own parser is the first to read it.
3. Generate the golden file now, from the implementation built in
   Steps 4–7. `mix run -e` cannot be used for this in the Gamio repo:
   test support is loaded only under `mix test`. The route is a scratch
   probe test, created in this step only and deleted in Do.3.4:
   1. Create `test/gamio/extract/golden_probe_test.exs` with module
      `Gamio.Extract.GoldenProbeTest` containing its own private
      `normalize/1` implementing Do.1's replacement rules in full, and
      one test `"generates the golden file"`: build a compiled
      `single_project` in a tmp root, run
      `Gamio.Extract.Elixir.run(root, out)` with default phases, decode
      the records, map `normalize/1` over them, encode each with
      `Jason.encode!/1`, join with `"\n"`, append a trailing `"\n"`,
      and write the result to
      `Path.expand("test/golden/elixir_single.jsonl")`; assert the file
      exists afterwards.
   2. Run `mix test test/gamio/extract/golden_probe_test.exs` once.
   3. Add four assertions to the probe test — decoding the golden file
      it just wrote shows units 6, symbols 9, one group, no group_edges,
      and three phases all `"ok"` — and re-run it once. When any count
      differs, stop: a Step 5–7 bug, not a golden problem.
   4. Delete `test/gamio/extract/golden_probe_test.exs`. The golden file
      stays. The exact-record tests of Steps 5–7 pin correctness; this
      file pins regression shape, including beam export lists this plan
      cannot enumerate in advance.
4. Delete nothing else. The golden file is a committed fixture from this
   step on; regenerating it later is a deliberate change to this file.

**Red check:** before Do.3, the golden test fails because
`test/golden/elixir_single.jsonl` does not exist.
**Validate:** `mix test test/gamio/extract/elixir_test.exs && git status --short test/golden/elixir_single.jsonl`
**Expect:** exit 0; 11 tests pass; git status prints the golden path as a
new file (nothing else under `test/golden/` changed).
**If it fails:** on a golden mismatch, read the diff line by line before
touching anything: if the differing record is a beam `exports` list, the
generated toolchain's beam shape differs from the machine that generated
the golden — regenerate only via Do.3's probe route and re-run, and say
so in the step report. A mismatch in any source or groups record is a
Step 5–7 bug.

### Step 9 — Collect integration: options, built-in branch, test updates

**Covers:** AC1, AC5 (collect counts), AC10, AC11, AC12

**Files:**
- edit `lib/gamio/commands/collect.ex`
- edit `test/gamio/commands/collect_test.exs`

**Do:**
1. Update the existing elixir-via-PATH tests first (they break once
   elixir is built in), exactly as follows; no assertion about stores,
   counts of the hand fixture, or messages changes except where a
   language name in the expected string changes from `"elixir"` to
   `"go"`:
   - `"looks for gamio-extract-elixir for a mix.exs and stores the run when it exits 0"`:
     rename to
     `"collect runs the built-in elixir extractor on a generated project and stores the run"`;
     body becomes: `ElixirProject.single_project(root)`,
     `ElixirProject.compile_project(root)`, `ElixirProject.track(root)`,
     then `call(root)` with no PATH manipulation; assert
     `{:ok, %{data: data}}`, `data["run_id"] == 1`,
     `data["counts"] == %{"phase" => 3, "edge_kind" => 0, "group" => 1,
     "group_edge" => 0, "unit" => 6, "symbol" => 9, "edge" => 0,
     "unresolved" => 0}`, every source phase status `"ok"`, and
     `File.exists?(Path.join(root, ".gamio/facts.db"))`. Add aliases
     `Gamio.Test.ElixirProject` to the test module header (the existing
     `Sandbox` alias stays). Delete this test's `bin`/`with_path` setup.
   - `"fails with the captured output when the extractor exits non-zero and stores nothing"`:
     the fake executable is a PATH extractor only for external
     languages now; switch its marker file from `mix.exs` to `go.mod`
     (content `"module sample\n"`), the fake name from
     `gamio-extract-elixir` to `gamio-extract-go`, and the expected
     message language from `"elixir"` to `"go"` (the exe path in the
     message is the returned `exe` variable, unchanged).
   - `"writes the store under the root by default and honors --db"`,
     `"creates .gamio/.gitignore and keeps git status clean"`, and
     `"a phase reported failed rejects the collect"`: switch each from
     the `mix.exs` + `gamio-extract-elixir` fake to `go.mod` +
     `gamio-extract-go` fake, keeping every assertion identical
     (including the failed-phase message, which names the fixture's
     `beam` phase, not a language).
   - `"fails whole when one language has no extractor"`: remove the fake
     `gamio-extract-elixir` executable and its `bin` setup; keep the
     `mix.exs` + `go.mod` markers, `track(root)`, and the assertion that
     the error names `gamio-extract-go` (elixir now resolves built-in,
     so only go is missing).
   - `"refuses a dirty tree and runs no extractor"`: unchanged (its fake
     elixir executable becomes inert; the assertion is the dirty-tree
     message).
2. Add new tests to `CollectTest` (same helpers: `call/2` gains use via
   its `opts` argument, e.g. `call(root, %{"phases" => "source"})`):
   - `"collect stores an umbrella project's groups"` — `umbrella_project`,
     `compile_project`, `track`; assert counts `"group" == 2`,
     `"group_edge" == 1`, `"unit" == 2`, `"symbol" == 2`.
   - `"phases source records the other phases skipped and stores the run"` —
     `single_project`, `track` (no compile); call with
     `%{"phases" => "source"}`; assert `{:ok, %{data: data}}`, the
     source's phases by name: `groups` ok (message
     `"recorded to support the requested phases"`), `source` ok,
     `beam` `"skipped"` with `"not requested"`; counts `"group" == 1`,
     `"unit" == 6`, `"symbol" == 9`.
   - `"an unknown or duplicate phase fails naming the valid phases"` —
     single tracked project; for each of `%{"phases" => "xref"}`,
     `%{"phases" => "source,source"}`, `%{"phases" => ""}` assert the
     error equals the Do.4 phase message with that value interpolated,
     and refute the db file.
   - `"a bad include-deps value fails naming true or false"` — call with
     `%{"include-deps" => "yes"}`; assert the Do.4 message; refute db.
   - `"phases on a mixed-language project fails naming the languages"` —
     tracked root with dummy `mix.exs` and `go.mod`; call with
     `%{"phases" => "source"}`; assert the Do.4 mixed message with
     languages `elixir, go`; refute db.
   - `"a runtime.exs needing a missing env var fails naming the variable"` —
     `runtime_project`, `track`; `System.delete_env("GAMIO_TEST_MISSING_ENV")`
     with `on_exit` restoring the prior value (nil-safe: capture
     `System.get_env/1` first, restore with `put_env` or `delete_env`);
     assert `{:error, message}`, `String.contains?(message,
     "GAMIO_TEST_MISSING_ENV")`, and `String.contains?(message,
     "\"elixir\"")`; refute the db file.
   - `"dependency facts are excluded by default and recorded with include-deps"` —
     `path_dep_project`, `compile_project`, `track`; default call
     asserts counts `"group" == 1`, `"unresolved" == 1`, `"unit" == 6`;
     second call with `%{"include-deps" => "true"}` into a `--db` in a
     second tmp dir asserts `"group" == 2`, `"group_edge" == 1`,
     `"unresolved" == 0`, `"unit" == 7`, `"symbol" == 10`.
3. Run `mix test test/gamio/commands/collect_test.exs`; the updated and
   new tests fail against the current collect (PATH lookup for elixir,
   unknown options). Red check.
4. Edit `lib/gamio/commands/collect.ex`:
   1. `Options.validate(opts, "collect", ["root", "language", "db",
      "phases", "include-deps"])`.
   2. After validation and the no-args check, parse options before
      `ensure_clean`, in this order inside the existing `with`:
      `{:ok, include_deps, include_deps_given?}` from
      `parse_include_deps(opts)`, then
      `{:ok, phases, phases_given?}` from `parse_phases(opts)`. Private
      helpers:
      - `parse_include_deps/1`: no `"include-deps"` key →
        `{:ok, false, false}`; `"true"` → `{:ok, true, true}`;
        `"false"` → `{:ok, false, true}`; any other value →
        `{:error, "Option --include-deps needs \"true\" or \"false\", got \"#{value}\"."}`.
      - `parse_phases/1`: no `"phases"` key →
        `{:ok, ["source", "beam", "groups"], false}`; otherwise split
        the value on `","`, trim each segment with `String.trim/1`, and
        accept only a non-empty list with no empty segment, no segment
        outside `["source", "beam", "groups"]`, and no duplicate;
        accepted → `{:ok, segments, true}` (order preserved); rejected →
        `{:error, "Option --phases needs a comma-separated subset of source, beam, groups, got \"#{value}\"."}`.
   3. After `Gamio.Extract.detect/2`, apply the mixed-language rule:
      when `(phases_given? or include_deps == true)` and
      `languages != ["elixir"]`, return
      `{:error, "Options --phases and --include-deps apply only to elixir, but the detected languages are #{Enum.join(languages, ", ")}."}`
      before resolving or running any extractor.
   4. Resolution and running: external pairs come from the existing
      `resolve/1` applied to `Enum.reject(languages, &(&1 == "elixir"))`.
      Call `Runner.start(external_pairs, root)` exactly as now (it
      creates the facts directory even for an empty list). Then, when
      `"elixir"` is among `languages`, call
      `Gamio.Extract.Elixir.run(root, Path.join(dir, "elixir.jsonl"),
      phases: phases, include_deps: include_deps)`; on
      `{:error, message}` remove the directory with
      `Runner.cleanup(dir)` and return that error; on
      `{:ok, _}` put `"elixir" => out_path` into the paths map. The
      existing `continue/6` path (read, reject failed phases, store,
      remove the directory) is unchanged for the merged paths map.
   5. `Gamio.Extract.executable/1` and `Gamio.Extract.Runner` gain no
      changes in this step.
5. Add a `@doc` sentence to the collect moduledoc/run doc stating elixir
   runs built in and the two options apply to it (one sentence; no other
   doc changes).

**Red check:** before Do.4, the Do.1-updated and Do.2 tests fail.
**Validate:** `mix test test/gamio/commands/collect_test.exs`
**Expect:** exit 0; all tests in the file pass (existing go-fake tests,
the rewritten builtin test, and the seven new tests).
**If it fails:** a leftover PATH-elixir assumption shows as a Mix error
from the dummy `mix.exs` in a test Do.1 missed — find it by the test name
in the failure and apply the same go-fake switch the step lists; do not
change collect to look up `gamio-extract-elixir` again.

### Step 10 — Format and lint the extractor sources

**Covers:** AC8 (local gates)

**Files:**
- edit `priv/extractors/elixir/extractor.exs`
- edit `priv/extractors/elixir/json.ex`
- edit `priv/extractors/elixir/facts.ex`
- edit `priv/extractors/elixir/groups.ex`
- edit `priv/extractors/elixir/source.ex`
- edit `priv/extractors/elixir/beam.ex`

**Do:**
1. Run `mix format` on exactly these paths plus
   `lib/gamio/extract/elixir.ex test/support/elixir_project.ex
   test/gamio/extract/elixir_test.exs test/support/elixir_project_test.exs
   test/gamio/commands/collect_test.exs lib/gamio/commands/collect.ex`.
2. Run `mix credo --strict`. Fix every violation it reports by editing
   code in the files above (module docs are already `@moduledoc false`;
   the entry script's violations are fixed by restructuring its top-level
   code into the smallest module-level functions the file needs, still
   executed top to bottom when the script runs). Do not edit
   `.credo.exs` checks, do not disable a check inline, and do not exclude
   a path. When a violation cannot be fixed under those rules, stop and
   report the violation text and file instead of working around it.
3. Re-run the three extractor/collect test files after any edit.

**Validate:** `mix format --check-formatted && mix credo --strict && mix compile --warnings-as-errors && mix test test/gamio/extract/elixir_test.exs test/gamio/commands/collect_test.exs test/support/elixir_project_test.exs`
**Expect:** exit 0 on every command; Credo reports no violations (the
priv paths are included per Step 1); all named test files pass.
**If it fails:** stop and report the first Credo violation verbatim if it
is in `priv/`; a format failure after Do.1 means a file outside Do.1's
list changed formatting — name it in the report.

### Step 11 — Update architecture.md

**Covers:** docs

**Files:**
- edit `.opencode/docs/architecture.md`

**Do:**
1. In the §1 current-state table, replace the row
   `| Elixir extractor (source, BEAM and app phases) | not started |` with
   `| Elixir extractor (source, BEAM and app phases) | built |`.
2. In the §6 command-surface table, in the `collect` row's key-parameters
   cell, replace the text
   `` `phases` and `include_deps` arrive with feature 002 `` with
   `` `phases` (default `source,beam,groups`), `include_deps` (default `false`); both apply to elixir only ``.
3. Change nothing else in the file. In particular the §3 extractor
   entries, §5 extractor notes and §7 testing rows already describe this
   feature's target state, and §2/§7 suite counts are updated by
   feature 001's own closing step, not here.

**Validate:** `grep -n "Elixir extractor (source, BEAM and app phases) | built" .opencode/docs/architecture.md && grep -n "both apply to elixir only" .opencode/docs/architecture.md`
**Expect:** both greps print their lines.
**If it fails:** stop and report; do not reword the rows beyond Do.1–Do.2.

## 5. Final validation

Run every check in order after the last step. All must pass. Paste the
summary line of each.

| # | Command | Expect |
| --- | --- | --- |
| 1 | `mix format --check-formatted` | exit 0 |
| 2 | `mix credo --strict` | exit 0, no violations |
| 3 | `mix compile --warnings-as-errors` | exit 0 |
| 4 | `mix test` | exit 0, 0 failures |
| 5 | `mix test --cover` | prints a `Total` line at least the baseline recorded in Preconditions (read the `Total` line; the exit status follows ExUnit's 90% threshold rule in architecture §7) |
| 6 | `mix escript.build` | exit 0, `./gamio` exists |
| 7 | `./gamio __no_such_command__` | exit 1, one JSON document with `"ok":false` |
| 8 | `mix docs` | exit 0 |
| 9 | `grep -rn "IO.puts" lib priv/extractors` | no lines |
| 10 | `grep -rn "to_atom" lib priv test/support` | no lines |
| 11 | `grep -rn "Mix.Dep" lib priv` | no lines |

Acceptance criteria. Each one must be proven by a check that passed. Same
mapping as the product doc §3, with the exact commands.

| AC | Proven by | Command | Expect |
| --- | --- | --- | --- |
| AC1 | `Gamio.Commands.CollectTest` "collect runs the built-in elixir extractor on a generated project and stores the run" and "collect stores an umbrella project's groups" | `mix test test/gamio/commands/collect_test.exs` | exit 0 |
| AC2 | `Gamio.Extract.ElixirTest` "source phase records merged symbols with complexity and doc/spec flags" | `mix test test/gamio/extract/elixir_test.exs` | exit 0 |
| AC3 | `Gamio.Extract.ElixirTest` "beam phase writes behaviours, struct and exports" and "beam phase creates a unit for a compiled module whose source is gone" | `mix test test/gamio/extract/elixir_test.exs` | exit 0 |
| AC4 | `Gamio.Extract.ElixirTest` "groups phase records umbrella children and their dependency edge" | `mix test test/gamio/extract/elixir_test.exs` | exit 0 |
| AC5 | `Gamio.Extract.ElixirTest` "an unrecorded dependency is unresolved and recorded groups exclude it" and "an unparsable source file is unresolved and other files still record", plus collect counts in "dependency facts are excluded by default and recorded with include-deps" | `mix test test/gamio/extract/elixir_test.exs test/gamio/commands/collect_test.exs` | exit 0 |
| AC6 | `Gamio.Extract.ElixirTest` "extracting twice matches apart from created_at and the golden file" | `mix test test/gamio/extract/elixir_test.exs` | exit 0 |
| AC7 | `Gamio.Extract.ElixirTest` "an uncompiled project skips the beam phase and still records source" | `mix test test/gamio/extract/elixir_test.exs` | exit 0 |
| AC8 | Full suite on CI rows 1.17.3, 1.18.6, 1.19.7, 1.20.5 — each row runs `mix test` via `.github/workflows/ci.yml`, and the extractor tests in that suite run the extractor for real; `mix.exs` is not edited by any step of this build (no step lists it under Files), so the target gains no dependency from Gamio's side | `mix test` | exit 0 on the local row; exit 0 on each CI row (the same command in CI is the check for the other three rows) |
| AC9 | `Gamio.Extract.ElixirTest` "the target's mix.exs, sources and mix.lock are unchanged by a run" | `mix test test/gamio/extract/elixir_test.exs` | exit 0 |
| AC10 | `Gamio.Extract.ElixirTest` include-deps group assertions and `Gamio.Commands.CollectTest` "dependency facts are excluded by default and recorded with include-deps" | `mix test test/gamio/extract/elixir_test.exs test/gamio/commands/collect_test.exs` | exit 0 |
| AC11 | `Gamio.Commands.CollectTest` "phases source records the other phases skipped and stores the run" and "an unknown or duplicate phase fails naming the valid phases" | `mix test test/gamio/commands/collect_test.exs` | exit 0 |
| AC12 | `Gamio.Commands.CollectTest` "a runtime.exs needing a missing env var fails naming the variable" | `mix test test/gamio/commands/collect_test.exs` | exit 0 |

AC8's CI row is the single check no local command can observe (the four
toolchain rows exist only in GitHub Actions); every other row is proven
locally by the commands above.
