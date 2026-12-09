# AGENTS.md

## What this is

`gamio` is an Elixir/Mix library (`:gamio`, v0.1.0) — per `README.md`, a software archaeology
tool for Elixir projects. It is still the `mix new` scaffold: `Gamio.hello/0` and an empty
supervision tree are the only code. No `config/`, no `mix.lock`, no CI, no linter
(Credo/Dialyzer) — do not reference tooling that isn't wired up.

Toolchain: Elixir `~> 1.20` (locally 1.20.3 on OTP 29). No `.tool-versions`, so version
pinning is only in `mix.exs`.

## Commands

```
mix deps.get                              # no-op until deps are added
mix compile --warnings-as-errors --force  # preferred compile check
mix format                                # .formatter.exs covers mix.exs, lib/, test/, config/
mix format --check-formatted              # currently clean
mix test                                  # 2 tests: 1 doctest + 1 unit test
mix test test/gamio_test.exs:5            # single test by line
```

## Gotchas

- `test/gamio_test.exs` runs `doctest Gamio`, so every `iex>` example in `Gamio`'s
  `@moduledoc`/`@doc` is executed as a test.
- `mix.exs` already declares `mod: {Gamio.Application, []}` with
  `extra_applications: [:logger]`. `Gamio.Application` starts `Gamio.Supervisor`
  (`:one_for_one`) with an empty child list — add processes there rather than starting a
  second supervision tree.
- `.formatter.exs` includes `config/**/*.{ex,exs}` in its inputs even though `config/` does
  not exist yet; that is intentional, not a stale path.
