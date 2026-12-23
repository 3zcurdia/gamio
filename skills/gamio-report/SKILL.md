---
name: gamio-report
description: Create a browsable architecture report of an Elixir project as Livebook notebooks (.livemd) with gamio, in the structure of archeometer's `mix arch.report --format livemd` - an index of the umbrella's apps and one notebook per app with size, complexity, core modules, dependency cycles, building blocks, public API, Ecto, OTP and test coverage. Use when the user asks for a gamio report, an archeometer-style report, a Livebook or livemd of the codebase, or a full architecture report to keep or share. For a single question about the code use the gamio skill.
allowed-tools: Bash(gamio help), Bash(gamio runs:*)
---

# Gamio report

`scripts/gamio_report.exs`, in the directory of this skill, writes the
notebooks. It only reads the gamio store. Do not write the notebooks by hand.

It needs `gamio` on `PATH` and Elixir 1.18 or newer. Livebook is needed only
to run the cells: the tables and pictures are already in the files.

## Workflow

Run everything from the root of the target project.

1. Collect a run that has all the sections. The default phases of `collect`
   leave out Ecto and coverage:

       gamio collect --phases source,beam,groups,xref,tests,ecto

   For the coverage section, also import cover data. Ask before you run the
   test suite of the user:

       mix test --cover --export-coverage gamio
       gamio collect --phases source,beam,groups,xref,tests,ecto,coverage --coverage cover/gamio.coverdata

   An umbrella writes one file per child: repeat
   `--coverage apps/NAME/cover/gamio.coverdata`.
   Skip this step when `gamio runs` shows a run that is not `stale` and the
   user does not need the missing sections.
2. `collect` refuses a dirty git tree. Never stash or commit to get past
   this. Tell the user, or use the older run and say that it is stale.
3. Create the notebooks, with the full path of the script:

       elixir SKILL_DIR/scripts/gamio_report.exs

4. Read the notebooks. Then give the user the paths and the few facts that
   matter most: the cycles, the most complex functions and the core modules,
   with file and line.

## Options of the script

| Option | Meaning |
|---|---|
| `--out DIR` | Where to write; default `.gamio/report`, which git ignores |
| `--app NAME` | Only this app; repeat it for more |
| `--limit N` | Rows of each "top" table; default 10 |
| `--run ID` | An older run; default the newest |
| `--db FILE`, `--root DIR` | A store or a project in another place |
| `--gamio FILE` | A gamio that is not on `PATH` |
| `--force` | Replace the notebooks that are there |

It prints one JSON line with the `notebooks`, the `run_id`, and whether the
run is `stale`. An error goes to stderr with exit status 1.

## Structure

| Notebook | Sections |
|---|---|
| `index.livemd`, only with two or more apps | Project structure (apps, modules, lines, schemas, app graph), Applications |
| `APP.livemd` | Size with treemap, Complexity, Core Modules, Dependency Cycles with the matrix, Building Blocks, Public API, Ecto, OTP, Test Coverage |

Each ends with an Explore section whose cells the user can change.

## Rules

- `--force` deletes changes that the user made in the notebooks. Ask first, or
  use another `--out`.
- Keep the `files/` directory next to the notebooks: it holds the pictures.
- A section that says "Not collected" is not an empty result. Say so.
- Without Graphviz the graphs are Mermaid blocks and the matrix is text. Tell
  the user; do not install it yourself.
- The cells hold the paths of gamio and of the store on this machine. On
  another machine the notebooks can be read, but the cells do not run.
- Do not write to a directory of the project that git tracks unless the user
  names it: the next `collect` refuses a dirty tree.
- To open them: `livebook server .gamio/report/index.livemd`, or
  `APP.livemd` for a project with one app.
