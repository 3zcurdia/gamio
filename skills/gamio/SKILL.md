---
name: gamio
description: Analyse the structure and git history of a codebase, Elixir first, with the gamio CLI. Use for dependency cycles, coupling, hubs, who calls a module, impact of a change, complexity hotspots, dead code, namespace leaks, bus factor, churn, or an architecture overview of an Elixir project. Not for finding a plain string or reading one file.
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
| A picture for a document | `gamio graph --scope namespace:MyApp --image graph.svg` |
| Cycles, hubs | `gamio analyze coupling.cycles`, `coupling.hubs` |
| Complex functions | `gamio analyze complexity.hotspots` |
| Unused functions | `gamio analyze hygiene.dead_candidates` |
| Churn, ownership | `gamio analyze history.churn_hotspots`, `history.bus_factor` |
| Before and after | `gamio diff --from 1 --to 2` |
| Anything else | `gamio describe`, then `gamio find` or `gamio query "SELECT ..."` |

For all options run `gamio help`. For all analyses run
`gamio describe --topic analyses`.

## Rules

- Test modules are left out. Add `--include-tests` when the question is about
  them.
- Pictures inside the project make its git tree dirty. Write them elsewhere
  unless the user names a place.
- Check `total` and `truncated` before you say a list is complete.
- Dead-code results are candidates. Check for dynamic calls (`apply`,
  callbacks, config) before you suggest a deletion.
