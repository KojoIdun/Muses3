# Phase A Execution Playbook (Structural Hardening Only)

_Date: 2026-03-28_

## 0) Why this document exists

You asked for a **heavy-documentation, convergence-first** execution style for Phase A.
This playbook is the operational guide to:

- keep the team oriented on one destination,
- track exactly where we are at all times,
- finish Phase A fully before touching Phase B,
- stop after Phase A so Profile setup can be designed in detail separately.

---

## 1) North Star for Phase A

### Mission
Build structural reliability guardrails so feature development does not produce schema drift, route drift, contract drift, or hidden integration debt.

### Non-goals (explicitly out of scope)
- No Profile domain implementation.
- No Follow graph implementation.
- No Feed v1 work.
- No UI feature expansion beyond what Phase A infra requires.

### Hard stop condition
When all Phase A exit criteria are met (defined below), we stop and do a dedicated Profile architecture design pass.

---

## 2) Phase A Goal Stack (ordered)

1. **Contract authority established**
   - `BackendSchemaSpec.swift` (or equivalent spec source) becomes canonical.
2. **Migration governance established**
   - all migration files inventoried, classified, and policy-validated.
3. **Architecture fitness checks established**
   - CI fails on structural regressions (unregistered migrations, contract drift, etc.).
4. **Module activation protocol established**
   - scaffold/alpha/live progression documented and enforceable.
5. **Convergence report produced**
   - one final Phase A report proves readiness and recommends exact next action.

---

## 3) Current status snapshot (baseline)

At kickoff, the codebase indicates:

- many server migration files exist across modules,
- runtime migration registration is narrower than migration file inventory,
- route registration is intentionally narrow,
- broad module scaffolding exists but many files are placeholders.

Interpretation: this is a perfect moment for Phase A hardening before Profile+Graph implementation.

---

## 4) Workstreams, Deliverables, and Exit Criteria

## WS-A1: API Contract Authority

### Goals
- Define canonical backend contract source of truth.
- Remove ambiguity between iOS DTO expectations and server payloads.

### Deliverables
- `BackendSchemaSpec.swift` populated (or replaced by explicit versioned spec file).
- Contract versioning policy documented.
- Compatibility check script/test created.
- CI gate added for contract parity validation.

### Exit criteria
- A failing parity check can block merge.
- Contract diff is human-reviewable and versioned.
- iOS/server teams can point to one canonical contract source.

---

## WS-A2: Migration Governance + Inventory

### Goals
- Produce deterministic view of migration state.
- Prevent “orphan migration files” and order ambiguity.

### Deliverables
- Migration inventory script output (all files, registration state, owner module, status).
- Policy document for migration lifecycle (draft/active/deprecated).
- CI gate for migration parity and registration policy.
- Optional migration manifest file (if chosen) for explicit ordering traceability.

### Exit criteria
- Every migration file is classified and policy-compliant.
- Registration order is deterministic and documented.
- CI fails on newly introduced orphan migrations.

---

## WS-A3: Architecture Fitness Test Pack

### Goals
- Convert architecture intent into executable tests.

### Deliverables
- Fitness tests for:
  - migrations exist but not policy-compliant,
  - routes registered without ownership/test coverage policy,
  - contract catalog mismatch,
  - placeholder leakage in “live” modules (if policy-enabled).
- CI integration and failure messaging docs.

### Exit criteria
- At least one intentional break proves each test gate can fail correctly.
- Test failure messages identify exact remediation path.

---

## WS-A4: Module Activation Framework

### Goals
- Formalize progression from scaffold -> alpha -> live.

### Deliverables
- Activation checklist document by module.
- Definition of required artifacts before promotion:
  - model, migration, service, controller/route, DTO, tests, observability mapping.
- Promotion review template (lightweight ADR-style record).

### Exit criteria
- Team can evaluate any module state in <5 minutes.
- Promotion decisions are auditable.

---

## WS-A5: Convergence + Closeout

### Goals
- Prove that Phase A is actually complete and stable.

### Deliverables
- Phase A closeout report with:
  - goals achieved/not achieved,
  - test evidence,
  - known deferrals,
  - recommendation for next planning session (Profile design-only).

### Exit criteria
- 100% of mandatory Phase A goals closed.
- Explicit “stop here” decision logged.

---

## 5) Unified Tracker (single source of progress truth)

Use this table as the operational status board.

| Workstream | Status | Owner | Start | Target | Blocking issues | Evidence link |
|---|---|---|---|---|---|---|
| WS-A1 Contract Authority | In Progress | Team | 2026-03-28 | 2026-03-30 | CI enforcement not wired yet | `ios-app/Muses3/Domain/Contracts/BackendSchemaSpec.swift` |
| WS-A2 Migration Governance | In Progress | Team | 2026-03-28 | 2026-03-31 | Parity policy not yet CI-required | `tools/phase_a/check_migration_parity.py` |
| WS-A3 Fitness Test Pack | Not Started | Team | TBD | TBD | awaiting WS-A1/WS-A2 CI wire-up baseline | `docs/phase-a-progress.md` |
| WS-A4 Module Activation | Not Started | Team | TBD | TBD | pending governance baseline completion | `docs/phase-a-execution-playbook.md` |
| WS-A5 Convergence Closeout | Not Started | Team | TBD | TBD | waiting for WS-A1..WS-A4 completion | `docs/phase-a-progress.md` |

Status values:
- Not Started
- In Progress
- Blocked
- In Review
- Complete

---

## 6) Convergence Protocol (how we ensure we always know where we are heading)

At the end of each work session, update:

1. **Current position**
   - what is complete,
   - what changed today,
   - what broke or drifted.
2. **Destination alignment**
   - which Phase A goal this work advanced,
   - what remains to satisfy that goal’s exit criteria.
3. **Next deterministic step**
   - one clearly defined next action,
   - expected artifact/output,
   - expected completion signal.

If a task cannot map to a Phase A goal, do not start it.

---

## 7) Definition of Done (Phase A only)

Phase A is done when all are true:

- WS-A1 through WS-A5 exit criteria are satisfied.
- CI gates are active and intentionally failure-tested.
- Progress tracker shows all workstreams = Complete.
- Closeout report includes explicit stop line before Profile implementation.

Then and only then: schedule a dedicated “Profile setup architecture” design session.

---

## 8) Immediate next step (today)

Start with WS-A1 and WS-A2 discovery tasks:

1. Draft contract authority approach and choose canonical format.
2. Generate migration inventory and classification baseline.
3. Record both in tracker with owner + target dates.

No Profile implementation work begins during this period.
