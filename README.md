# Gamio

Gamio is a software archaeology tool for Elixir projects. It digs through the code, the
history, and the structure of a codebase, and reports what it finds as a clear map of the
project's patterns and connections.

Gamio runs as a standalone command-line program: you install it once, point it at a
project's directory, and it never becomes a dependency of the project it analyses.

## Installation

    mix escript.install hex gamio

The `gamio` executable lands in `~/.mix/escripts`; add that directory to your
`PATH`. Gamio needs Erlang/OTP on the machine, and analysing an Elixir project
also needs that project's own `mix` on `PATH`.

## Quick start

From the root of the project you want to analyse (a clean git repository):

    gamio collect

`collect` runs the language extractors, reads the git history and stores
everything as one snapshot — a *run* — in `<root>/.gamio/facts.db`. Each
`collect` adds a new run and overwrites nothing. Then ask questions of the
newest run:

    gamio runs
    gamio describe
    gamio analyze coupling.cycles
    gamio report --profile overview --format md

Run `gamio help` (or `gamio <command> --help`) at any time to list every
command with its options.

## Output

Every command prints exactly one JSON document and exits with status 0 on
success, 1 on failure:

    {"ok": true, "data": {...}}
    {"ok": false, "error": "..."}

JSON is the default on every command, and errors are always JSON. A few
commands also print human-readable text, but only when you pass an explicit
`--format md` or `--format table`. Lists that can grow with the project are
capped and report their full `total` and any `truncated` remainder, so the
output stays small enough for an agent's context.

## Usage guide

### Collect and ingest

`collect` builds a run from the project itself. A dirty git repository is
refused; a directory that is not a git repository (or has no commit yet) is
still collected, with the history recorded as skipped.

    gamio collect                                   # everything detected, default phases
    gamio collect --root path/to/project            # explicit root
    gamio collect --phases source,beam,groups,xref  # choose extraction phases (no test modules)
    gamio collect --include-deps true               # also record dependency facts
    gamio collect --db path/to/store.db             # explicit store file

With the optional importers:

    mix test --cover --export-coverage NAME         # writes cover/NAME.coverdata
    gamio collect --coverage cover/NAME.coverdata

    # an umbrella writes one file per child: repeat the option
    gamio collect --coverage apps/a/cover/NAME.coverdata --coverage apps/b/cover/NAME.coverdata

    mix credo --format json > credo.json
    gamio collect --credo-json credo.json

`phases` also accepts `coverage`, `credo` and `ecto` (the Ecto phase records
the schemas and each association with its kind and name). The Elixir-only
options are refused for other languages.

The modules in test files are recorded too, by the `tests` phase. `analyze`,
`graph`, `report` and `diff` leave them out unless you pass `--include-tests`.
References from tests into your code are not recorded yet.

`ingest` stores a facts file written by any extractor, without running one.
The root it names (or `--root`) must be a clean git repository, and no git
history is collected, so use `collect` when you need the history analyses:

    gamio ingest path/to/facts.jsonl --root .

### Explore a run

Read commands take `--run ID` to choose a snapshot (default: the newest) and
`--db PATH` to choose the store (default: `<root>/.gamio/facts.db`).

    gamio runs --limit 5
    gamio describe --topic tables        # or edge_kinds, analyses, table:units

    gamio module MyApp.Accounts --depth 2

    gamio graph --scope unit:MyApp.Accounts --depth 2         # collapsed edges
    gamio graph --scope group:my_app --edge-kinds remote_call,macro
    gamio graph --scope namespace:MyApp.Billing --mermaid     # one namespace, with Mermaid text
    gamio graph --scope units:MyApp.A,MyApp.B,MyApp.C         # chosen modules
    gamio graph --level group                                 # which application depends on which
    gamio graph --scope namespace:MyApp --matrix              # dependency matrix
    gamio graph --level group --image docs/apps.svg           # a picture: .svg, .png or .dot

    gamio find --entity units --where '{"language":"elixir"}' --limit 20
    gamio find --entity edges --where '{"kind":"remote_call"}' --fields '["from_unit","to_unit"]'

    gamio query "SELECT name, loc FROM units ORDER BY loc DESC" --limit 10
    gamio query "SELECT name FROM units WHERE loc > ?" --params '[100]'

In the matrix a row depends on the column and dependencies come first, so a
number above the diagonal closes a cycle. `--image` draws the matrix when
`--matrix` is given and the graph otherwise. `.svg` and `.png` need
[Graphviz](https://graphviz.org); `.dot` does not. Pictures inside the
analysed repository make it dirty: commit or ignore them before the next
`collect`.

`runs` lists snapshots newest first and marks each one `stale` when the
current git `HEAD` differs from the run's commit. `describe` documents the
store's tables and columns, the edge kinds the run declares, and the analyses
available for its languages. `find` is a structured query without SQL;
`query` runs one read-only `SELECT` (or `WITH … SELECT`) with `?` parameters
and is scoped to the chosen run. Both page with `--limit` and `--cursor`.

### Analyse

    gamio analyze coupling.hubs
    gamio analyze coupling.hubs --params '{"limit": 5}'
    gamio analyze hygiene.dead_candidates --format md
    gamio analyze complexity.hotspots --format table
    gamio analyze size.largest_modules --params '{"scope": "group:my_app"}'   # one application

Each finding carries file and line evidence you can open and check. The
catalog (also listed by `gamio describe --topic analyses`):

| Analysis | Question it answers |
| --- | --- |
| `size.largest_modules` | Where is the bulk of the code? |
| `complexity.hotspots` | Which functions are the most complex? |
| `coupling.hubs` | Which modules have the highest in and out degree? |
| `coupling.cycles` | Which modules form cycles, and what layering avoids them? |
| `coupling.compile_time_chains` | Which modules cause wide recompilations? (Elixir) |
| `boundaries.cross_app` | Which group edges break the allowed layering? |
| `boundaries.namespace_leaks` | Where does outside code call into `Foo.Internal.*`? (Elixir) |
| `hygiene.undocumented_public` | Which public functions have no documentation or spec? |
| `hygiene.dead_candidates` | Which public functions have no inbound reference? |
| `risk.untested_complexity` | Which code is complex and poorly covered? (Elixir, needs coverage data) |
| `data.ecto_graph` | How are Ecto schemas associated? (Elixir, needs the `ecto` phase) |
| `history.churn_hotspots` | Which files changed most in the window? |
| `history.bus_factor` | How concentrated is authorship, and what risk does it show? |
| `history.bug_clusters` | Which files collect bug-fix commits and risk overlap? |
| `history.momentum` | How has commit activity changed over time? |
| `history.firefighting` | How many emergency or revert commits appear in the window? |

### Report and diff

    gamio report --profile overview              # JSON document, Markdown under data.markdown
    gamio report --profile boundaries --format md
    gamio report --profile risk --format md --scope MyApp
    gamio report --profile overview --format md --images img > overview.md

    gamio diff --from 1 --to 2

`report` composes a fixed profile of analyses plus dependency diagrams into
one Markdown document (`overview`, `boundaries` or `risk`). `--scope` takes a
namespace or `group:NAME`. `--images DIR` writes the diagrams and the
dependency matrix as SVG files (or `--image-format png|dot`) and links them in
the Markdown. The links hold DIR as you wrote it, so save the Markdown in the
directory you run the command from. `diff` compares
two runs: units added and removed, cycles that appeared or disappeared, and
metric deltas between the snapshots.

## Languages

Elixir is built in. Other languages plug in through external
`gamio-extract-<language>` executables on your `PATH` that write a facts
file; `collect` runs them and stores their facts in the same run.

## Credits

Gamio is inspired by archeometer (MIT), which is no longer maintained.
