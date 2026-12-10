# Gamio

Gamio is a software archaeology tool for Elixir projects. It digs through the code, the
history, and the structure of a codebase, and reports what it finds as a clear map of the
project's patterns and connections.

## Installation

Gamio is a command-line tool. You do not add it to a project's dependencies:
you build it once and point it at any Mix project.

Gamio is not released yet. To build it from source, run these commands in a
clone of the repository:

    mix deps.get
    mix escript.build

They create a `gamio` executable in the repository root. It needs Erlang/OTP
on the machine and nothing else.

Gamio is inspired by archeometer (MIT), which is no longer maintained.
