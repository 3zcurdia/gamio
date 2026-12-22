# Build: 002 — Source, BEAM and app collectors

**Product doc:** `.opencode/docs/features/002-source-beam-and-app-collectors.md`
**Planned:** 2026-12-21 at commit 33c13fe; revised 2026-12-22 at commit bf08945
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
   dependency it does not list; a test this doc writes out contradicts the
   spec it tests; a validation fails 3 times; a step asks for a human check.
10. A report gives: the step number, the instruction, what you found (file and
    line, or the command output), and the smallest change that would fix it.
    Then wait for the user.
11. Function bodies are the only thing you design. Keep them short, readable
    top to bottom, and in the style of the files in §2.2.

This build writes out almost every file in full. When a step shows a code
block for a file, the file's content is exactly that block: copy it
character for character, then run `mix format` on it. Do not retype it from
memory and do not "improve" it.

## 2. Context

### 2.1 Goal

Give `gamio collect` a built-in Elixir extractor: on an Elixir project with
no Gamio dependency and no compilation by Gamio, collect records the
project's applications, source units and symbols, and compiled-module
attributes, through the three phases `groups`, `source` and `beam`, with
the `phases` and `include-deps` options deciding subsets. The owner and the
agent collect facts about projects they must not modify and read each
phase's status, counts and unresolved references in the one JSON answer.

### 2.2 Read before step 1

- `lib/gamio/extract/runner.ex` — the nearest existing shape: the 600-second
  `Task.async`/`Task.yield` timeout pattern, the `x3`/`x4` error-message
  wording the launcher mirrors, temp-dir naming (`gamio-<unique integer>`)
  and `cleanup/1`.
- `lib/gamio/commands/collect.ex` — the `with` chain Step 10 extends.
- `lib/gamio/facts.ex` — the reader contract the extractor's output must
  satisfy: required fields and types per record, natural keys (duplicates
  reject), dangling unit/group references reject.
- `test/gamio/commands/collect_test.exs` — test style to copy: `Sandbox`
  helpers, `on_exit` removal, fake PATH executables, exact-message
  assertions, and the hermetic PATH helper `with_path/2`.
- `test/support/sandbox.ex` — `tmp_dir/0`, `git_repo/0`, `commit/1`,
  `path_with_git/0`, `write_executable/3`. (`commit/2` is private.)
- `lib/gamio/interface/native_libs.ex` — the compile-time
  `Mix.Project.config()[:version]` read the launcher copies.
- `.opencode/docs/facts-format.md` — the record fields, and the built-in
  extractor rules (Elixir's built-in `JSON` module, `static_atoms_encoder`, public Mix APIs
  only).

### 2.3 Commands

| Purpose | Command | Pass |
| --- | --- | --- |
| Run one test file | `mix test test/gamio/extract/builtin_elixir_test.exs` | exit 0, all tests in the file pass |
| Run all tests | `mix test` | exit 0, summary line reports 0 failures |
| Lint | `mix credo --strict` | exit 0, a line ending in `found no issues.` |
| Format check | `mix format --check-formatted` | exit 0 |
| Typecheck or build | `mix compile --warnings-as-errors` | exit 0 |
| Build escript | `mix escript.build` | exit 0, `./gamio` exists |
| Build docs | `mix docs` | exit 0 |

The **full gate** used at the end of every pull request (§2.5) is:
`mix compile --warnings-as-errors && mix format --check-formatted && mix test && mix credo --strict`.

### 2.4 Conventions

1. Dependencies point inward (rule 1): only `lib/gamio/extract/` runs
   external programs or names Mix; `lib/gamio/commands/collect.ex` calls
   `Gamio.Extract.BuiltinElixir` and `Gamio.Extract.Runner` and nothing
   else external.
2. Outside the target except its own build (rule 8): the extractor reads
   through public APIs only — `Mix.Project.config/0`,
   `Mix.Project.apps_paths/0`, `Mix.Project.deps_paths/0`,
   `Mix.Project.in_project/3`, `Mix.Project.build_path/0`,
   `:beam_lib.chunks/2`, `Code.fetch_docs/1`, `Code.string_to_quoted/2` —
   and never the private `Mix.Dep.*` functions. Tell:
   `grep -rn "Mix.Dep" lib priv` prints nothing.
3. Language-neutral core (rule 15): no Elixir syntax, file names or Mix
   calls outside `lib/gamio/extract/` and `priv/extractors/`. Tell:
   `grep -rn "Mix.Project" lib/gamio --include='*.ex' | grep -v extract | grep -v native_libs`
   prints nothing.
4. No string becomes an atom (rule 11): no `String.to_atom/1`,
   `String.to_existing_atom/1` or `List.to_atom/1` anywhere. Atoms read from
   beam chunks and Mix config become strings with `Atom.to_string/1`;
   source tokens stay strings through `static_atoms_encoder`. Tell:
   `grep -rn "to_atom" lib priv test/support` prints nothing.
5. Failures are values (rule 12): the launcher and collect return
   `{:ok, value}` or `{:error, plain string}`. The one exception is the
   entry script `priv/extractors/elixir/extractor.exs`: each phase function
   has a `rescue` that turns an exception into a `failed` phase record (the
   protocol's failed-phase channel, not core code).
6. Every module in `lib/` and `test/support/` has `@moduledoc` and every
   public function in `lib/` has `@doc` and `@spec`. Extractor modules
   under `priv/extractors/elixir/` carry `@moduledoc false` and no `@doc` or
   `@spec` (they run inside the target and are not Gamio's API).
7. Deterministic output (rule 9): `FactsExtractor.Facts.write/8` sorts every
   record list by its natural key, and `JSON.encode!/1` writes the keys of
   every record map (at most 13 keys, well under Erlang's 32-key small-map
   limit) in sorted order. Tell: the two-runs test of Step 9 passes on every run.
8. One JSON document (rule 4): nothing in `lib/` or `priv/` writes to
   stdout; the extractor writes only its facts file and the launcher
   captures Mix's output. Tell:
   `grep -rn "IO.puts" lib priv/extractors | grep -v lib/gamio/interface/cli.ex`
   prints nothing (the escript entry in `cli.ex` is the one writer).
9. Elixir 1.18 is the minimum, for Gamio and for targets: no function or
   option newer than Elixir 1.18. The extractor encodes with Elixir's
   built-in `JSON` module (new in 1.18, so no dependency in the target);
   Gamio itself uses Jason (decision D-5).
10. Paths relative to the working directory: the launcher runs the
    extractor with `cd: root`, and the extractor makes every path relative
    to `File.cwd!()`, never to the `--root` string, because on macOS
    `/var/…` is `/private/var/…` inside the target.
11. UTF-8: every string from outside Gamio passes `String.replace_invalid/1`
    before it enters a message or a facts record (`FactsExtractor.Facts.write/8`
    does this for every string of every record; the launcher and the runner do it
    for captured output). Error messages keep the whole captured output:
    nothing truncates it.
12. Tests mirror `lib/` and coverage does not go down: compare the `Total`
    line of `mix test --cover` recorded in Preconditions with Final
    validation (read the `Total` line, not the exit status).
13. From 001's drifts: never write a `~s(...)` sigil around text that
    contains `)` (use `~s{...}`); file contents that contain a backslash
    are written with `~S"""` heredocs, never `"""`; no test assumes `cat`
    or `git` lives in a particular directory.

### 2.5 Pull requests

Each pull request ends on a step whose Validate runs the full gate (§2.3).

- PR 1 — steps 1–5: tooling config, whole extractor output in runner
  errors, the fixture generator, the facts writer, and the
  launcher with an entry script that writes skipped phases (about 230 net
  new lines of `lib/` and `priv/`).
- PR 2 — step 6: the groups phase (about 130 lines).
- PR 3 — step 7: the source phase (about 330 lines; one module that cannot
  be split without leaving a phase half-built).
- PR 4 — steps 8–11: the beam phase, the golden and determinism tests,
  collect integration and the architecture update (about 210 lines).

## 3. Preconditions

Check these before step 1. If one fails, stop and report. Do not fix it.

| Check | Command | Expect |
| --- | --- | --- |
| Clean working tree | `git status --short` | empty output |
| Feature 001 finished | `grep -n "Status:" .opencode/docs/features/001-facts-store-and-runs.md` | the line reads `**Status:** done` |
| Base is green | `mix test` | exit 0, 0 failures; then run `mix test --cover` and record the `Total` line for §2.4 rule 12 |
| Credo is clean | `mix credo --strict` | a line ending in `found no issues.` |
| `--no-compile` exists on `mix run` | `mix run --help \| grep -n -- "--no-compile"` | one line naming `--no-compile` |
| Elixir 1.18 or newer | `elixir --version \| tail -n 1` | `Elixir 1.18.x` or newer |
| No extractor yet | `ls priv/extractors/elixir lib/gamio/extract/builtin_elixir.ex` | both "No such file or directory" |

## 4. Steps

### Step 1 — Formatter and Credo cover the extractor sources

**Covers:** setup (AC8's gates)

**Files:**
- edit `.formatter.exs`
- create `.credo.exs`

**Do:**
1. Replace the whole content of `.formatter.exs` with:

```elixir
# Used by "mix format"
[
  inputs: [
    "{mix,.formatter}.exs",
    "{config,lib,test}/**/*.{ex,exs}",
    "priv/extractors/**/*.{ex,exs}"
  ]
]
```

2. Create `.credo.exs` with exactly this content. It keeps Credo's default
   checks (a config without a `checks` key inherits them) and adds the
   extractor sources to the analysed files:

```elixir
%{
  configs: [
    %{
      name: "default",
      files: %{
        included: ["lib/", "test/", "priv/extractors/"],
        excluded: [~r"/_build/", ~r"/deps/"]
      }
    }
  ]
}
```

**Validate:** `mix format --check-formatted && grep -n "priv/extractors" .formatter.exs .credo.exs && mix credo --strict`
**Expect:** exit 0; grep prints one line from each file; Credo prints a line
ending in `found no issues.`
**If it fails:** a Credo issue in an existing file means the precondition
"Credo is clean" was wrong: stop and report the issue verbatim. Do not add
checks, disable checks or exclude paths.

### Step 2 — Extractor errors keep the whole captured output

**Covers:** AC12 (the failure message carries the whole Mix output)

**Files:**
- edit `lib/gamio/extract/runner.ex` — the private `output_text/1` only
- edit `test/gamio/extract/runner_test.exs` — add one test

**Do:**
1. Add this test to `test/gamio/extract/runner_test.exs`, directly before
   the test `"start/2 times out after the given timeout"`:

```elixir
  test "start/2 keeps the whole captured output and replaces invalid UTF-8" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)
    bin = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(bin) end)

    exe =
      Sandbox.write_executable(
        bin,
        "gamio-extract-go",
        "#!/bin/sh\nhead -c 3000 /dev/zero | tr '\\000' x\nprintf '\\377'\nexit 2\n"
      )

    out_dir = Sandbox.tmp_dir()
    expected_output = String.duplicate("x", 3000) <> "\uFFFD"

    assert Runner.start([{"go", exe}], root, dir: out_dir) ==
             {:error,
              "The extractor for \"go\" (#{exe}) exited with status 2: #{expected_output}"}
  end
```

2. Run `mix test test/gamio/extract/runner_test.exs`; the new test fails
   because the message is cut at 2000 characters and ends with
   `" ... (truncated)"`. That is the red check.
3. In `lib/gamio/extract/runner.ex`, replace the whole private function
   `output_text/1` with:

```elixir
  defp output_text(output) do
    output
    |> String.replace_invalid()
    |> String.trim_trailing()
  end
```

**Red check:** before Do.3, the new test fails with an assertion diff whose
left side ends in `... (truncated)`.
**Validate:** `mix test test/gamio/extract/runner_test.exs && mix format --check-formatted && mix credo --strict`
**Expect:** exit 0; 5 tests, 0 failures; format clean; Credo prints a line
ending in `found no issues.`
**If it fails:** if the left side of the diff has no `\uFFFD` at the end,
`String.replace_invalid/1` is missing from the pipe.

### Step 3 — Generated fixture projects for extractor tests

**Covers:** setup (fixtures for AC1–AC7, AC9, AC10, AC12)

**Files:**
- create `test/support/elixir_project.ex`
- create `test/support/elixir_project_test.exs`

**Do:**
1. Write the test first. Create `test/support/elixir_project_test.exs`:

```elixir
defmodule Gamio.Test.ElixirProjectTest do
  use ExUnit.Case

  alias Gamio.Test.{ElixirProject, Sandbox}

  defp files_under(root) do
    root
    |> Path.join("**")
    |> Path.wildcard(match_dot: true)
    |> Enum.filter(&File.regular?/1)
    |> Enum.map(&Path.relative_to(&1, root))
    |> Enum.sort()
  end

  defp generated(generator) do
    root = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(root) end)
    apply(ElixirProject, generator, [root])
    root
  end

  test "single_project writes the single-app file tree" do
    root = generated(:single_project)

    assert files_under(root) == [
             ".gitignore",
             "config/config.exs",
             "lib/sample_app.ex",
             "lib/sample_app/accounts.ex",
             "lib/sample_app/greeter.ex",
             "lib/sample_app/macros.ex",
             "lib/sample_app/repo.ex",
             "lib/sample_app/worker.ex",
             "mix.exs",
             "mix.lock"
           ]

    assert File.read!(Path.join(root, "lib/sample_app/greeter.ex")) =~ ~S(greeting \\ "hello")
  end

  test "umbrella_project writes root and child files" do
    root = generated(:umbrella_project)

    assert files_under(root) == [
             ".gitignore",
             "apps/sample_a/lib/sample_a.ex",
             "apps/sample_a/mix.exs",
             "apps/sample_b/lib/sample_b.ex",
             "apps/sample_b/mix.exs",
             "mix.exs",
             "mix.lock"
           ]
  end

  test "path_dep_project and runtime_project add their marker files" do
    dep_root = generated(:path_dep_project)
    assert File.exists?(Path.join(dep_root, "dep_app/mix.exs"))
    assert File.read!(Path.join(dep_root, "mix.exs")) =~ ~S({:dep_app, path: "dep_app"})

    runtime_root = generated(:runtime_project)
    assert File.read!(Path.join(runtime_root, "config/runtime.exs")) =~ "GAMIO_TEST_MISSING_ENV"
  end
end
```

2. Run `mix test test/support/elixir_project_test.exs`; it fails with an
   undefined-module error for `Gamio.Test.ElixirProject`. That is the red
   check.
3. Create `test/support/elixir_project.ex` with exactly this content. The
   fixture sources use `~S"""` heredocs because `greeter.ex` contains a
   backslash (`\\`) that a plain `"""` heredoc would change:

```elixir
defmodule Gamio.Test.ElixirProject do
  @moduledoc "Generates dep-free Mix projects on disk for extractor and collect tests."

  alias Gamio.Test.Sandbox

  @gitignore "/_build/\n/.gamio/\n"
  @lock "%{}\n"

  @single_mix ~S"""
  defmodule SampleApp.MixProject do
    use Mix.Project

    def project do
      [
        app: :sample_app,
        version: "0.1.0",
        elixir: "~> 1.18",
        start_permanent: Mix.env() == :prod,
        deps: []
      ]
    end

    def application do
      [extra_applications: []]
    end
  end
  """

  @single_files %{
    "lib/sample_app.ex" => ~S"""
    defmodule SampleApp do
      @moduledoc "Sample application."
    end
    """,
    "lib/sample_app/accounts.ex" => ~S"""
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
    """,
    "lib/sample_app/greeter.ex" => ~S"""
    defmodule SampleApp.Greeter do
      @moduledoc "Sample greeter."

      @spec greet(String.t(), String.t()) :: String.t()
      def greet(name, greeting \\ "hello") do
        greeting <> " " <> name
      end
    end
    """,
    "lib/sample_app/macros.ex" => ~S"""
    defmodule SampleApp.Macros do
      @moduledoc "Sample macros."

      defmacro twice(expr) do
        quote do
          {unquote(expr), unquote(expr)}
        end
      end
    end
    """,
    "lib/sample_app/repo.ex" => ~S"""
    defmodule SampleApp.Repo do
      @moduledoc "Sample repo."

      defstruct [:url]

      @doc "Inserts a row."
      def insert(_row) do
        :ok
      end
    end
    """,
    "lib/sample_app/worker.ex" => ~S"""
    defmodule SampleApp.Worker do
      @moduledoc "Sample worker."

      use GenServer

      @impl true
      def init(arg) do
        {:ok, arg}
      end
    end
    """
  }

  @umbrella_files %{
    "mix.exs" => ~S"""
    defmodule SampleUmbrella.MixProject do
      use Mix.Project

      def project do
        [
          apps_path: "apps",
          version: "0.1.0",
          elixir: "~> 1.18",
          start_permanent: Mix.env() == :prod,
          deps: []
        ]
      end
    end
    """,
    "apps/sample_a/mix.exs" => ~S"""
    defmodule SampleA.MixProject do
      use Mix.Project

      def project do
        [
          app: :sample_a,
          version: "0.1.0",
          elixir: "~> 1.18",
          start_permanent: Mix.env() == :prod,
          deps: []
        ]
      end

      def application do
        [extra_applications: []]
      end
    end
    """,
    "apps/sample_a/lib/sample_a.ex" => ~S"""
    defmodule SampleA do
      @moduledoc "Sample A."

      def hello do
        :world
      end
    end
    """,
    "apps/sample_b/mix.exs" => ~S"""
    defmodule SampleB.MixProject do
      use Mix.Project

      def project do
        [
          app: :sample_b,
          version: "0.1.0",
          elixir: "~> 1.18",
          start_permanent: Mix.env() == :prod,
          deps: [{:sample_a, in_umbrella: true}]
        ]
      end

      def application do
        [extra_applications: []]
      end
    end
    """,
    "apps/sample_b/lib/sample_b.ex" => ~S"""
    defmodule SampleB do
      @moduledoc "Sample B."

      def hello do
        SampleA.hello()
      end
    end
    """
  }

  @dep_files %{
    "dep_app/mix.exs" => ~S"""
    defmodule DepApp.MixProject do
      use Mix.Project

      def project do
        [
          app: :dep_app,
          version: "0.1.0",
          elixir: "~> 1.18",
          start_permanent: Mix.env() == :prod,
          deps: []
        ]
      end

      def application do
        [extra_applications: []]
      end
    end
    """,
    "dep_app/lib/dep_app.ex" => ~S"""
    defmodule DepApp do
      @moduledoc "Sample dependency."

      def ping do
        :pong
      end
    end
    """
  }

  @runtime ~S"""
  import Config

  _ = System.fetch_env!("GAMIO_TEST_MISSING_ENV")
  """

  @doc "Writes the single-app project into `root`."
  @spec single_project(String.t()) :: :ok
  def single_project(root) do
    write_files(root, Map.merge(@single_files, base_files(@single_mix)))
  end

  @doc "Writes the two-child umbrella project into `root`."
  @spec umbrella_project(String.t()) :: :ok
  def umbrella_project(root) do
    write_files(root, Map.merge(@umbrella_files, shared_files()))
  end

  @doc "Writes the single-app project with a path dependency on `dep_app/`."
  @spec path_dep_project(String.t()) :: :ok
  def path_dep_project(root) do
    mix = String.replace(@single_mix, "deps: []", ~S(deps: [{:dep_app, path: "dep_app"}]))
    files = @single_files |> Map.merge(@dep_files) |> Map.merge(base_files(mix))
    write_files(root, files)
  end

  @doc "Writes the single-app project plus a `config/runtime.exs` that needs a missing variable."
  @spec runtime_project(String.t()) :: :ok
  def runtime_project(root) do
    files = Map.merge(@single_files, base_files(@single_mix))
    write_files(root, Map.put(files, "config/runtime.exs", @runtime))
  end

  @doc "Compiles the project in `root` with `mix compile`; raises with the output on failure."
  @spec compile_project(String.t()) :: :ok
  def compile_project(root) do
    case System.cmd("mix", ["compile"], cd: root, stderr_to_stdout: true) do
      {_output, 0} -> :ok
      {output, _status} -> raise RuntimeError, output
    end
  end

  @doc "Stages every file in `root` and commits it."
  @spec track(String.t()) :: :ok
  def track(root) do
    {_output, 0} = System.cmd("git", ["add", "-A"], cd: root)
    Sandbox.commit(root)
  end

  defp base_files(mix) do
    Map.merge(shared_files(), %{"mix.exs" => mix, "config/config.exs" => "import Config\n"})
  end

  defp shared_files do
    %{".gitignore" => @gitignore, "mix.lock" => @lock}
  end

  defp write_files(root, files) do
    for {relative, content} <- files do
      path = Path.join(root, relative)
      File.mkdir_p!(Path.dirname(path))
      File.write!(path, content)
    end

    :ok
  end
end
```

Facts about these fixtures that later steps rely on (do not change them):
the umbrella root declares `deps: []` (listing the children there with
`in_umbrella: true` makes Mix refuse the project); every project writes
`.gitignore` with `/_build/` and `/.gamio/` so collect's clean-tree check
stays clean after `mix compile`; `mix.lock` is `%{}` and Mix leaves it
unchanged.

**Red check:** before Do.3, `mix test test/support/elixir_project_test.exs`
fails with an undefined-module error for `Gamio.Test.ElixirProject`.
**Validate:** `mix test test/support/elixir_project_test.exs && mix format --check-formatted && mix credo --strict`
**Expect:** exit 0; 3 tests, 0 failures; format clean; Credo prints a line
ending in `found no issues.`
**If it fails:** a file-list mismatch means a key in a map of Do.3 is
misspelt; fix the generator, not the test lists.

### Step 4 — Extractor facts writer

**Covers:** setup (building blocks for AC1–AC10)

**Files:**
- create `priv/extractors/elixir/facts.ex`

**Do:**
1. Create `priv/extractors/elixir/facts.ex`. `counts/1` keeps only the
   numbers greater than 0, so every phase record lists only the record
   types it actually produced. `write/8` encodes each record with Elixir's
   built-in `JSON.encode!/1` after `clean/1` has replaced invalid UTF-8 in
   every string:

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

  def write(path, header, phases, groups, group_edges, units, symbols, unresolved) do
    records =
      [header] ++
        unique(phases, &phase_key/1) ++
        unique(groups, &group_key/1) ++
        unique(group_edges, &edge_key/1) ++
        unique(units, &unit_key/1) ++
        unique(symbols, &symbol_key/1) ++
        unique(unresolved, &unresolved_key/1)

    File.write!(path, Enum.map_join(records, "\n", &JSON.encode!(clean(&1))) <> "\n")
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

  defp phase_key(record), do: record["name"]
  defp group_key(record), do: record["name"]
  defp edge_key(record), do: {record["from"], record["to"], record["kind"]}
  defp unit_key(record), do: record["name"]

  defp symbol_key(record) do
    {record["unit"], record["name"], record["arity"] || -1, record["kind"]}
  end

  defp unresolved_key(record) do
    {record["phase"], record["file"] || "", record["line"] || 0, record["ref"]}
  end
end
```

2. This step has no Gamio test file: the module runs inside the target,
   and Step 5's launcher test exercises it end to end. The probe in
   Validate checks it now.

**Validate:** `elixir -e 'Code.require_file("priv/extractors/elixir/facts.ex"); path = Path.join(System.tmp_dir!(), "gamio_facts_probe.jsonl"); FactsExtractor.Facts.write(path, FactsExtractor.Facts.header("/r", "0.1.0"), [FactsExtractor.Facts.phase("source", "ok", "x\ny\u0001" <> <<255>>, FactsExtractor.Facts.counts([{"unit", 1}, {"symbol", 0}]))], [], [], [], [], []); IO.write(File.read!(path)); File.rm!(path)' && mix format --check-formatted && mix credo --strict`
**Expect:** exit 0 and exactly two probe lines:
line 1 starts with `{"created_at":"` and contains
`"extractor":"gamio-extract-elixir"`, `"language":"elixir"`,
`"root":"/r"` and `"schema_version":1`;
line 2 is `{"counts":{"unit":1},"message":"x\ny\u0001�","name":"source","record":"phase","status":"ok"}`
(the last character of the message is U+FFFD, which replaced the invalid
byte 255). Format clean; Credo prints a line ending in `found no issues.`
**If it fails:** an `Elixir.JSON` undefined-module error means the local
Elixir is older than 1.18 (a failed precondition): stop and report. Any
other difference means the file differs from the block in Do.1; compare
them line by line.

### Step 5 — Launcher module and extractor entry skeleton

**Covers:** AC1 (plumbing), AC9, AC12 (launcher failure channel)

**Files:**
- create `lib/gamio/extract/builtin_elixir.ex`
- create `priv/extractors/elixir/extractor.exs`
- create `test/gamio/extract/builtin_elixir_test.exs`

**Do:**
1. Write the test first. Create
   `test/gamio/extract/builtin_elixir_test.exs` with exactly this content.
   `expected_default_phases/0` describes what a run with default options
   records; later steps replace its body (and only its body) as each phase
   starts to run.

```elixir
defmodule Gamio.Extract.BuiltinElixirTest do
  use ExUnit.Case

  alias Gamio.Extract.BuiltinElixir
  alias Gamio.Test.{ElixirProject, Sandbox}

  defp decode_records(path) do
    path
    |> File.read!()
    |> String.split("\n", trim: true)
    |> Enum.map(&Jason.decode!/1)
  end

  defp records_named(records, name), do: Enum.filter(records, &(&1["record"] == name))

  defp phase_view(records) do
    records
    |> records_named("phase")
    |> Map.new(fn phase ->
      {phase["name"],
       %{"status" => phase["status"], "message" => phase["message"], "counts" => phase["counts"]}}
    end)
  end

  defp project(generator, compile?) do
    root = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(root) end)
    apply(ElixirProject, generator, [root])
    if compile?, do: ElixirProject.compile_project(root)
    root
  end

  defp extract(root, name, opts \\ []) do
    out = Path.join(root, name)
    assert {:ok, ^out} = BuiltinElixir.run(root, out, opts)
    decode_records(out)
  end

  defp hash_files(root, relatives) do
    Map.new(relatives, fn relative ->
      {relative, :crypto.hash(:sha256, File.read!(Path.join(root, relative))) |> Base.encode16()}
    end)
  end

  defp expected_default_phases do
    %{
      "groups" => %{"status" => "skipped", "message" => "not requested", "counts" => %{}},
      "source" => %{"status" => "skipped", "message" => "not requested", "counts" => %{}},
      "beam" => %{"status" => "skipped", "message" => "not requested", "counts" => %{}}
    }
  end

  test "run/3 writes a header and all three phases through the entry" do
    root = project(:single_project, false)
    records = extract(root, "out.jsonl")
    [header] = records_named(records, "header")
    otp = to_string(:erlang.system_info(:otp_release))

    assert header["language"] == "elixir"
    assert header["extractor"] == "gamio-extract-elixir"
    assert header["extractor_version"] == "0.1.0"
    assert header["root"] == root
    assert header["toolchain"] == %{"elixir" => System.version(), "otp" => otp}
    assert phase_view(records) == expected_default_phases()
    assert Path.wildcard(Path.join(System.tmp_dir!(), "gamio-extract-elixir-*")) == []
  end

  test "the target's mix.exs, sources and mix.lock are unchanged by a run" do
    root = project(:single_project, false)

    files = [
      "mix.exs",
      "mix.lock",
      "config/config.exs",
      "lib/sample_app.ex",
      "lib/sample_app/accounts.ex",
      "lib/sample_app/greeter.ex",
      "lib/sample_app/macros.ex",
      "lib/sample_app/repo.ex",
      "lib/sample_app/worker.ex"
    ]

    before = hash_files(root, files)
    _records = extract(root, "out.jsonl")
    assert hash_files(root, files) == before
  end
end
```

2. Run `mix test test/gamio/extract/builtin_elixir_test.exs`; both tests
   fail because `Gamio.Extract.BuiltinElixir` does not exist. That is the
   red check.
3. Create `lib/gamio/extract/builtin_elixir.ex`. The module name is
   `BuiltinElixir`, not `Elixir`: an alias named `Elixir` would make
   `Elixir.run/3` call the root `Elixir` module. `@files` lists the
   extractor files that exist after this step; Steps 6, 7 and 8 each add one
   name to it and change nothing else in this file.

```elixir
defmodule Gamio.Extract.BuiltinElixir do
  @moduledoc """
  Launches the built-in Elixir extractor.

  The extractor sources under `priv/extractors/elixir/` are embedded at
  compile time. `run/3` writes them to a temporary directory and runs them
  inside the target with `mix run --no-start --no-compile`, so the target's
  own Elixir evaluates them and Gamio never compiles the target.
  """

  @version Mix.Project.config()[:version]
  @timeout 600
  @default_phases ["source", "beam", "groups"]
  @files ["extractor.exs", "facts.ex"]
  @paths Enum.map(@files, &Path.expand("../../../priv/extractors/elixir/" <> &1, __DIR__))

  for path <- @paths do
    @external_resource path
  end

  @sources Enum.map(@paths, &{Path.basename(&1), File.read!(&1)})

  @doc """
  Runs the built-in Elixir extractor in `root` and writes its facts file to
  `out`.

  Options: `:phases` (list of phase names, default all three),
  `:include_deps` (default `false`), `:timeout` in seconds (default 600) and
  `:dir`, a directory for the extractor sources that the caller removes.
  Without `:dir` the sources go to a fresh temporary directory that is
  removed after the run.
  """
  @spec run(String.t(), String.t(), keyword()) :: {:ok, String.t()} | {:error, String.t()}
  def run(root, out, opts \\ []) do
    phases = Keyword.get(opts, :phases, @default_phases)
    include_deps = Keyword.get(opts, :include_deps, false)
    timeout = Keyword.get(opts, :timeout, @timeout)

    case System.find_executable("mix") do
      nil ->
        {:error, x6()}

      mix ->
        with_sources(opts[:dir], fn dir ->
          run_mix(mix, dir, root, out, phases, include_deps, timeout)
        end)
    end
  end

  defp with_sources(nil, fun) do
    dir =
      Path.join(
        System.tmp_dir!(),
        "gamio-extract-elixir-#{System.unique_integer([:positive, :monotonic])}"
      )

    write_sources(dir)
    result = fun.(dir)
    File.rm_rf!(dir)
    result
  end

  defp with_sources(dir, fun) do
    write_sources(dir)
    fun.(dir)
  end

  defp write_sources(dir) do
    File.mkdir_p!(dir)

    for {name, content} <- @sources do
      File.write!(Path.join(dir, name), content)
    end

    :ok
  end

  defp run_mix(mix, dir, root, out, phases, include_deps, timeout) do
    args = [
      "run",
      "--no-start",
      "--no-compile",
      Path.join(dir, "extractor.exs"),
      "--root",
      root,
      "--out",
      out,
      "--phases",
      Enum.join(phases, ","),
      "--include-deps",
      to_string(include_deps),
      "--extractor-version",
      @version
    ]

    task = Task.async(fn -> System.cmd(mix, args, cd: root, stderr_to_stdout: true) end)

    case Task.yield(task, timeout * 1000) || Task.shutdown(task, :brutal_kill) do
      {:ok, {_output, 0}} -> {:ok, out}
      {:ok, {output, status}} -> {:error, x7(status, output)}
      nil -> {:error, x8(timeout)}
    end
  end

  defp x6, do: "The extractor for \"elixir\" needs the mix executable on PATH."

  defp x7(status, output) do
    text = output |> String.replace_invalid() |> String.trim_trailing()
    "The extractor for \"elixir\" (mix) exited with status #{status}: #{text}"
  end

  defp x8(timeout), do: "The extractor for \"elixir\" (mix) timed out after #{timeout} seconds."
end
```

4. Create `priv/extractors/elixir/extractor.exs` (the entry skeleton; Step 6
   replaces the whole file):

```elixir
for file <- ["facts.ex"] do
  Code.require_file(file, __DIR__)
end

defmodule FactsExtractor.Main do
  @moduledoc false

  alias FactsExtractor.Facts

  def run(argv) do
    args = parse_args(argv, %{})

    phases =
      for name <- ["groups", "source", "beam"] do
        Facts.phase(name, "skipped", "not requested", %{})
      end

    Facts.write(
      args["out"],
      Facts.header(args["root"], args["extractor-version"]),
      phases,
      [],
      [],
      [],
      [],
      []
    )
  end

  defp parse_args(["--" <> key, value | rest], acc),
    do: parse_args(rest, Map.put(acc, key, value))

  defp parse_args([], acc), do: acc
end

FactsExtractor.Main.run(System.argv())
```

**Red check:** before Do.3, both tests fail with an undefined-module error
for `Gamio.Extract.BuiltinElixir`.
**Validate:** `mix compile --warnings-as-errors && mix format --check-formatted && mix test && mix credo --strict`
**Expect:** exit 0 on every command; `mix test` reports 0 failures (the new
file has 2 tests and both pass); Credo prints a line ending in
`found no issues.` This is the end of PR 1.
**If it fails:** an error naming `--no-compile` is the §2.4 risk of the
product doc: stop and report. A message starting
`The extractor for "elixir" (mix) exited with status` carries the whole Mix
output: read it for the failing file and line; the fix is in this step's
files only.

### Step 6 — Groups phase

**Covers:** AC4, AC5 (dependency trigger), AC10 (groups half)

**Files:**
- create `priv/extractors/elixir/groups.ex`
- edit `priv/extractors/elixir/extractor.exs` — replace the whole file
- edit `lib/gamio/extract/builtin_elixir.ex` — the `@files` line only
- edit `test/gamio/extract/builtin_elixir_test.exs` — replace the body of
  `expected_default_phases/0`; add three tests

**Do:**
1. Tests first. In `test/gamio/extract/builtin_elixir_test.exs`, replace the
   whole `expected_default_phases/0` function with:

```elixir
  defp expected_default_phases do
    %{
      "groups" => %{"status" => "ok", "message" => nil, "counts" => %{"group" => 1}},
      "source" => %{"status" => "skipped", "message" => "not requested", "counts" => %{}},
      "beam" => %{"status" => "skipped", "message" => "not requested", "counts" => %{}}
    }
  end
```

   Then add these three tests at the end of the module (before its final
   `end`):

```elixir

  test "groups phase records the single application and no edges" do
    root = project(:single_project, false)
    records = extract(root, "out.jsonl", phases: ["groups"])

    assert records_named(records, "group") == [
             %{
               "record" => "group",
               "name" => "sample_app",
               "kind" => "otp_app",
               "path" => ".",
               "external" => false
             }
           ]

    assert records_named(records, "group_edge") == []

    assert phase_view(records) == %{
             "groups" => %{"status" => "ok", "message" => nil, "counts" => %{"group" => 1}},
             "source" => %{"status" => "skipped", "message" => "not requested", "counts" => %{}},
             "beam" => %{"status" => "skipped", "message" => "not requested", "counts" => %{}}
           }
  end

  test "groups phase records umbrella children and their dependency edge" do
    root = project(:umbrella_project, true)
    records = extract(root, "out.jsonl", phases: ["groups"])

    assert records_named(records, "group") == [
             %{
               "record" => "group",
               "name" => "sample_a",
               "kind" => "otp_app",
               "path" => "apps/sample_a",
               "external" => false
             },
             %{
               "record" => "group",
               "name" => "sample_b",
               "kind" => "otp_app",
               "path" => "apps/sample_b",
               "external" => false
             }
           ]

    assert records_named(records, "group_edge") == [
             %{
               "record" => "group_edge",
               "from" => "sample_b",
               "to" => "sample_a",
               "kind" => "dependency"
             }
           ]
  end

  test "an unrecorded dependency is unresolved and recorded groups exclude it" do
    root = project(:path_dep_project, false)
    records = extract(root, "out.jsonl", phases: ["groups"])

    assert Enum.map(records_named(records, "group"), & &1["name"]) == ["sample_app"]

    assert records_named(records, "unresolved") == [
             %{
               "record" => "unresolved",
               "phase" => "groups",
               "ref" => "dep_app",
               "reason" =>
                 ~s{dependency group "dep_app" is not recorded; run collect with --include-deps true to record it},
               "file" => "mix.exs",
               "line" => nil
             }
           ]

    with_deps = extract(root, "out2.jsonl", phases: ["groups"], include_deps: true)

    assert records_named(with_deps, "group") == [
             %{
               "record" => "group",
               "name" => "dep_app",
               "kind" => "otp_app",
               "path" => "dep_app",
               "external" => true
             },
             %{
               "record" => "group",
               "name" => "sample_app",
               "kind" => "otp_app",
               "path" => ".",
               "external" => false
             }
           ]

    assert records_named(with_deps, "group_edge") == [
             %{
               "record" => "group_edge",
               "from" => "sample_app",
               "to" => "dep_app",
               "kind" => "dependency"
             }
           ]

    assert records_named(with_deps, "unresolved") == []
  end
```

2. Run `mix test test/gamio/extract/builtin_elixir_test.exs`; four tests fail
   (the first test and the three new ones: the groups phase is still
   skipped). That is the red check.
3. Create `priv/extractors/elixir/groups.ex`. Facts it relies on, verified
   on Elixir 1.19 and 1.20: `Mix.Project.apps_paths/0` returns `nil` (not
   `%{}`) outside an umbrella; `Mix.Project.deps_paths/0` returns absolute
   paths under `File.cwd!()`; each entry of a config's `deps` is a tuple
   whose first element is the app atom; an umbrella sibling listed with
   `in_umbrella: true` is an own group, never a dependency group.

```elixir
defmodule FactsExtractor.Groups do
  @moduledoc false

  def collect(cwd, include_deps) do
    config = Mix.Project.config()
    own = root_group(config, cwd) ++ child_groups(cwd)
    deps = if include_deps, do: dep_groups(own, cwd), else: []
    groups = own ++ deps
    names = Enum.map(groups, & &1["name"])
    {edges, unresolved} = edges_and_unresolved(own, names)

    {%{"groups" => groups}, Enum.map(groups, &group_record/1), edges, unresolved}
  end

  defp root_group(config, cwd) do
    case config[:app] do
      nil -> []
      app -> [group(Atom.to_string(app), ".", cwd, false, config)]
    end
  end

  defp child_groups(cwd) do
    (Mix.Project.apps_paths() || %{})
    |> Enum.sort_by(fn {app, _path} -> Atom.to_string(app) end)
    |> Enum.map(fn {app, path} ->
      dir = Path.expand(path, cwd)
      config = Mix.Project.in_project(app, dir, fn _module -> Mix.Project.config() end)
      group(Atom.to_string(app), Path.relative_to(dir, cwd), dir, false, config)
    end)
  end

  defp dep_groups(own, cwd) do
    own_names = Enum.map(own, & &1["name"])
    paths = Mix.Project.deps_paths()

    own
    |> Enum.flat_map(& &1["dep_apps"])
    |> Enum.uniq()
    |> Enum.reject(&(Atom.to_string(&1) in own_names))
    |> Enum.map(fn app -> dep_group(app, Path.expand(paths[app] || "deps/#{app}", cwd), cwd) end)
  end

  defp dep_group(app, dir, cwd) do
    config =
      if File.exists?(Path.join(dir, "mix.exs")) do
        Mix.Project.in_project(app, dir, fn _module -> Mix.Project.config() end)
      else
        []
      end

    group(Atom.to_string(app), Path.relative_to(dir, cwd), dir, true, config)
  end

  defp group(name, path, dir, external, config) do
    %{
      "name" => name,
      "path" => path,
      "dir" => dir,
      "external" => external,
      "dep_apps" => Enum.map(config[:deps] || [], &elem(&1, 0)),
      "elixirc_paths" => config[:elixirc_paths]
    }
  end

  defp group_record(group) do
    %{
      "record" => "group",
      "name" => group["name"],
      "kind" => "otp_app",
      "path" => group["path"],
      "external" => group["external"]
    }
  end

  defp edges_and_unresolved(own, names) do
    root = Enum.find(own, &(&1["path"] == "."))

    umbrella =
      for child <- own,
          root != nil,
          child != root,
          do: edge(child["name"], root["name"], "in_umbrella")

    pairs = for group <- own, app <- group["dep_apps"], do: {group, Atom.to_string(app)}
    {found, missing} = Enum.split_with(pairs, fn {_group, dep} -> dep in names end)
    dependency = Enum.map(found, fn {group, dep} -> edge(group["name"], dep, "dependency") end)
    {umbrella ++ dependency, Enum.map(missing, &unresolved/1)}
  end

  defp mix_file("."), do: "mix.exs"
  defp mix_file(path), do: Path.join(path, "mix.exs")

  defp edge(from, to, kind) do
    %{"record" => "group_edge", "from" => from, "to" => to, "kind" => kind}
  end

  defp unresolved({group, dep}) do
    %{
      "record" => "unresolved",
      "phase" => "groups",
      "ref" => dep,
      "reason" =>
        "dependency group \"#{dep}\" is not recorded; run collect with --include-deps true to record it",
      "file" => mix_file(group["path"]),
      "line" => nil
    }
  end
end
```

4. Replace the whole content of `priv/extractors/elixir/extractor.exs` with
   the version below. `run_source/3` and `run_beam/4` are stubs that Steps 7
   and 8 replace.

```elixir
for file <- ["facts.ex", "groups.ex"] do
  Code.require_file(file, __DIR__)
end

defmodule FactsExtractor.Main do
  @moduledoc false

  alias FactsExtractor.{Facts, Groups}

  def run(argv) do
    args = parse_args(argv, %{})
    cwd = File.cwd!()
    requested = String.split(args["phases"], ",")

    {groups_phase, internal, {groups, edges, groups_unresolved}} =
      run_groups(cwd, requested, args["include-deps"] == "true")

    {source_phase, source_units, symbols, source_unresolved} =
      run_source(cwd, requested, internal)

    {beam_phase, units, beam_unresolved} = run_beam(cwd, requested, internal, source_units)

    Facts.write(
      args["out"],
      Facts.header(args["root"], args["extractor-version"]),
      [groups_phase, source_phase, beam_phase],
      groups,
      edges,
      units,
      symbols,
      groups_unresolved ++ source_unresolved ++ beam_unresolved
    )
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

  defp run_source(_cwd, _requested, _internal) do
    {Facts.phase("source", "skipped", "not requested", %{}), [], [], []}
  end

  defp run_beam(_cwd, _requested, _internal, source_units) do
    {Facts.phase("beam", "skipped", "not requested", %{}), source_units, []}
  end
end

FactsExtractor.Main.run(System.argv())
```

5. In `lib/gamio/extract/builtin_elixir.ex`, replace the `@files` line with:

```elixir
  @files ["extractor.exs", "facts.ex", "groups.ex"]
```

**Red check:** before Do.3, four tests fail on the skipped groups phase.
**Validate:** `mix compile --warnings-as-errors && mix format --check-formatted && mix test && mix credo --strict`
**Expect:** exit 0 on every command; `mix test` reports 0 failures
(`builtin_elixir_test.exs` has 5 tests); Credo prints a line ending in
`found no issues.` This is the end of PR 2.
**If it fails:** a failed groups phase shows its exception message in the
phase record's `message`; print it with
`IO.inspect(phase_view(records))` in a scratch copy of the test, never in
the committed file.

### Step 7 — Source phase

**Covers:** AC2, AC5 (parse trigger), AC7 (source half)

**Files:**
- create `priv/extractors/elixir/source.ex`
- edit `priv/extractors/elixir/extractor.exs` — the require list, the alias
  line and `run_source/3` only
- edit `lib/gamio/extract/builtin_elixir.ex` — the `@files` line only
- edit `test/gamio/extract/builtin_elixir_test.exs` — replace the body of
  `expected_default_phases/0`; add two tests

**Do:**
1. Tests first. Replace the whole `expected_default_phases/0` function
   with:

```elixir
  defp expected_default_phases do
    %{
      "groups" => %{"status" => "ok", "message" => nil, "counts" => %{"group" => 1}},
      "source" => %{"status" => "ok", "message" => nil, "counts" => %{"symbol" => 9, "unit" => 6}},
      "beam" => %{"status" => "skipped", "message" => "not requested", "counts" => %{}}
    }
  end
```

   Then add these two tests at the end of the module:

```elixir

  test "source phase records merged symbols with complexity and doc/spec flags" do
    root = project(:single_project, false)
    records = extract(root, "out.jsonl", phases: ["source"])

    assert phase_view(records)["groups"] == %{
             "status" => "ok",
             "message" => "recorded to support the requested phases",
             "counts" => %{"group" => 1}
           }

    symbol = fn unit, name, arity, kind, file, lines, loc, complexity, documented, specced ->
      {line_start, line_end} = lines

      %{
        "record" => "symbol",
        "unit" => unit,
        "name" => name,
        "arity" => arity,
        "kind" => kind,
        "public" => kind in ["def", "defmacro"],
        "file" => file,
        "line_start" => line_start,
        "line_end" => line_end,
        "loc" => loc,
        "complexity" => complexity,
        "documented" => documented,
        "specced" => specced
      }
    end

    acc = "lib/sample_app/accounts.ex"

    assert records_named(records, "symbol") == [
             symbol.(
               "SampleApp.Accounts",
               "create_user",
               1,
               "def",
               acc,
               {6, 12},
               7,
               2,
               true,
               true
             ),
             symbol.(
               "SampleApp.Accounts",
               "helper",
               1,
               "defp",
               acc,
               {23, 25},
               3,
               1,
               false,
               false
             ),
             symbol.(
               "SampleApp.Accounts",
               "normalize",
               1,
               "defp",
               acc,
               {27, 29},
               3,
               1,
               false,
               false
             ),
             symbol.(
               "SampleApp.Accounts",
               "validate",
               1,
               "def",
               acc,
               {14, 20},
               6,
               1,
               false,
               false
             ),
             symbol.(
               "SampleApp.Greeter",
               "greet",
               1,
               "def",
               "lib/sample_app/greeter.ex",
               {5, 7},
               3,
               1,
               false,
               true
             ),
             symbol.(
               "SampleApp.Greeter",
               "greet",
               2,
               "def",
               "lib/sample_app/greeter.ex",
               {5, 7},
               3,
               1,
               false,
               true
             ),
             symbol.(
               "SampleApp.Macros",
               "twice",
               1,
               "defmacro",
               "lib/sample_app/macros.ex",
               {4, 8},
               5,
               1,
               false,
               false
             ),
             symbol.(
               "SampleApp.Repo",
               "insert",
               1,
               "def",
               "lib/sample_app/repo.ex",
               {7, 9},
               3,
               1,
               true,
               false
             ),
             symbol.(
               "SampleApp.Worker",
               "init",
               1,
               "def",
               "lib/sample_app/worker.ex",
               {7, 9},
               3,
               1,
               false,
               false
             )
           ]

    unit = fn name, file, loc ->
      %{
        "record" => "unit",
        "name" => name,
        "kind" => "module",
        "group" => "sample_app",
        "file" => file,
        "line" => 1,
        "loc" => loc,
        "documented" => true,
        "attributes" => %{}
      }
    end

    assert records_named(records, "unit") == [
             unit.("SampleApp", "lib/sample_app.ex", 3),
             unit.("SampleApp.Accounts", acc, 25),
             unit.("SampleApp.Greeter", "lib/sample_app/greeter.ex", 7),
             unit.("SampleApp.Macros", "lib/sample_app/macros.ex", 8),
             unit.("SampleApp.Repo", "lib/sample_app/repo.ex", 8),
             unit.("SampleApp.Worker", "lib/sample_app/worker.ex", 8)
           ]
  end

  test "an unparsable source file is unresolved and other files still record" do
    root = project(:single_project, false)

    File.write!(
      Path.join(root, "lib/sample_app/broken.ex"),
      "defmodule SampleApp.Broken do\n  def broken( do\n"
    )

    records = extract(root, "out.jsonl", phases: ["source"])

    assert [unresolved] = records_named(records, "unresolved")
    assert unresolved["phase"] == "source"
    assert unresolved["ref"] == "lib/sample_app/broken.ex"
    assert unresolved["file"] == "lib/sample_app/broken.ex"
    assert is_integer(unresolved["line"])
    assert String.starts_with?(unresolved["reason"], "cannot parse: ")
    assert length(records_named(records, "unit")) == 6
  end
```

2. Run the test file; three tests fail (the first test and the two new
   ones). That is the red check.
3. Create `priv/extractors/elixir/source.ex` with exactly the content below.
   How the parser's output looks, which the code depends on (verified on
   Elixir 1.19 and 1.20 with
   `static_atoms_encoder: fn token, _meta -> {:ok, token} end` and
   `token_metadata: true`):

   | Source text | Quoted form |
   | --- | --- |
   | `defmodule`, `defprotocol`, `defimpl`, `def`, `defp`, `defmacro`, `defmacrop`, `if`, `unless`, `case`, `cond`, `with`, `for` and every other identifier, function name and variable | a **string**: `{"defmodule", meta, args}`, `{"if", meta, args}`, `{"create_user", meta, params}` |
   | literal atoms (`:ok`) and alias parts | strings: `"ok"`; `{:__aliases__, meta, ["SampleApp", "Accounts"]}` |
   | operators `@`, `when`, `\\`, `&&`, `\|\|`, `and`, `or`, `<-`, `->`, `fn`, `__block__`, `__aliases__` | **atoms**: `{:@, …}`, `{:when, …}`, `{:\\, …}`, `{:fn, …}` |
   | `true`, `false`, `nil` | atoms |
   | keys of a `do … end` block (`do`, `else`, `rescue`, `catch`, `after`) | atoms: `[do: body, rescue: clauses]` |
   | keys written in keyword syntax (`do: x`, `for: X`, `into: y`) | strings: `[{"do", x}]`, `[{"for", X}]` |
   | `defimpl P, for: X do … end` | three arguments: `[P, [{"for", X}], [do: body]]` |
   | end line of a `do … end` call | `meta[:end][:line]`; there is no `:end_line` key in a successful parse |
   | end line of a one-line call | `meta[:end_of_expression][:line]` or `meta[:closing][:line]` |
   | a parse error | `{:error, {meta, message, token}}`; `message` is a string or a `{prefix, suffix}` pair of strings |

   That is why the code looks keys up under both forms (`option/3`), merges
   every trailing list argument (`options/1`), and takes a statement's end
   line as the largest `line` in its subtree across the `line`, `end`,
   `closing` and `end_of_expression` metadata (`end_line/1`).

```elixir
defmodule FactsExtractor.Source do
  @moduledoc false

  @def_kinds ["def", "defp", "defmacro", "defmacrop"]
  @public_kinds ["def", "defmacro"]
  @module_kinds %{"defmodule" => "module", "defprotocol" => "protocol", "defimpl" => "impl"}

  def collect(cwd, internal) do
    initial = %{units: [], symbols: [], unresolved: []}

    acc =
      internal["groups"]
      |> Enum.sort_by(& &1["name"])
      |> Enum.flat_map(fn group -> Enum.map(group_files(group), &{group["name"], &1}) end)
      |> Enum.reduce(initial, fn {group, path}, acc -> read_file(cwd, group, path, acc) end)

    units = merge(Enum.reverse(acc.units), & &1["name"], &merge_unit/2)
    symbols = merge(Enum.reverse(acc.symbols), &symbol_key/1, &merge_symbol/2)
    {units, symbols, Enum.reverse(acc.unresolved)}
  end

  defp group_files(group) do
    (group["elixirc_paths"] || ["lib"])
    |> Enum.flat_map(fn path ->
      Path.wildcard(Path.join(Path.expand(path, group["dir"]), "**/*.ex"))
    end)
    |> Enum.sort()
  end

  defp read_file(cwd, group, path, acc) do
    file = Path.relative_to(path, cwd)
    content = File.read!(path)
    options = [static_atoms_encoder: fn token, _meta -> {:ok, token} end, token_metadata: true]

    case Code.string_to_quoted(content, options) do
      {:ok, ast} ->
        lines = List.to_tuple(String.split(content, "\n"))
        ctx = %{group: group, file: file, lines: lines, prefix: nil}
        Enum.reduce(statements(ast), acc, &top_statement(&1, ctx, &2))

      {:error, {meta, message, token}} ->
        record = parse_error(file, meta, message, token)
        %{acc | unresolved: [record | acc.unresolved]}
    end
  end

  defp parse_error(file, meta, message, token) do
    text = message_text(message) <> to_string(token)

    %{
      "record" => "unresolved",
      "phase" => "source",
      "ref" => file,
      "reason" => "cannot parse: " <> hd(String.split(text, "\n")),
      "file" => file,
      "line" => meta[:line]
    }
  end

  defp message_text({prefix, suffix}), do: prefix <> suffix
  defp message_text(message), do: to_string(message)

  defp statements(nil), do: []
  defp statements({:__block__, _meta, exprs}), do: exprs
  defp statements(expr), do: [expr]

  defp top_statement({call, meta, [name_ast | rest]} = node, ctx, acc)
       when is_map_key(@module_kinds, call) do
    opts = options(rest)

    with {:ok, name} <- module_name(call, name_ast, opts, ctx.prefix),
         {:ok, body} <- option(opts, :do, "do") do
      module_form(@module_kinds[call], name, meta, node, body, ctx, acc)
    else
      :error -> acc
    end
  end

  defp top_statement(_other, _ctx, acc), do: acc

  defp module_name("defimpl", protocol_ast, opts, prefix) do
    target =
      case option(opts, :for, "for") do
        {:ok, for_ast} -> alias_name(for_ast, nil)
        :error -> if prefix, do: {:ok, prefix}, else: :error
      end

    with {:ok, protocol} <- alias_name(protocol_ast, nil),
         {:ok, impl} <- target do
      {:ok, protocol <> "." <> impl}
    end
  end

  defp module_name(_call, name_ast, _opts, prefix), do: alias_name(name_ast, prefix)

  defp alias_name({:__aliases__, _meta, parts}, prefix) do
    if Enum.all?(parts, &is_binary/1) do
      {:ok, Enum.join(List.wrap(prefix) ++ parts, ".")}
    else
      :error
    end
  end

  defp alias_name(_other, _prefix), do: :error

  defp options(args), do: args |> Enum.filter(&is_list/1) |> Enum.concat()

  defp option(opts, atom_key, string_key) do
    case Enum.find(opts, &match?({key, _value} when key == atom_key or key == string_key, &1)) do
      {_key, value} -> {:ok, value}
      nil -> :error
    end
  end

  defp module_form(kind, name, meta, node, body, ctx, acc) do
    body_statements = statements(body)
    inner = %{ctx | prefix: name}
    first = meta[:line]

    unit = %{
      "record" => "unit",
      "name" => name,
      "kind" => kind,
      "group" => ctx.group,
      "file" => ctx.file,
      "line" => first,
      "loc" => loc(ctx.lines, first, end_line(node)),
      "documented" => Enum.any?(body_statements, &moduledoc?/1),
      "attributes" => %{}
    }

    acc = %{acc | units: [unit | acc.units]}
    acc = Enum.reduce(body_statements, acc, &top_statement(&1, inner, &2))
    symbols = body_statements |> definitions() |> Enum.flat_map(&symbols(&1, inner))
    %{acc | symbols: Enum.reverse(symbols) ++ acc.symbols}
  end

  defp moduledoc?({:@, _meta, [{"moduledoc", _attr_meta, [value]}]}), do: is_binary(value)
  defp moduledoc?(_other), do: false

  defp definitions(body_statements) do
    initial = %{pending_doc: false, pending_spec: false, order: [], groups: %{}}
    state = Enum.reduce(body_statements, initial, &scan/2)
    Enum.map(Enum.reverse(state.order), &state.groups[&1])
  end

  defp scan({:@, _meta, [{"doc", _attr_meta, [value]}]}, state) do
    cond do
      is_binary(value) -> %{state | pending_doc: true}
      value in [false, nil] -> %{state | pending_doc: false}
      true -> state
    end
  end

  defp scan({:@, _meta, [{"spec", _attr_meta, _args}]}, state), do: %{state | pending_spec: true}

  defp scan({kind, _meta, [head | _rest]} = node, state) when kind in @def_kinds do
    case call_of(head) do
      {:ok, name, params} -> add_clause(state, {name, kind}, params, node)
      :error -> state
    end
  end

  defp scan(_other, state), do: state

  defp call_of({:when, _meta, [call | _guards]}), do: call_of(call)

  defp call_of({name, _meta, params}) when is_binary(name) and is_list(params),
    do: {:ok, name, params}

  defp call_of({name, _meta, nil}) when is_binary(name), do: {:ok, name, []}
  defp call_of(_other), do: :error

  defp add_clause(state, key, params, node) do
    groups =
      case state.groups do
        %{^key => group} ->
          Map.put(state.groups, key, %{group | nodes: group.nodes ++ [node]})

        _missing ->
          group = %{
            key: key,
            params: params,
            nodes: [node],
            documented: state.pending_doc,
            specced: state.pending_spec
          }

          Map.put(state.groups, key, group)
      end

    order = if Map.has_key?(state.groups, key), do: state.order, else: [key | state.order]
    %{state | groups: groups, order: order, pending_doc: false, pending_spec: false}
  end

  defp symbols(group, ctx) do
    {name, kind} = group.key
    total = length(group.params)
    required = Enum.count(group.params, &(not default_param?(&1)))
    line_start = group.nodes |> Enum.map(&start_line/1) |> Enum.min()
    line_end = group.nodes |> Enum.map(&end_line/1) |> Enum.max()
    loc = Enum.sum(Enum.map(group.nodes, &loc(ctx.lines, start_line(&1), end_line(&1))))
    complexity = 1 + Enum.sum(Enum.map(group.nodes, &decisions/1))

    for arity <- required..total//1 do
      %{
        "record" => "symbol",
        "unit" => ctx.prefix,
        "name" => name,
        "arity" => arity,
        "kind" => kind,
        "public" => kind in @public_kinds,
        "file" => ctx.file,
        "line_start" => line_start,
        "line_end" => line_end,
        "loc" => loc,
        "complexity" => complexity,
        "documented" => group.documented,
        "specced" => group.specced
      }
    end
  end

  defp default_param?({:\\, _meta, _args}), do: true
  defp default_param?(_param), do: false

  defp start_line({_name, meta, _args}), do: meta[:line]

  defp end_line(node) do
    {_node, max} =
      Macro.prewalk(node, 0, fn
        {_name, meta, _args} = current, max when is_list(meta) -> {current, max_line(meta, max)}
        current, max -> {current, max}
      end)

    max
  end

  defp max_line(meta, max) do
    [meta, meta[:end], meta[:closing], meta[:end_of_expression]]
    |> Enum.map(fn keywords -> if is_list(keywords), do: keywords[:line], else: nil end)
    |> Enum.reject(&is_nil/1)
    |> Enum.reduce(max, &Kernel.max/2)
  end

  defp loc(lines, first, last) do
    Enum.count(first..last//1, fn number ->
      line = String.trim(elem(lines, number - 1))
      line != "" and not String.starts_with?(line, "#")
    end)
  end

  defp decisions(node) do
    {_node, count} =
      Macro.prewalk(node, 0, fn current, count -> {current, count + decision(current)} end)

    count
  end

  defp decision({call, _meta, _args}) when call in ["if", "unless"], do: 1
  defp decision({op, _meta, [_left, _right]}) when op in [:&&, :||, :and, :or], do: 1
  defp decision({"case", _meta, [_subject | rest]}), do: clauses(rest, :do, "do")
  defp decision({"cond", _meta, args}), do: clauses(args, :do, "do")
  defp decision({"with", _meta, args}), do: clauses(args, :else, "else")
  defp decision({"for", _meta, args}), do: Enum.count(args, &filter?/1)
  defp decision({:fn, _meta, fn_clauses}), do: max(length(fn_clauses) - 1, 0)

  defp decision({kind, _meta, [_head | rest]}) when kind in @def_kinds do
    clauses(rest, :rescue, "rescue") + clauses(rest, :catch, "catch")
  end

  defp decision(_node), do: 0

  defp clauses(args, atom_key, string_key) do
    case option(options(args), atom_key, string_key) do
      {:ok, list} when is_list(list) -> length(list)
      _other -> 0
    end
  end

  defp filter?({:<-, _meta, _args}), do: false
  defp filter?({:<<>>, _meta, _args}), do: false
  defp filter?(arg), do: not is_list(arg)

  defp symbol_key(record) do
    {record["unit"], record["name"], record["arity"], record["kind"]}
  end

  defp merge(records, key_fun, merge_fun) do
    records
    |> Enum.group_by(key_fun)
    |> Enum.map(fn {_key, [first | rest]} -> Enum.reduce(rest, first, &merge_fun.(&2, &1)) end)
  end

  defp merge_unit(kept, other) do
    same_file = kept["file"] == other["file"]

    %{
      kept
      | "file" => if(same_file, do: kept["file"], else: nil),
        "line" => if(same_file, do: kept["line"], else: nil),
        "loc" => kept["loc"] + other["loc"],
        "documented" => kept["documented"] or other["documented"]
    }
  end

  defp merge_symbol(kept, other) do
    %{
      kept
      | "loc" => kept["loc"] + other["loc"],
        "complexity" => kept["complexity"] + other["complexity"],
        "documented" => kept["documented"] or other["documented"],
        "specced" => kept["specced"] or other["specced"]
    }
  end
end
```

4. In `priv/extractors/elixir/extractor.exs`, make three edits:
   - replace the first line with
     `for file <- ["facts.ex", "groups.ex", "source.ex"] do`;
   - replace the alias line with
     `alias FactsExtractor.{Facts, Groups, Source}`;
   - replace the whole stub `run_source/3` (the function whose body returns
     `"not requested"` for source) with these two functions:

```elixir
  defp run_source(_cwd, _requested, nil) do
    {Facts.phase("source", "skipped", "groups phase failed", %{}), [], [], []}
  end

  defp run_source(cwd, requested, internal) do
    if "source" in requested do
      {units, symbols, unresolved} = Source.collect(cwd, internal)

      counts =
        Facts.counts([
          {"unit", length(units)},
          {"symbol", length(symbols)},
          {"unresolved", length(unresolved)}
        ])

      {Facts.phase("source", "ok", nil, counts), units, symbols, unresolved}
    else
      {Facts.phase("source", "skipped", "not requested", %{}), [], [], []}
    end
  rescue
    error -> {Facts.phase("source", "failed", Exception.message(error), %{}), [], [], []}
  end
```

5. In `lib/gamio/extract/builtin_elixir.ex`, replace the `@files` line with:

```elixir
  @files ["extractor.exs", "facts.ex", "groups.ex", "source.ex"]
```

**Red check:** before Do.3, three tests fail: source is still skipped.
**Validate:** `mix compile --warnings-as-errors && mix format --check-formatted && mix test && mix credo --strict`
**Expect:** exit 0 on every command; `mix test` reports 0 failures
(`builtin_elixir_test.exs` has 7 tests); Credo prints a line ending in
`found no issues.` This is the end of PR 3.
**If it fails:** diff the symbol list first. A mismatch in `line_end` or
`loc` only means `end_line/1` differs from the block in Do.3. If the block
is copied exactly and spans still differ, stop and report the metadata the
parser produced:
`elixir -e 'IO.inspect(Code.string_to_quoted(File.read!("PATH"), static_atoms_encoder: fn t, _ -> {:ok, t} end, token_metadata: true))'`
with PATH a generated `accounts.ex`.

### Step 8 — Beam phase

**Covers:** AC3, AC7

**Files:**
- create `priv/extractors/elixir/beam.ex`
- edit `priv/extractors/elixir/extractor.exs` — the require list, the alias
  line and `run_beam/4` only
- edit `lib/gamio/extract/builtin_elixir.ex` — the `@files` line only
- edit `test/gamio/extract/builtin_elixir_test.exs` — add one helper;
  replace the body of `expected_default_phases/0`; add three tests

**Do:**
1. Tests first. Add this helper directly after `hash_files/2`:

```elixir
  defp units_by_name(records) do
    records |> records_named("unit") |> Map.new(&{&1["name"], &1})
  end
```

   Replace the whole `expected_default_phases/0` function with:

```elixir
  defp expected_default_phases do
    %{
      "groups" => %{"status" => "ok", "message" => nil, "counts" => %{"group" => 1}},
      "source" => %{"status" => "ok", "message" => nil, "counts" => %{"symbol" => 9, "unit" => 6}},
      "beam" => %{
        "status" => "skipped",
        "message" => "compiled files are missing",
        "counts" => %{}
      }
    }
  end
```

   Then add these three tests at the end of the module:

```elixir

  test "beam phase writes behaviours, struct and exports" do
    root = project(:single_project, true)
    records = extract(root, "out.jsonl", phases: ["beam"])
    units = units_by_name(records)

    assert records_named(records, "symbol") == []
    assert map_size(units) == 6
    assert units["SampleApp.Repo"]["attributes"]["struct"] == true
    assert units["SampleApp.Repo"]["attributes"]["behaviours"] == []
    assert "insert/1" in units["SampleApp.Repo"]["attributes"]["exports"]
    assert units["SampleApp.Worker"]["attributes"]["behaviours"] == ["GenServer"]
    assert units["SampleApp.Worker"]["attributes"]["struct"] == false
    assert "init/1" in units["SampleApp.Worker"]["attributes"]["exports"]
    assert units["SampleApp.Accounts"]["attributes"]["struct"] == false
    assert units["SampleApp.Accounts"]["loc"] == 0
    assert units["SampleApp.Accounts"]["line"] == nil

    assert phase_view(records)["beam"] == %{
             "status" => "ok",
             "message" => nil,
             "counts" => %{"unit" => 6}
           }
  end

  test "beam phase creates a unit for a compiled module whose source is gone" do
    root = project(:single_project, true)
    File.rm!(Path.join(root, "lib/sample_app/macros.ex"))
    records = extract(root, "out.jsonl", phases: ["beam"])

    assert Map.drop(units_by_name(records)["SampleApp.Macros"], ["attributes"]) == %{
             "record" => "unit",
             "name" => "SampleApp.Macros",
             "kind" => "module",
             "group" => "sample_app",
             "file" => "lib/sample_app/macros.ex",
             "line" => nil,
             "loc" => 0,
             "documented" => true
           }
  end

  test "an uncompiled project skips the beam phase and still records source" do
    root = project(:single_project, false)
    records = extract(root, "out.jsonl", phases: ["source", "beam"])

    assert phase_view(records)["beam"] == %{
             "status" => "skipped",
             "message" => "compiled files are missing",
             "counts" => %{}
           }

    assert length(records_named(records, "unit")) == 6
    assert length(records_named(records, "symbol")) == 9
  end
```

2. Run the test file; four tests fail (the first test and the three new
   ones). That is the red check.
3. Create `priv/extractors/elixir/beam.ex`. Facts it relies on (verified
   on Elixir 1.19 and 1.20): `:beam_lib.chunks/2` returns
   `{:ok, {module, [attributes: …, exports: …, compile_info: …]}}` or
   `{:error, :beam_lib, reason}`; `@behaviour` lines appear as repeated
   `:behaviour` keys in `attributes` (hence `Keyword.get_values/2`);
   `compile_info[:source]` is an absolute charlist under the real path of
   the project (`/private/var/…` on macOS); `Code.fetch_docs/1` takes a
   `.beam` path, loads no code and returns
   `{:docs_v1, anno, language, format, module_doc, metadata, docs}` where
   `module_doc` is `%{"en" => text}`, `:none` or `:hidden`. Beam files are
   read from `Mix.Project.build_path/0` (the current Mix environment), not
   from every `_build/*` directory, so a stale build of another
   environment is never read.

```elixir
defmodule FactsExtractor.Beam do
  @moduledoc false

  def beam_files(internal) do
    build = Mix.Project.build_path()

    internal["groups"]
    |> Enum.sort_by(& &1["name"])
    |> Enum.flat_map(fn group ->
      Path.join([build, "lib", group["name"], "ebin", "*.beam"])
      |> Path.wildcard()
      |> Enum.sort()
      |> Enum.map(&{group["name"], &1})
    end)
  end

  def collect(cwd, files, source_units) do
    initial = %{units: Map.new(source_units, &{&1["name"], &1}), seen: [], unresolved: []}

    acc =
      Enum.reduce(files, initial, fn {group, path}, acc -> read_beam(cwd, group, path, acc) end)

    {Map.values(acc.units), length(acc.seen), Enum.reverse(acc.unresolved)}
  end

  defp read_beam(cwd, group, path, acc) do
    case :beam_lib.chunks(String.to_charlist(path), [:attributes, :exports, :compile_info]) do
      {:ok, {module, chunks}} ->
        add_unit(cwd, group, path, module_name(module), chunks, acc)

      {:error, :beam_lib, reason} ->
        file = Path.relative_to(path, cwd)

        record = %{
          "record" => "unresolved",
          "phase" => "beam",
          "ref" => file,
          "reason" => "cannot read beam file: " <> inspect(reason),
          "file" => file,
          "line" => nil
        }

        %{acc | unresolved: [record | acc.unresolved]}
    end
  end

  defp add_unit(cwd, group, path, name, chunks, acc) do
    if name in acc.seen do
      acc
    else
      unit = beam_unit(cwd, group, path, name, chunks, Map.get(acc.units, name))
      %{acc | units: Map.put(acc.units, name, unit), seen: [name | acc.seen]}
    end
  end

  defp beam_unit(_cwd, _group, _path, _name, chunks, %{} = source_unit) do
    Map.put(source_unit, "attributes", attributes(chunks))
  end

  defp beam_unit(cwd, group, path, name, chunks, nil) do
    attributes = attributes(chunks)

    %{
      "record" => "unit",
      "name" => name,
      "kind" => if("__protocol__/1" in attributes["exports"], do: "protocol", else: "module"),
      "group" => group,
      "file" => source_file(chunks, cwd),
      "line" => nil,
      "loc" => 0,
      "documented" => documented?(path),
      "attributes" => attributes
    }
  end

  defp attributes(chunks) do
    exports =
      chunks[:exports]
      |> Enum.map(fn {name, arity} -> Atom.to_string(name) <> "/" <> Integer.to_string(arity) end)
      |> Enum.sort()

    behaviours =
      chunks[:attributes]
      |> Keyword.get_values(:behaviour)
      |> List.flatten()
      |> Enum.map(&module_name/1)
      |> Enum.sort()

    %{"behaviours" => behaviours, "exports" => exports, "struct" => "__struct__/0" in exports}
  end

  defp module_name(module) do
    module
    |> Atom.to_string()
    |> String.replace_prefix("Elixir.", "")
  end

  defp source_file(chunks, cwd) do
    case chunks[:compile_info][:source] do
      nil ->
        nil

      source ->
        relative = Path.relative_to(List.to_string(source), cwd)
        if Path.type(relative) == :relative, do: relative, else: nil
    end
  end

  defp documented?(path) do
    case Code.fetch_docs(path) do
      {:docs_v1, _anno, _language, _format, %{} = module_doc, _metadata, _docs} ->
        map_size(module_doc) > 0

      _other ->
        false
    end
  end
end
```

4. In `priv/extractors/elixir/extractor.exs`, make three edits:
   - replace the first line with
     `for file <- ["facts.ex", "groups.ex", "source.ex", "beam.ex"] do`;
   - replace the alias line with
     `alias FactsExtractor.{Beam, Facts, Groups, Source}`;
   - replace the whole stub `run_beam/4` with these two functions:

```elixir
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
```

   After these edits the file equals the final version shown in §6 of this
   doc.
5. In `lib/gamio/extract/builtin_elixir.ex`, replace the `@files` line with:

```elixir
  @files ["extractor.exs", "facts.ex", "groups.ex", "source.ex", "beam.ex"]
```

**Red check:** before Do.3, four tests fail: beam is still
`"not requested"`.
**Validate:** `mix test test/gamio/extract/builtin_elixir_test.exs && mix format --check-formatted && mix credo --strict`
**Expect:** exit 0; 10 tests, 0 failures; format clean; Credo prints a line
ending in `found no issues.`
**If it fails:** if `"documented"` is `false` for the beam-only unit, the
`documented?/1` match differs from Do.3. If `"file"` is `nil`, the
relative-path code is not using `cwd`.

### Step 9 — Golden file and determinism test

**Covers:** AC6

**Files:**
- create `test/golden/elixir_single.jsonl`
- edit `test/gamio/extract/builtin_elixir_test.exs` — add two helpers and
  one test

**Do:**
1. Tests first. Add these two helpers directly after `units_by_name/1`:

```elixir
  defp normalize(records) do
    Enum.map(records, fn
      %{"record" => "header"} = header ->
        %{
          header
          | "root" => "/fixture/root",
            "toolchain" => %{"elixir" => "0.0.0", "otp" => "0"},
            "created_at" => "2000-01-01T00:00:00Z"
        }

      record ->
        record
    end)
  end

  defp delete_created_at(records) do
    Enum.map(records, &Map.delete(&1, "created_at"))
  end
```

   Then add this test at the end of the module:

```elixir

  test "extracting twice matches apart from created_at and the golden file" do
    root = project(:single_project, true)
    first = extract(root, "out1.jsonl")
    second = extract(root, "out2.jsonl")

    assert delete_created_at(first) == delete_created_at(second)
    golden = decode_records(Path.expand("test/golden/elixir_single.jsonl"))
    assert normalize(first) == golden
  end
```

2. Run the test file; the new test fails because
   `test/golden/elixir_single.jsonl` does not exist. That is the red check.
3. Create `test/golden/elixir_single.jsonl` with exactly these 20 lines
   (each line is one JSON object; the file ends with one newline). It was
   generated from the code of Steps 4–8 and checked on Elixir 1.19 and
   1.20; the `exports` lists are identical on both.

```json
{"created_at":"2000-01-01T00:00:00Z","extractor":"gamio-extract-elixir","extractor_version":"0.1.0","language":"elixir","record":"header","root":"/fixture/root","schema_version":1,"toolchain":{"elixir":"0.0.0","otp":"0"}}
{"counts":{"unit":6},"message":null,"name":"beam","record":"phase","status":"ok"}
{"counts":{"group":1},"message":null,"name":"groups","record":"phase","status":"ok"}
{"counts":{"symbol":9,"unit":6},"message":null,"name":"source","record":"phase","status":"ok"}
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

**Red check:** before Do.3, the new test fails with a `File.Error` for
`test/golden/elixir_single.jsonl`.
**Validate:** `mix test test/gamio/extract/builtin_elixir_test.exs && mix format --check-formatted && mix credo --strict`
**Expect:** exit 0; 11 tests, 0 failures; format clean; Credo prints a line
ending in `found no issues.`
**If it fails:** read the assertion diff line by line. A difference in an
`exports` list only (another toolchain): stop and report the two lists.
Any other difference: compare the golden file with the block in Do.3 first
(a copy error), then stop and report.

### Step 10 — Collect integration: options, built-in branch, test updates

**Covers:** AC1, AC5 (collect counts), AC10, AC11, AC12

**Files:**
- edit `lib/gamio/commands/collect.ex` — replace the whole file
- edit `test/gamio/commands/collect_test.exs`

**Do:**
1. Tests first. In `test/gamio/commands/collect_test.exs`:
   1. Replace the line `alias Gamio.Test.Sandbox` with
      `alias Gamio.Test.{ElixirProject, Sandbox}`.
   2. In each of these four tests — `"fails with the captured output when
      the extractor exits non-zero and stores nothing"`, `"writes the store
      under the root by default and honors --db"`, `"creates
      .gamio/.gitignore and keeps git status clean"` and `"a phase reported
      failed rejects the collect"` — make these replacements and nothing
      else (elixir is built in now, so the fake PATH extractor stands for
      go):
      - every `File.write!(Path.join(root, "mix.exs"), "defmodule Sample do end\n")`
        becomes `File.write!(Path.join(root, "go.mod"), "module sample\n")`
        (and the same for `root_two`);
      - every `"gamio-extract-elixir"` becomes `"gamio-extract-go"`;
      - in the first of the four tests, `The extractor for \"elixir\"`
        becomes `The extractor for \"go\"`.
   3. In the test `"fails whole when one language has no extractor"`,
      delete the three lines that create `bin` and write the fake
      `gamio-extract-elixir`, and change `with_path(bin, fn ->` to
      `with_path(nil, fn ->`. Keep both marker files and the assertion
      (elixir now resolves built in, so only go is missing).
   4. Replace the whole test
      `"looks for gamio-extract-elixir for a mix.exs and stores the run when it exits 0"`
      with:

```elixir
  test "collect runs the built-in elixir extractor on a generated project and stores the run" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)
    ElixirProject.single_project(root)
    ElixirProject.compile_project(root)
    ElixirProject.track(root)

    assert {:ok, %{data: data}} = call(root)
    assert data["run_id"] == 1

    assert data["counts"] == %{
             "phase" => 3,
             "edge_kind" => 0,
             "group" => 1,
             "group_edge" => 0,
             "unit" => 6,
             "symbol" => 9,
             "edge" => 0,
             "unresolved" => 0
           }

    [source] = data["sources"]
    assert Enum.map(source["phases"], & &1["status"]) == ["ok", "ok", "ok"]
    assert File.exists?(Path.join(root, ".gamio/facts.db"))
  end
```

   5. Leave `"refuses a dirty tree and runs no extractor"` unchanged.
   6. Add these helpers and tests at the end of the module (before its
      final `end`):

```elixir
  defp generated(generator, compile?) do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)
    apply(ElixirProject, generator, [root])
    if compile?, do: ElixirProject.compile_project(root)
    ElixirProject.track(root)
    root
  end

  defp db_path(root), do: Path.join(root, ".gamio/facts.db")

  test "collect stores an umbrella project's groups" do
    root = generated(:umbrella_project, true)

    assert {:ok, %{data: data}} = call(root)
    assert data["counts"]["group"] == 2
    assert data["counts"]["group_edge"] == 1
    assert data["counts"]["unit"] == 2
    assert data["counts"]["symbol"] == 2
  end

  test "phases source records the other phases skipped and stores the run" do
    root = generated(:single_project, false)

    assert {:ok, %{data: data}} = call(root, %{"phases" => "source"})
    [source] = data["sources"]

    assert Map.new(source["phases"], &{&1["name"], {&1["status"], &1["message"]}}) == %{
             "groups" => {"ok", "recorded to support the requested phases"},
             "source" => {"ok", nil},
             "beam" => {"skipped", "not requested"}
           }

    assert data["counts"]["group"] == 1
    assert data["counts"]["unit"] == 6
    assert data["counts"]["symbol"] == 9
  end

  test "an unknown or duplicate phase fails naming the valid phases" do
    root = generated(:single_project, false)

    for value <- ["xref", "source,source", ""] do
      assert call(root, %{"phases" => value}) ==
               {:error,
                ~s(Option --phases needs a comma-separated subset of source, beam, groups, got "#{value}".)}
    end

    refute File.exists?(db_path(root))
  end

  test "a bad include-deps value fails naming true or false" do
    root = generated(:single_project, false)

    assert call(root, %{"include-deps" => "yes"}) ==
             {:error, ~s(Option --include-deps needs "true" or "false", got "yes".)}

    refute File.exists?(db_path(root))
  end

  test "phases on a mixed-language project fails naming the languages" do
    root = Sandbox.git_repo()
    on_exit(fn -> File.rm_rf!(root) end)
    File.write!(Path.join(root, "mix.exs"), "defmodule Sample do end\n")
    File.write!(Path.join(root, "go.mod"), "module sample\n")
    track(root)

    assert call(root, %{"phases" => "source"}) ==
             {:error,
              "Options --phases and --include-deps apply only to elixir, but the detected languages are elixir, go."}

    refute File.exists?(db_path(root))
  end

  test "a runtime.exs needing a missing env var fails naming the variable" do
    root = generated(:runtime_project, false)
    previous = System.get_env("GAMIO_TEST_MISSING_ENV")
    System.delete_env("GAMIO_TEST_MISSING_ENV")

    on_exit(fn ->
      if previous, do: System.put_env("GAMIO_TEST_MISSING_ENV", previous)
    end)

    assert {:error, message} = call(root)

    assert String.starts_with?(
             message,
             ~s{The extractor for "elixir" (mix) exited with status 1: }
           )

    assert String.contains?(message, "GAMIO_TEST_MISSING_ENV")
    refute File.exists?(db_path(root))
  end

  test "dependency facts are excluded by default and recorded with include-deps" do
    root = generated(:path_dep_project, true)

    assert {:ok, %{data: data}} = call(root)
    assert data["counts"]["group"] == 1
    assert data["counts"]["unresolved"] == 1
    assert data["counts"]["unit"] == 6

    other_dir = Sandbox.tmp_dir()
    on_exit(fn -> File.rm_rf!(other_dir) end)
    other = Path.join(other_dir, "deps.db")

    assert {:ok, %{data: with_deps}} = call(root, %{"include-deps" => "true", "db" => other})
    assert with_deps["counts"]["group"] == 2
    assert with_deps["counts"]["group_edge"] == 1
    assert with_deps["counts"]["unresolved"] == 0
    assert with_deps["counts"]["unit"] == 7
    assert with_deps["counts"]["symbol"] == 10
  end
```

2. Run `mix test test/gamio/commands/collect_test.exs`; the rewritten
   built-in test and the new tests fail (collect still looks elixir up on
   PATH and rejects the new options). That is the red check.
3. Replace the whole content of `lib/gamio/commands/collect.ex` with the
   block below. The options are parsed before the clean-tree check, so a
   bad value never touches git; the mixed-language rule runs after
   detection and before any extractor; elixir runs after the external
   extractors, into the same temporary directory.

```elixir
defmodule Gamio.Commands.Collect do
  @moduledoc """
  The `collect` command: checks a clean repository, runs one extractor per
  language and stores one run of all the facts files.

  Elixir runs built in (`Gamio.Extract.BuiltinElixir`); the `phases` and
  `include-deps` options apply to it only.
  """

  alias Gamio.Commands.Options
  alias Gamio.Extract.BuiltinElixir
  alias Gamio.Extract.Runner
  alias Gamio.Facts.Reader

  @phases ["source", "beam", "groups"]

  @doc """
  Detects the project's languages, runs their extractors and stores one run.

  The repository must be clean before anything runs; a missing extractor,
  a non-zero exit, a timeout or a failed phase fails the whole collect and
  stores nothing. The temporary directory of the extractors is removed on
  every path.
  """
  @spec run([String.t()], map(), keyword()) :: {:ok, map()} | {:error, String.t()}
  def run(args, opts, adapters) do
    with {:ok, opts} <-
           Options.validate(opts, "collect", ["root", "language", "db", "phases", "include-deps"]),
         :ok <- require_no_args(args),
         {:ok, include_deps, include_deps_given?} <- parse_include_deps(opts),
         {:ok, phases, phases_given?} <- parse_phases(opts) do
      elixir_opts = [phases: phases, include_deps: include_deps]
      collect(opts, elixir_opts, phases_given? or include_deps_given?, adapters)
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

  defp parse_phases(_opts), do: {:ok, @phases, false}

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
      warnings = Enum.flat_map(files, & &1.warnings)
      {:ok, %{data: summary(run_id, root, sha, files), warnings: warnings}}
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
    ~s(Option --phases needs a comma-separated subset of source, beam, groups, got "#{value}".)
  end

  defp o9(languages) do
    "Options --phases and --include-deps apply only to elixir, " <>
      "but the detected languages are #{Enum.join(languages, ", ")}."
  end

  defp o3a, do: ~s(Command "collect" takes no arguments.)
end
```

**Red check:** before Do.3, the rewritten and new tests fail.
**Validate:** `mix compile --warnings-as-errors && mix format --check-formatted && mix test && mix credo --strict`
**Expect:** exit 0 on every command; `mix test` reports 0 failures
(`collect_test.exs` has 20 tests); Credo prints a line ending in
`found no issues.`
**If it fails:** a Mix error from the one-line `mix.exs` of a test means a
Do.1 replacement was missed in that test; apply it. Do not make collect
look up `gamio-extract-elixir` again.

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
   `` `phases` (default `source,beam,groups`), `include-deps` (`true` or `false`, default `false`); both apply to elixir only ``.
3. Change nothing else in the file. If either old text is not found
   exactly, stop and report the current row.

**Validate:** `grep -n "Elixir extractor (source, BEAM and app phases) | built" .opencode/docs/architecture.md && grep -n "both apply to elixir only" .opencode/docs/architecture.md && mix credo --strict`
**Expect:** both greps print their lines; Credo prints a line ending in
`found no issues.`
**If it fails:** stop and report; do not reword the rows beyond Do.1–Do.2.

## 5. Final validation

Run every check in order after the last step. All must pass. Paste the
summary line of each.

| # | Command | Expect |
| --- | --- | --- |
| 1 | `mix format --check-formatted` | exit 0 |
| 2 | `mix credo --strict` | a line ending in `found no issues.` |
| 3 | `mix compile --warnings-as-errors` | exit 0 |
| 4 | `mix test` | exit 0, 0 failures |
| 5 | `mix test --cover` | a `Total` line at least the baseline recorded in Preconditions (about 88% when this doc was checked) |
| 6 | `mix escript.build` | exit 0, `./gamio` exists |
| 7 | `./gamio __no_such_command__` | exit 1, one JSON document with `"ok":false` |
| 8 | `mix docs` | exit 0 |
| 9 | `grep -rn "IO.puts" lib priv/extractors \| grep -v lib/gamio/interface/cli.ex` | no lines |
| 10 | `grep -rn "to_atom" lib priv test/support` | no lines |
| 11 | `grep -rn "Mix.Dep" lib priv` | no lines |
| 12 | `grep -rn "truncated" lib` | no lines |

Acceptance criteria. Each one must be proven by a check that passed.

| AC | Proven by | Command | Expect |
| --- | --- | --- | --- |
| AC1 | `Gamio.Commands.CollectTest` "collect runs the built-in elixir extractor on a generated project and stores the run" and "collect stores an umbrella project's groups" | `mix test test/gamio/commands/collect_test.exs` | exit 0 |
| AC2 | `Gamio.Extract.BuiltinElixirTest` "source phase records merged symbols with complexity and doc/spec flags" | `mix test test/gamio/extract/builtin_elixir_test.exs` | exit 0 |
| AC3 | `Gamio.Extract.BuiltinElixirTest` "beam phase writes behaviours, struct and exports" and "beam phase creates a unit for a compiled module whose source is gone" | `mix test test/gamio/extract/builtin_elixir_test.exs` | exit 0 |
| AC4 | `Gamio.Extract.BuiltinElixirTest` "groups phase records umbrella children and their dependency edge" | `mix test test/gamio/extract/builtin_elixir_test.exs` | exit 0 |
| AC5 | `Gamio.Extract.BuiltinElixirTest` "an unrecorded dependency is unresolved and recorded groups exclude it" and "an unparsable source file is unresolved and other files still record", plus the collect counts in "dependency facts are excluded by default and recorded with include-deps" | `mix test test/gamio/extract/builtin_elixir_test.exs test/gamio/commands/collect_test.exs` | exit 0 |
| AC6 | `Gamio.Extract.BuiltinElixirTest` "extracting twice matches apart from created_at and the golden file" | `mix test test/gamio/extract/builtin_elixir_test.exs` | exit 0 |
| AC7 | `Gamio.Extract.BuiltinElixirTest` "an uncompiled project skips the beam phase and still records source" | `mix test test/gamio/extract/builtin_elixir_test.exs` | exit 0 |
| AC8 | The full suite on CI rows 1.18.6, 1.19.7 and 1.20.5 (`.github/workflows/ci.yml`), whose extractor tests run the extractor for real; no step edits `mix.exs`, so the target gains no dependency | `mix test` | exit 0 locally; exit 0 on each CI row |
| AC9 | `Gamio.Extract.BuiltinElixirTest` "the target's mix.exs, sources and mix.lock are unchanged by a run" | `mix test test/gamio/extract/builtin_elixir_test.exs` | exit 0 |
| AC10 | `Gamio.Extract.BuiltinElixirTest` "an unrecorded dependency is unresolved and recorded groups exclude it" and `Gamio.Commands.CollectTest` "dependency facts are excluded by default and recorded with include-deps" | `mix test test/gamio/extract/builtin_elixir_test.exs test/gamio/commands/collect_test.exs` | exit 0 |
| AC11 | `Gamio.Commands.CollectTest` "phases source records the other phases skipped and stores the run" and "an unknown or duplicate phase fails naming the valid phases" | `mix test test/gamio/commands/collect_test.exs` | exit 0 |
| AC12 | `Gamio.Commands.CollectTest` "a runtime.exs needing a missing env var fails naming the variable" and `Gamio.Extract.RunnerTest` "start/2 keeps the whole captured output and replaces invalid UTF-8" | `mix test test/gamio/commands/collect_test.exs test/gamio/extract/runner_test.exs` | exit 0 |

AC8's CI rows are the one check no local command can observe; every other
row is proven locally by the commands above.

## 6. Reference: the final entry script

After Step 8, `priv/extractors/elixir/extractor.exs` is exactly:

```elixir
for file <- ["facts.ex", "groups.ex", "source.ex", "beam.ex"] do
  Code.require_file(file, __DIR__)
end

defmodule FactsExtractor.Main do
  @moduledoc false

  alias FactsExtractor.{Beam, Facts, Groups, Source}

  def run(argv) do
    args = parse_args(argv, %{})
    cwd = File.cwd!()
    requested = String.split(args["phases"], ",")

    {groups_phase, internal, {groups, edges, groups_unresolved}} =
      run_groups(cwd, requested, args["include-deps"] == "true")

    {source_phase, source_units, symbols, source_unresolved} =
      run_source(cwd, requested, internal)

    {beam_phase, units, beam_unresolved} = run_beam(cwd, requested, internal, source_units)

    Facts.write(
      args["out"],
      Facts.header(args["root"], args["extractor-version"]),
      [groups_phase, source_phase, beam_phase],
      groups,
      edges,
      units,
      symbols,
      groups_unresolved ++ source_unresolved ++ beam_unresolved
    )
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
    if "source" in requested do
      {units, symbols, unresolved} = Source.collect(cwd, internal)

      counts =
        Facts.counts([
          {"unit", length(units)},
          {"symbol", length(symbols)},
          {"unresolved", length(unresolved)}
        ])

      {Facts.phase("source", "ok", nil, counts), units, symbols, unresolved}
    else
      {Facts.phase("source", "skipped", "not requested", %{}), [], [], []}
    end
  rescue
    error -> {Facts.phase("source", "failed", Exception.message(error), %{}), [], [], []}
  end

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

Facts for later features (004 and 005 extend this extractor): records are
encoded with Elixir's built-in `JSON.encode!/1` (there is no `json.ex`); the launcher
module is `Gamio.Extract.BuiltinElixir` with its file list in `@files`; the
extractor test module is `Gamio.Extract.BuiltinElixirTest` in
`test/gamio/extract/builtin_elixir_test.exs`; the entry is
`FactsExtractor.Main` with one `run_<phase>` function per phase;
`FactsExtractor.Facts.write/8` takes `(path, header, phases, groups,
group_edges, units, symbols, unresolved)`; phase `counts` list only numbers
greater than 0 (`FactsExtractor.Facts.counts/1`); every path is relative to
`File.cwd!()`.
