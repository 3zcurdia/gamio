# Build: NNN — {{short name}}

<!--
File name: .opencode/docs/builds/NNN-<kebab-name>.md, same NNN and name as the
product doc. Written by plan-feature after both interviews. Executed by
implement-feature, top to bottom, with no design decisions of its own. The
status of the feature lives in the product doc only.
-->

**Product doc:** `.opencode/docs/features/NNN-<kebab-name>.md`
**Planned:** {{YYYY-MM-DD}} at commit {{sha}}
**Steps:** {{count}}

---

## 1. Rules for the executor

Copy this section verbatim into every build doc.

1. Do the steps in §4 in order, one at a time. Do not skip, reorder or merge
   steps.
2. Do exactly what a step says. Do not add files, dependencies, refactors or
   improvements that the step does not name.
3. Change only the files that the step lists under **Files**.
4. When a step has tests, write the tests first.
5. After each step, run its **Validate** command and paste the last lines of
   its output.
6. The step passes only when the output matches **Expect**. Any other result
   is a fail.
7. On a fail, read **If it fails**, fix the code you wrote in this step, and
   validate again. After 3 failed attempts, stop and report.
8. To get a pass, never rename or delete a test, weaken an assertion, edit a
   **Validate** command, or change a name or signature that this doc writes
   out.
9. Stop and report, without guessing, when: an instruction is unclear; an
   instruction conflicts with the code you find; a file, function, column or
   route that the step expects does not exist; a step needs a file or a
   dependency it does not list; a test this doc writes out contradicts the
   spec it tests; a validation fails 3 times; a step asks for a human check.
10. A report gives: the step number, the instruction, what you found (file and
    line, or the command output), and the smallest change that would fix it.
    Then wait for the user.
11. Function bodies are the only thing you design. Keep them short, readable
    top to bottom, and in the style of the files in §2.2.

## 2. Context

### 2.1 Goal
{{Two sentences, in user terms: what this build delivers and for whom. Taken
from the product doc §1.1 and §1.3.}}

### 2.2 Read before step 1
{{Every existing file the executor reads before it starts, and what to take
from each. The nearest existing implementation of the same shape comes first:
the executor copies its style. "None" only for a project with no code yet.}}

- `{{path}}` — {{what to copy from it: structure, naming, test style}}

### 2.3 Commands
{{Copied verbatim from architecture.md §2. Add the command that runs one test
file, because steps use it.}}

| Purpose | Command | Pass |
| --- | --- | --- |
| Run one test file | `{{command}} {{path}}` | {{exit 0, all tests in the file pass}} |
| Run all tests | `{{command}}` | {{exit 0, the summary line reads ...}} |
| Lint | `{{command}}` | {{exit 0, no errors}} |
| Typecheck or build | `{{command}}` | {{exit 0}} |

### 2.4 Conventions
{{The rules from architecture.md §4 to §8 that this build could break, each
one short and checkable. Quote them; do not point at them.}}

1. {{rule, and how to tell it is kept}}

### 2.5 Pull requests
{{The steps grouped into pull requests, each at most about 300 net new lines
of lib/ and priv/ code (tests excluded). Each PR ends on a step whose
Validate runs the full gate set, so every PR is green on its own.}}

- PR 1 — steps {{a–b}}: {{what it delivers}}

## 3. Preconditions
Check these before step 1. If one fails, stop and report. Do not fix it.

| Check | Command | Expect |
| --- | --- | --- |
| Clean working tree | `git status --short` | empty output |
| Base is green | `{{run all tests or verify command}}` | {{pass result}} |
| {{dependency, file, env var or table this build needs}} | `{{command}}` | {{result}} |

## 4. Steps

### Step 1 — {{title}}
**Covers:** {{AC numbers from the product doc, or "setup"}}
**Files:**
- create `{{path}}`
- edit `{{path}}` — {{the function, block or section that changes}}

**Do:**
1. {{instruction}}
2. {{instruction}}

```{{language}}
{{exact code wherever it carries a decision: the schema, the migration, the
public signature, the config entry, the test names with their setup and
assertions}}
```

**Red check:** {{only when the step adds tests — run `{{command}}` after
writing the tests and before writing the code; the new tests must fail with
{{expected failure}}. Otherwise delete this line.}}
**Validate:** `{{command}} && mix credo --strict`
**Expect:** {{the exact pass condition, and Credo's last line reads
`found no issues.`: exit 0; "4 passed, 0 failed"; output
contains "..."; HTTP 201 with body {...}; grep prints no lines}}
**If it fails:** {{the most likely cause and where to look, or "stop and
report"}}

### Step 2 — {{title}}
{{Same shape.}}

### Step N — Update architecture.md
**Covers:** docs
**Files:**
- edit `.opencode/docs/architecture.md`

**Do:**
1. {{each exact edit: the §1 status row that flips to `built`, and every
   name, table or rule that changed, written out as the new text}}

**Validate:** `grep -n "{{text of the edited row}}" .opencode/docs/architecture.md`
**Expect:** {{the line prints and reads `built`}}
**If it fails:** stop and report.

## 5. Final validation
Run every check in order after the last step. All must pass. Paste the
summary line of each.

| # | Command | Expect |
| --- | --- | --- |
| 1 | `{{lint}}` | {{pass}} |
| 2 | `{{typecheck or build}}` | {{pass}} |
| 3 | `{{run all tests}}` | {{pass}} |
| 4 | `{{grep or command for the rule from §2.4 this build could break}}` | {{result}} |

Acceptance criteria. Each one must be proven by a check that passed. Same
mapping as the product doc §3, with the exact commands.

| AC | Proven by | Command | Expect |
| --- | --- | --- | --- |
| AC1 | `{{test name}}` | `{{command}}` | {{pass}} |
| AC2 | human check: {{what to look at}} | — | {{what the person must see}} |
