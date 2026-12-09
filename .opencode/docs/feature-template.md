# Feature: {{short name}}

<!--
File name: .opencode/docs/features/NNN-<kebab-name>.md (NNN = the number
init-context allocated when it drafted the outline, or the next unused number
for a request with no outline; 000 is project setup and is never reused).
Written by the plan agent. The file is either created fresh from the request or
expanded in place from an init-context outline (`Status: outline`), whose
content becomes §1. Executed by the build agent, which follows it top to bottom
and does not make design decisions of its own. Every section is mandatory;
write "None" rather than leaving one out.
-->

**Status:** draft | approved | building | done
**Author:** plan agent, approved by {{user}}
**Date:** {{YYYY-MM-DD}}
**Architecture version:** commit {{sha}} of `.opencode/docs/architecture.md`

---

## 1. Product requirements (PRD)

### 1.1 Problem
One paragraph. Who has the problem, when it occurs, what it costs them today.

### 1.2 Users and roles
Which roles touch this feature and what each may do. Cover the outsider and
the unauthenticated visitor explicitly, even when the answer is "nothing".
Gamio's roles are listed in `architecture.md` §1: the owner (the developer or
architect), the ordinary member (the AI coding agent), the outsider and the
unauthenticated visitor.

### 1.3 User stories
- As a {{role}}, I want {{capability}} so that {{benefit}}.
- ...

### 1.4 Acceptance criteria
Numbered, testable statements. Each one maps to at least one item in §4.
1. Given ..., when ..., then ...
2. ...

### 1.5 Out of scope
Explicit list of adjacent things this feature does **not** do.

### 1.6 Open questions resolved
Question the plan agent asked, and the answer the user gave. This is the audit
trail for every judgment call.

| # | Question | Answer |
| --- | --- | --- |
| Q1 | | |

---

## 2. Engineering requirements (ERD)

### 2.1 Design considered
"Design it twice": at least two shapes were considered. State both in two or
three lines each and say why one was chosen. Reference the rule in
`architecture.md` §5 that drove the decision.

**Option A:** ...
**Option B:** ...
**Chosen:** A, because ...

### 2.2 Domain changes
For every new or modified domain concept — type, entity, model, or module that
owns state or an invariant — the full declaration and its invariants. A domain
concept is pure: it lives under `lib/gamio/domain/` (or is a top-level
`Gamio.*` module named in `architecture.md` §3) and performs no input or
output.

```
{{Name}} ({{new | modified}})
  {{field}} : {{type}}{{, constraints}}
  {{validation, uniqueness, or state machine}}
```

Public methods, each with a full signature and a one-line contract:

```
{{Name}}.{{method}}({{args}}) -> {{type}}
  {{what it returns, when it returns nothing, what it raises}}
```

### 2.3 Data and migrations
One block per migration or schema file, in order, with the exact file name and
the exact columns. Migrations live under `lib/gamio/store/sqlite/`; every fact
row carries `run_id`, and no migration changes an earlier run's rows. "None"
with the reason when the feature adds no schema.

### 2.4 Services, jobs and side effects
Only when `architecture.md` §4 says a service or a background unit is
warranted. Same signature-plus-contract format as §2.2. Every entry states its
idempotency rule and what happens when it is retried. In Gamio a "side effect"
is most often a collector phase or a write to the store.

```
{{path}}
  {{Unit}}#{{method}}({{args}})
    {{what it does, how it is retried safely, what it returns when there is
      nothing to do}}
```

### 2.5 Routes and entry points
Exact entry points to add and where, by file path and by name. In Gamio an
entry point is a command-line command (`gamio <command>`) and the `Gamio.API`
function behind it, registered in `lib/gamio/api.ex` and reachable from
`lib/gamio/interface/cli.ex`; Gamio has no HTTP routes. A project that does
have routes lists the exact route entries instead, together with the entry
files that ship with the route.

```
{{path/to/entry.ex}}   {{gamio <command> | METHOD /url}}
  {{what it loads, what it authorizes, success response, failure response}}
```

### 2.6 Authorization and ownership
The check applied to each entry point, and the exact response an unauthorized
or non-owner request receives. Name the rule from `architecture.md` §8 that
demands it. In Gamio the relevant rule is the write boundary: only `collect`
writes, and every other entry point opens the store read-only and answers
`SQL_NOT_READ_ONLY` to anything else.

### 2.7 HTTP boundary
Per action: which data it loads, what it authorizes, its success response and
its failure response. For a server-rendered framework this is the controller;
for a route-handler framework, the same information as handler input, output
and status codes. In Gamio this is the command boundary: the arguments a
command accepts, the successful `data` it returns, and the `Gamio.Error` code
it returns for each failure, all inside the `Gamio.Envelope`.

```
{{Unit}}   {{gamio <command> | METHOD /url}}
  {{load}} -> {{authorize}} -> {{success: ...}} / {{failure: ...}}
```

### 2.8 Views and components
Every file, the component primitives it uses, and its rendering strategy. The
strategy must match `architecture.md` §6, and any file that breaks that rule
says why here. Include the empty state and the error state. In Gamio a "view"
is a renderer under `lib/gamio/render/` or a `data` document composed for the
envelope.

```
{{path/to/view.ex}}
  {{structure, primitives used, and the states it renders}}
```

### 2.9 Client-side behavior
Every unit of client behavior: the file, what runs on the client and why it
cannot run on the server, its inputs and its events. "None" is the common
answer, and it is a good answer. Gamio has no client; expect "None" here.

### 2.10 External dependencies
For every external service, program or API this feature touches: the exact
contract relied on, the failure modes, retry and idempotency, timeouts and
rate limits, and the module that owns the call. Logic whose home depends on
another system's behavior is the most expensive thing to get wrong twice —
write the contract down, not the intent. In Gamio this covers external
programs such as `git` and the formats of imported files.

```
{{dependency}}
  contract: {{call, auth, request and response shape}}
  failures: {{each failure mode and what it becomes for the user}}
  owned by: {{module path}}
```

### 2.11 Configuration
Environment variables, framework config and framework flags. Each entry: the
name, its default, and what breaks when it is absent. Also any cache
invalidation or background schedule this feature introduces. In Gamio,
configuration is carried by `Gamio.Context`, built at the interface edge; it
is never read from application environment or `Mix.env()`.

---

## 3. Test data and fixtures
Exact data to add, per file. Keep it minimal and named for its scenario
(`{{scenario_name}}`, not `one`). Fixture projects go under `test/fixtures/`
and are generated by the test run; expected outputs go under `test/golden/`.

---

## 4. Tests
Every test file and every test name. The builder writes exactly these tests, in
this order, before or alongside the code they cover. Each acceptance criterion
from §1.4 appears at least once in brackets. If the project has no test runner,
say so and state which command proves which criterion instead. Tests live in
`test/`, mirroring `lib/`.

```
{{path/to/test.exs}}
  {{test name}}   [AC1]
  {{test name}}   [AC2]
```

---

## 5. Build order
Numbered steps the builder executes one at a time, verifying after each. A
step is one commit-sized unit, and a step's verify command is written on the
step — never a single verification at the end.

1. {{change}} -> {{verify command}}
2. {{change}} -> {{verify command}}
3. {{all verify commands from architecture.md §2}} -> all green
4. Update `.opencode/docs/architecture.md` if any name, table or rule changed

---

## 6. Verification checklist
The builder ticks these in the doc before reporting done.

- [ ] Every file in §2 exists at the exact path written there
- [ ] Every test in §4 exists with the exact name and passes
- [ ] `mix credo --strict` reports no issues
- [ ] `mix compile --warnings-as-errors` exits zero
- [ ] Every acceptance criterion in §1.4 is referenced by a passing test
- [ ] {{the rule from architecture.md §4 or §8 that this feature could have
      broken, stated as a grep-able check}}
- [ ] No Elixir function or option introduced after 1.17 is used (the CI rows
      for Elixir 1.17.3, 1.18.6, 1.19.7 and 1.20.5 all pass)
- [ ] `.opencode/docs/architecture.md` updated if any name, table or rule
      changed

---

## 7. Deviations
Filled by the builder. **What** was done differently from the plan: the section
and line of the plan, what it said, what was built instead. One row per
deviation. Write "None — executed verbatim" if empty.

| # | Plan section | Plan said | Built instead |
| --- | --- | --- | --- |
| D1 | | | |

---

## 8. Drifts
Filled by the builder, one entry per deviation in §7. **Why** the plan and
reality diverged, so the next plan does not repeat it. Each drift has a cause:

- `plan-gap` — the plan did not cover a case the code had to handle.
- `stale-context` — the plan described code or schema that had already changed.
- `convention-conflict` — the plan contradicted a rule in `architecture.md` or
  an existing pattern in the nearest similar file.
- `infeasible` — the plan could not pass as written (failing constraint,
  missing dependency, library behavior).
- `user-decision` — the user changed the requirement during the build.

```
D1
  Cause: {{one of the five}}
  Evidence: {{file, line, and the failure or conflict that exposed it}}
  Why the plan missed it: {{the specific assumption that was wrong}}
  Fix applied: {{what was changed}}
  Follow-up: {{none | update architecture.md §N | re-plan as NNN}}
```

Set `Status: done` only after §7 and §8 are filled and every §6 box is ticked.
