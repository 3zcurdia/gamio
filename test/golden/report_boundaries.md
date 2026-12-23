# Gamio report: boundaries

- Run: 1
- Root: /tmp/gamio-imports-root
- Git SHA: abc123
- Scope: all

## Dependency graph

```mermaid
flowchart LR
  n0["Shop.Accounts"]
  n1["Shop.Billing"]
  n2["Shop.Comment"]
  n3["Shop.Post"]
  n0 -->|remote_call| n1
  n1 -->|remote_call| n0
```

## Dependency matrix

A row depends on the column. A number above the diagonal closes a cycle.

```text
                1 2 3 4
1 Shop.Accounts # 1 . .
2 Shop.Billing  1 # . .
3 Shop.Comment  . . # .
4 Shop.Post     . . . #
```

## boundaries.cross_app

Question: Which group edges break the allowed layering?

No findings.

## boundaries.namespace_leaks

Question: Where does outside code call into Foo.Internal.*?

No findings.

## coupling.cycles

Question: Which modules form cycles, and what layering avoids them?

### Dependency cycle: Shop.Accounts, Shop.Billing

- Severity: low
- ID: coupling.cycles:Shop.Accounts,Shop.Billing
- Metrics: break_edges=[{file=lib/shop/accounts.ex, from=Shop.Accounts, kind=remote_call, line=8, to=Shop.Billing}], break_edges_total=1, evidence_total=2, layering=[Shop.Accounts, Shop.Billing], members=[Shop.Accounts, Shop.Billing], size=2
- Evidence: lib/shop/accounts.ex:8, lib/shop/billing.ex:5
- Rationale: These 2 modules form a cycle. Suggested layering (dependencies first): Shop.Accounts, Shop.Billing. Removing the 1 reference(s) in break_edges, each from an earlier module to a later one, breaks the cycle.
