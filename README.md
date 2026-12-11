# Gamio

Gamio is a software archaeology tool for Elixir projects. It digs through the code, the
history, and the structure of a codebase, and reports what it finds as a clear map of the
project's patterns and connections.

## Installation

Gamio is a command-line tool. You do not add it to the project you analyse:
you install it once and point it at a project's directory.

    mix escript.install hex gamio

Gamio is not released yet. To install it from source, run this in a clone of
the repository:

    mix deps.get
    mix escript.install

Either way the `gamio` executable lands in `~/.mix/escripts`; add that
directory to your `PATH`. It needs Erlang/OTP, and analysing an Elixir
project also needs that project's own `mix`.

Gamio is built for Elixir projects first. Other languages plug in through
extractors that write a facts file (see `.opencode/docs/facts-format.md`).

Gamio is inspired by archeometer (MIT), which is no longer maintained.
