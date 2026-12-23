---
name: gamio
description: Analyse the structure and git history of a codebase, Elixir first, with the gamio CLI. Use for dependency cycles, coupling, hubs, who calls a module, impact of a change, complexity hotspots, dead code, namespace leaks, bus factor, churn, Ecto schema associations, which umbrella app depends on which, or an architecture overview of an Elixir project. Also use it to draw a dependency graph, a dependency matrix (DSM) or an Ecto diagram as an SVG, PNG or DOT image. Not for finding a plain string or reading one file.
allowed-tools: Bash(gamio help), Bash(gamio runs:*), Bash(gamio describe:*), Bash(gamio analyze:*), Bash(gamio module:*), Bash(gamio graph:*), Bash(gamio find:*), Bash(gamio query:*), Bash(gamio report:*), Bash(gamio diff:*)
---

# Gamio

Run from the target project's root. Every command prints one JSON document:
`{"ok": true, "data": ...}` or `{"ok": false, "error": "..."}`.

## Workflow

1. Run `gamio runs`. If there is no store or run, or the newest run is
   `stale`, run `gamio collect`.
2. `collect` refuses a dirty git tree. Never stash or commit to get past
   this. Tell the user, or use the older run and say that it is stale.
3. Pick the narrowest command for the question.
4. Open the file and line evidence before you report a finding.

## Which command

| Question | Command |
|---|---|
| Overview | `gamio report --profile overview --format md` |
| One module and its neighbours | `gamio module MyApp.Accounts --depth 2` |
| What depends on X | `gamio graph --scope unit:X --direction in --depth 2` |
| Which app depends on which | `gamio graph --level group` |
| Layering of a namespace | `gamio graph --scope namespace:MyApp.Billing --matrix` |
| How chosen modules relate | `gamio graph --scope units:MyApp.A,MyApp.B,MyApp.C` |
| One app of an umbrella | `gamio report --profile overview --scope group:my_app --format md` |
| Ecto schemas | `gamio analyze data.ecto_graph` (needs the `ecto` phase, see below) |
| Any image or diagram | See "Images" |
| Cycles, hubs | `gamio analyze coupling.cycles`, `coupling.hubs` |
| Complex functions | `gamio analyze complexity.hotspots` |
| Unused functions | `gamio analyze hygiene.dead_candidates` |
| Churn, ownership | `gamio analyze history.churn_hotspots`, `history.bus_factor` |
| Before and after | `gamio diff --from 1 --to 2` |
| Anything else | `gamio describe`, then `gamio find` or `gamio query "SELECT ..."` |

For all options run `gamio help`. For all analyses run
`gamio describe --topic analyses`.

Ecto facts are not collected by default. If `data.ecto_graph` says the run has
none, run `gamio collect --phases source,beam,groups,xref,tests,ecto`.

## Images

The extension of the file chooses the format: `.svg`, `.png` or `.dot`.

| Image | Command |
|---|---|
| Modules of a namespace | `gamio graph --scope namespace:MyApp.Billing --image /tmp/billing.svg` |
| Neighbours of one module | `gamio graph --scope unit:MyApp.Accounts --image /tmp/accounts.svg` |
| Apps of an umbrella | `gamio graph --level group --image /tmp/apps.svg` |
| Dependency matrix | `gamio graph --scope namespace:MyApp --matrix --image /tmp/matrix.svg` |
| Report with all its images | `gamio report --profile overview --format md --images /tmp/gamio` |

- `data.image` holds the path of the file. Tell the user that path.
- `report --images` writes SVG; add `--image-format png` or `dot` to change
  it. It links the files in the Markdown exactly as you wrote the directory,
  so for a relative directory save the Markdown where you ran the command.
- The Ecto diagram is only in the overview report, and needs the `ecto` phase.
- To check an image yourself, write a `.png` and open it.
- A graph of a whole project is hard to read. Prefer a namespace, one app or
  the matrix, which shows at most 100 names.
- In the matrix a row depends on the column. An orange cell, above the
  diagonal, closes a cycle.
- `.svg` and `.png` need Graphviz. If the error says that `dot` was not found,
  do not install it yourself: tell the user, and offer a `.dot` file or
  `--mermaid`, which need no program.
- If gamio answers `Unknown option --image` or `--images`, the installed gamio
  is older than this skill. Tell the user to update it.

## Rules

- Test modules are left out. Add `--include-tests` when the question is about
  them.
- Images inside the project make its git tree dirty, and the next `collect`
  refuses it. Write them outside the project unless the user names a place.
- Check `total` and `truncated` before you say a list is complete.
- Dead-code results are candidates. Check for dynamic calls (`apply`,
  callbacks, config) before you suggest a deletion.
