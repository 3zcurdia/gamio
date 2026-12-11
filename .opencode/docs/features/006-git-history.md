# Feature: 006 — Git history

<!--
File name: .opencode/docs/features/006-git-history.md (NNN allocated by
init-context when it drafted the feature).
Drafted by init-context from the product interview. Expanded in place by
plan-feature, which replaces every line below with the full feature-template
sections. This file is never renumbered and never deleted.
-->

**Status:** outline
**Drafted by:** init-context, 2026-12-09
**Architecture version:** commit 35e8aa5 of `.opencode/docs/architecture.md`

---

## Intent
Erosion also shows in a project's history: files that change constantly and
keep being fixed, knowledge concentrated in one or two people, bursts of
emergency fixes. This feature collects git history into a run and offers the
five history analyses of the `git-autopsy` skill — churn hotspots, bus factor,
bug clusters, momentum and firefighting — so that an agent can relate them to
the complexity and the cycles it already has. The maintainer added this
feature to v0.1 on 2026-12-09 (decision D-3).

## Roles touched
- Owner (the developer or architect) — may run `collect` with the history
  phase, and the history analyses.
- Ordinary member (the AI coding agent) — the same, on the owner's behalf.
- Outsider — nothing: there are no accounts and no network access.
- Unauthenticated visitor — nothing: Gamio is a local command.
- Every person named in the repository's history is affected but is not a
  user: author names are collected because bus factor needs them, and every
  finding and report describes them as risk to the project, never as blame or
  as a ranking of a person.

## Candidate user stories
- As an agent, I want git history collected into the same snapshot, so that I
  can relate churn and bug-fix clusters to complexity and cycles.
- As an architect, I want bus factor, momentum and firefighting reported as
  risk to the project, so that I can see where knowledge is concentrated
  without anyone being blamed.

## Candidate acceptance criteria
1. Given a git repository, when `gamio collect` runs with the history phase,
   then the run holds, for each commit, its hash, author name, date and
   subject, and the files the commit touched.
2. Given a directory that is not a git repository, when `gamio collect` runs
   with the history phase, then that phase reports its status in the result
   and the other phases are unaffected.
3. Given a shallow clone, when the history phase runs, then the result warns
   that the history is incomplete.
4. Given a run with history and a time window, when the churn hotspots
   analysis runs, then it returns files ordered by how many commits touched
   them in the window, counting only files that still exist and leaving out
   lockfiles, vendored files and generated files.
5. Given a run with history, when the bus factor analysis runs, then it
   returns the number of commits and the share of each author for the window,
   for the whole history and for the last six months, and its findings
   describe the risk to the project without ranking any person.
6. Given a run with history, when the bug clusters analysis runs, then it
   returns the files with the most commits whose message contains fix, bug,
   broken, hotfix or regression (ignoring case), and the files that are on
   both that list and the churn list, ordered by churn multiplied by bug-fix
   commits.
7. Given a run with history, when the momentum analysis runs, then it returns
   the number of commits per month and the dates of the first and the last
   commit.
8. Given a run with history, when the firefighting analysis runs, then it
   returns the number of commits whose subject contains revert, hotfix,
   emergency or rollback, with up to 15 examples. When that number is zero or
   very small, the finding says the signal is unreliable instead of claiming
   that the project is stable.
9. Given any history analysis, when it runs, then it ends with a list of
   three to five files to read first, each with the signals that named it.
10. Given a repository whose recent commit subjects end with a pull-request
    number, when a history analysis reports authors, then the finding says
    that authorship may reflect whoever merged the pull request.
11. Given the same repository state and the same window, when a history
    analysis runs twice, then it returns the same findings in the same order.
12. Given a run with history and with modules, when an agent queries by file
    path, then the history facts and the module facts of one file can be
    joined, because both record the path relative to the project root.

## Out of scope
- Ranking or blaming individuals, in any output.
- An HTML report, or any report other than Markdown and Mermaid.
- Changing the repository in any way: Gamio reads history and never commits,
  stages or resets anything.
- Collecting history from anything but a local git repository.
- History analyses beyond the five listed.

## Depends on
- `001-facts-store-and-runs.md`: runs, the result of each phase, and the
  store.
- `002-source-beam-and-app-collectors.md`: the file paths of modules, used to
  join history facts to code facts.
- `004-cross-references-and-coupling-analyses.md`: the analysis catalog and
  the `analyze` command, which this feature extends with five analyses.

## Notes for the planner
- The definitions come from the collector script and the interpretation notes
  of the `git-autopsy` skill, read on 2026-12-09. A file is counted once for
  each commit that touched it. Merge commits are left out of the author
  counts. The default window is the last year. The noise rule leaves out
  these files: `package-lock.json`, `yarn.lock`, `pnpm-lock.yaml`,
  `Gemfile.lock`, `mix.lock`, `poetry.lock`, `Cargo.lock`, `go.sum`,
  `composer.lock`, minified `.js` and `.css` files, `.snap` files, files
  whose name contains `CHANGELOG`, and anything under a directory named
  `node_modules/`, `vendor/`, `dist/` or `build/`.
- Healthy and worrying readings, and the caveats for each signal, are in the
  interpretation notes of that skill: churn alone is a weak predictor, bus
  factor and momentum are noisy for windows shorter than three months, the
  bug-fix signal depends on how carefully commit messages are written, and a
  zero in firefighting can mean either stability or poor commit messages.
- Git history is language-neutral, so the core collects it, not an
  extractor (decision D-13): it runs once per `collect`, whatever languages
  the project has, and its file paths join the `file` of unit and symbol
  records because both are relative to the root.
- `AUDIT.md` does not cover this feature (decision D-3). Its section 6.2 has
  no history tables, so the plan adds them with `run_id` on every row and
  natural keys, like the other tables.
- Open question: how history is read. Either Gamio runs `git` with arguments
  passed as a list (allowed under `lib/gamio/collect/`, never through a shell
  string), or it reads the repository's files directly.
- Open question: whether the time window and the path filter are chosen when
  collecting or when analysing.
- Open question: which phase status message reports a directory without git
  history. There are no error codes (decision D-8); the message is the
  contract and has its own test.
- Open question: how author identities are counted, by the name git records or
  after applying git's mailmap, and how automated commits are treated.
- Open question: which noise exclusions apply to Elixir projects, in addition
  to `mix.lock`.
- Open question: whether `report` gains a history section, and whether `diff`
  compares history between two runs.
- The `runs` command needs the project's current `HEAD` to mark a run stale
  (feature 001). It should read git the same way this feature does.
