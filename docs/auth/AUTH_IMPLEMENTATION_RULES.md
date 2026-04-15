# Auth Implementation Checklist Execution Rules

## Purpose

This document is a guardrail for `AUTH_IMPLEMENTATION_CHECKLIST.md` execution.
It exists to prevent scope drift, overbuilding, and repeated re-opening of already-complete deliverables.

---

## Part A — Moving-forward plan (post D7 closure)

### 1) D7 closure decision

D7 is considered **finished** when these two checklist rows are complete in production code:

1. `server/Sources/MusesServer/Core/Security/RateLimiter.swift` routes to Redis-backed limiter path with safe fallback.
2. `server/Sources/MusesServer/Middleware/AuthRateLimitMiddleware.swift` applies endpoint policies + backend wiring.

No additional governance/reporting scaffolding is required to keep D7 open.

### 2) Priority order after D7

Work in this order unless explicit user override is provided:

1. **D4** (`JWTManager.swift` + key rotation polish)
2. **D3** (`routes.swift` explicit public/auth groups cleanup)
3. **D15** (layered lifetime enforcement hardening completion)
4. **D14** (session metadata model + DTO completion)

### 3) D4 execution plan

#### D4 objective
Finish JWT lifecycle correctness and key-rotation durability.

#### D4 implementation slices

- `JWTManager.swift`
  - key resolver strategy cleanup
  - explicit active key id behavior
  - verification path consistency
  - startup validation hard-fail modes
- `JWTManagerTests.swift` (only if explicitly approved for test work)
  - rotation boundary cases
  - inactive key verification behavior
  - malformed key id handling

#### D4 done criteria

- No TODOs or compatibility shims for legacy key-id assumptions.
- Runtime key selection and verification behavior are deterministic.
- Checklist D4 server row can be marked `finished`.

### 4) D3 execution plan

#### D3 objective
Remove route-group ambiguity and enforce explicit auth boundaries.

#### D3 implementation slices

- `routes.swift`
  - public group declared first
  - authenticated group clearly isolated
  - no accidental protected routes in public group
- `AuthGuardMiddleware.swift`
  - keep middleware order and semantics stable

#### D3 done criteria

- Route map has explicit ownership by group.
- No mixed auth/public route declarations.
- Checklist D3 route row can be marked `finished`.

### 5) D15 execution plan

#### D15 objective
Finalize layered lifetime enforcement behavior.

#### D15 implementation slices

- `AuthPolicy.swift`
  - enforce idle + absolute lifetime boundaries with deterministic precedence
- `SessionSecurityService.swift`
  - enforce policy in refresh path
  - reject expired/replayed sessions consistently

#### D15 done criteria

- No policy-path ambiguity.
- Refresh behavior aligns with idle + absolute constraints.
- D15 service row can be moved to `finished`.

### 6) D14 execution plan

#### D14 objective
Complete trusted session/device metadata capture and response sanitization.

#### D14 implementation slices

- `Session.swift`
  - metadata schema fields finalized
- `SessionManagementDTOs.swift`
  - safe response projection (no sensitive leakage)

#### D14 done criteria

- Metadata fields persisted and exposed safely.
- DTO shape is stable and sanitized.
- D14 rows can be marked `finished`.

---

## Part B — Anti-drift rules

### Rule 1 — Deliverable scope lock
Only implement code directly needed for the active deliverable acceptance criteria.

### Rule 2 — No inferred expansion
Do not add optional subsystems (governance/runbook/rollout engines/trackers) unless the active deliverable explicitly requires them.

### Rule 3 — Closure-first behavior
If a deliverable acceptance criteria are met, mark it `finished` and move to the next deliverable.

### Rule 4 — No self-reopening
Never keep a deliverable `in_progress` solely because additional optional hardening ideas exist.

### Rule 5 — Current objective must match active deliverable
`Current round objective` in checklist must always point to the real active deliverable, not historical work.

### Rule 6 — Exactly three signal states
Every round update must explicitly include `unstarted`, `in_progress`, and `finished` rows.

### Rule 7 — Non-breakage proof mandatory
Every round update must include a concise non-breakage checklist tied to changed paths.

### Rule 8 — Do not fake testing
Never claim tests passed unless actually run in the environment and observed.

### Rule 9 — Environment failure transparency
If builds/tests fail due to environment issues (e.g. dependency fetch 403), report it as warning, not success.

### Rule 10 — No test-file expansion by default
Do not create/edit test files unless explicitly asked.

### Rule 11 — Additive only when necessary
New helper APIs are allowed only when they materially reduce risk for the active deliverable.

### Rule 12 — Delete mistaken scope promptly
If a subsystem is deemed out-of-scope, remove it immediately and update checklist accordingly.

### Rule 13 — Checklist is source of truth
Deliverable state is governed by checklist acceptance criteria, not by amount of code written.

### Rule 14 — File-count heuristic
If a deliverable initially targets 1–2 files, adding >5 new files requires a scope-justification entry.

### Rule 15 — Budget sanity heuristic
If implementation exceeds 2x expected scope, pause and perform closure audit before writing more code.

### Rule 16 — Required closure audit
Before each new round on same deliverable, audit whether done criteria are already met.

### Rule 17 — Prefer consolidation over proliferation
When possible, improve existing core files instead of adding new sidecar modules.

### Rule 18 — No speculative rollout logic
Do not add rollout stage engines unless explicitly present in deliverable requirements.

### Rule 19 — No speculative governance tiers
Do not add governance tiering/scoring systems unless explicitly required.

### Rule 20 — Avoid checklist inflation
Round notes should summarize what changed, not become a substitute for architecture docs.

### Rule 21 — Acceptance criteria sentence
Every round note must include one sentence: “This round changed X to satisfy deliverable Y acceptance criteria Z.”

### Rule 22 — Keep non-breakage concrete
Non-breakage claims must reference specific unchanged behavior (headers, fallback path, request decisions).

### Rule 23 — Preserve public contracts
Do not change auth/public API contracts unless the active deliverable demands it.

### Rule 24 — Preserve request path during diagnostics work
Diagnostics additions must not alter allow/deny outcomes.

### Rule 25 — One deliverable focus
Do not blend unrelated deliverables in one round unless explicitly approved.

### Rule 26 — Update status table first
When closing/opening deliverables, update phase status table before adding narrative notes.

### Rule 27 — Record next step explicitly
After each round, set the next coding target to the next unfinished highest-priority deliverable.

### Rule 28 — Keep docs and code aligned
If code removes a subsystem, checklist/notes must acknowledge removal in the same round.

### Rule 29 — No hidden assumptions
If inferring completion from code scan, state exact files/paths scanned.

### Rule 30 — High-signal summaries
Prefer short objective evidence over verbose repetitive status prose.

---

## Part C — Round-start checklist (must run every round)

1. Identify active deliverable from phase table.
2. Confirm acceptance criteria for that deliverable.
3. Check whether criteria are already met.
4. If met, mark `finished` and advance deliverable.
5. If not met, define narrow scope for this round.
6. Make changes only in directly relevant files.
7. Update checklist status rows + three signal states.
8. Add non-breakage proof.
9. Run available build/test command and report actual output.
10. Commit with deliverable-specific message.

---

## Part D — Round-end gate (must pass before commit)

- [ ] Active deliverable is correctly identified in checklist.
- [ ] Work performed maps directly to active deliverable acceptance criteria.
- [ ] No unnecessary optional subsystem was added.
- [ ] Three signal states are updated.
- [ ] Non-breakage proof is present and concrete.
- [ ] Build/test command was attempted and honestly reported.
- [ ] Next coding target points to actual next deliverable.

---

## Part E — Immediate directive for this repository

- D7 should be closed as `finished` in checklist phase rows.
- Next active deliverable should move to D4 (JWT rotation polish) unless user chooses D3/D15.
- Do not reopen D7 unless a concrete D7 regression is found in existing Redis path behavior.

