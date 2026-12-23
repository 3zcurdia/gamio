# AGENTS.md

## What this is

`gamio` is an Elixir/Mix library plus the escript `gamio` (`:gamio`, v0.1.0) — a software
archaeology tool built for Elixir projects first and open to other languages. It runs as a
standalone CLI, outside the analysed project, which never depends on it (decision D-12).
Facts enter its store only through a facts file written by a language extractor
(`.opencode/docs/facts-format.md`, decision D-13); the Elixir extractor is built in and runs
inside the target with `mix run --no-start` (decision D-14). Features 000–006 are built: the
output contract (`Gamio.API`), the escript entry (`Gamio.Interface.CLI`), the facts reader, the
SQLite store, git history, sixteen analyses and the commands `collect`, `ingest`, `runs`,
`describe`, `query`, `find`, `module`, `graph`, `analyze`, `report`, `diff` and `help`.
Dependencies: `exqlite`, `jason`, `credo` (dev/test) and `ex_doc` (dev). There is no `config/` and no Dialyzer or Sobelow — do not reference tooling
that isn't wired up.

The full contract (layers, design rules, testing contract, decisions D-1…D-16) is in
`.opencode/docs/architecture.md`. Read it before planning a change; this file is the short
version. Its section 9 lists where the code does not meet the contract yet.

Toolchain: `elixir: "~> 1.18"` in `mix.exs` (locally 1.20.3 on OTP 29). CI
(`.github/workflows/ci.yml`) runs Elixir 1.18.6, 1.19.7 and 1.20.5, so no function
or option newer than Elixir 1.18 may be used (decision D-15). No `.tool-versions`.

## Commands

```
mix deps.get
mix compile --warnings-as-errors          # add --force to recompile everything
mix format --check-formatted
mix credo --strict
mix test                                  # everything in test/
mix test test/gamio/api_test.exs:6        # single test by line
mix test --cover                          # read the "Total" line; it exits 1 below the default 90% threshold
mix escript.build                         # writes ./gamio
mix docs
./gamio __no_such_command__               # one JSON document, exit status 1
```

## Code rules

- Atoms are written in lower case (`:one_for_one`, never `:ONE_FOR_ONE`).
- Never turn a string into an atom: no `String.to_atom/1`, no
  `String.to_existing_atom/1`, no `List.to_atom/1` — on any input, ever.
  User input, file content and database values stay strings.
- Atoms exist only because a literal in the source defines them. Nothing
  creates one at runtime, so the atom table never grows from input.
- A function that can fail returns `{:ok, value}` or `{:error, reason}`. Branch on results
  with pattern matching, multi-clause functions and `with`, not with `try`/`rescue`.
  At the `Gamio.API` boundary `reason` is a plain string (decision D-8). `raise` is only
  for programmer errors, and its message names the input that caused it.
- Use a process (GenServer, Agent, Task) only for state or concurrency, never to organise
  code. Start it under `Gamio.Supervisor`; use `Registry` for process discovery and ETS for
  data that many processes read.
- Reach outside systems (SQLite, files, git) through a behaviour in `lib/gamio/ports/`.
  Each implementation declares `@behaviour` and marks callbacks with `@impl true`.
- Every module has `@moduledoc` (or `@moduledoc false` if internal); every public function
  has `@doc` and `@spec`.
- Prefer the standard library and the installed dependencies. A new dependency needs a
  decision recorded in `architecture.md` first.

## Quality gates (before a change is done)

- `mix compile --warnings-as-errors`: zero warnings, new or old.
- `mix format --check-formatted`: zero violations.
- `mix credo --strict`: zero violations (the project is clean today).
  Build docs run it in every step's validation, not only at the end.
- `mix test`: passes. Run the tests of the files you changed while working, the full
  suite before you finish.
- Every new public function or module has tests. Test coverage (the `Total` line of
  `mix test --cover`, 93.64% on 2026-12-23) does not go down, except in a change that only
  removes code.

## Git and pull requests

- Stage files by name. Never `git add .`, `git add -A` or `git add *`. Run `git status`
  before every commit.
- Never commit build artifacts or local files: `_build/`, `deps/`, `doc/`, `cover/`,
  `tmp/`, `erl_crash.dump`.
- A change holds only what its feature needs. No unrelated refactors or clean-ups; small
  fixes on the path you are already changing are fine.
- Keep a pull request at or under 300 lines of net new code. Exceptions: mechanical
  renames, mass deletions, scaffolding, agent Markdown files, and code whose size is
  mostly test branches.
- Commit messages are meaningful: a title under 50 characters, details in the body.

## Changing these rules

When the user asks for a style or standard change, decide its scope first:

- **This session only** (a debugging aid, a one-off preference): apply it; change no file.
- **Project rule** (it improves quality for every future change): add it here and, if it
  is a design rule, to `.opencode/docs/architecture.md` section 5 — with an example and
  the reason.

## Gotchas

- `iex>` examples in `@doc` run only when the module's test calls `doctest`, as the tests of
  `Gamio.DSM` and `Gamio.Centrality` do. A module that adds examples adds that line too.
- Create temporary directories with `Gamio.TempDir.create/1` (tests: `Sandbox.tmp_dir/0`).
  `System.unique_integer/1` is unique only inside one VM: two `gamio` programs once shared a
  directory and stored each other's facts.
- Bind SQLite values with `Gamio.Store.SQLite.bind/2`; exqlite raises on an integer beyond
  64 bits, which would print a stack trace instead of the JSON document.
- `mix.exs` declares `mod: {Gamio.Application, []}` with `extra_applications: [:logger]`.
  `Gamio.Application` starts `Gamio.Supervisor` (`:one_for_one`) with an empty child list —
  add processes there rather than starting a second supervision tree.
- `.formatter.exs` includes `config/**/*.{ex,exs}` in its inputs even though `config/` does
  not exist yet; that is intentional, not a stale path.
- Stdout belongs to the one JSON document the escript prints. Nothing else writes to it;
  extractor output is captured. JSON is always the default; text (Markdown, tables) is
  printed only when the caller passes an explicit `--format` (decision D-16). Strings
  from outside Gamio pass `String.replace_invalid/1` so `Jason.encode!` never raises. `System.halt/1` appears only in the escript's `main/1`.
- The core is language-neutral (design rule 15): only `lib/gamio/extract/` and
  `priv/extractors/` may know a language. Anything language-specific in the store is data
  (kinds, `attributes`), never a column.
- The Elixir extractor (`priv/extractors/elixir/`) runs in the *target's* VM, compiled by the
  target's Elixir: no dependencies (it encodes with Elixir's built-in `JSON`), Elixir 1.18-compatible,
  public Mix APIs only — never the private `Mix.Dep.*` functions archeometer relied on.
- The escript cannot load exqlite's native library from inside its archive; feature 001
  extracts it to the user cache directory first (decision D-12).
