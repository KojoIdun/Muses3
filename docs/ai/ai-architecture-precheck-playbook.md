# AI Architecture Precheck Playbook

_Date: 2026-04-01_

## Purpose

This document is the **mandatory pre-coding scan and decision guide** for AI-assisted changes in this repository.

Use it to:

1. quickly determine current architecture reality,
2. avoid layering drift and scaffold debt,
3. enforce module activation quality before adding code,
4. keep iOS/server contracts aligned as features expand.

---

## 1) Current architecture state (what the AI should assume today)

### 1.1 High-level shape

The codebase is in a **wide scaffold, narrow runtime** state:

- many feature/module folders exist,
- authentication and observability are the deepest implemented slices,
- broad product surfaces are partially scaffolded and not fully wired end-to-end.

### 1.2 What is currently mature-ish

- Authentication vertical slice (client + server contracts/routes).
- Observability foundations (client telemetry services and server telemetry/audit/trace/error persistence wiring).

### 1.3 Main architectural risks

1. **Layer boundary drift** between `Infrastructure`, `PlatformCore`, and `PlatformSystems`.
2. **Runtime registration gaps** (module files exist, but routes/services/migrations are not all activated).
3. **Contract drift** between iOS DTOs and server DTOs.
4. **Placeholder debt** where app navigation surfaces outpace feature implementation.

---

## 2) Mandatory pre-coding scan checklist (run before writing code)

> Goal: in under 5–10 minutes, establish whether the target change is safe and where code should live.

## A. Verify architecture intent docs first

Read these files in order:

1. `docs/architecture-audit.md`
2. `docs/structural-architecture-roadmap.md`
3. `docs/module-activation-framework.md`
4. `docs/implementation-framework.md` (if change touches observability/errors)

Confirm:

- intended ownership split across layers,
- current maturity expectations,
- module activation requirements,
- known no-go patterns.

## B. Verify runtime truth (not just folder truth)

Inspect server bootstrap:

- `server/Sources/MusesServer/Bootstrap/configure.swift`
- `server/Sources/MusesServer/Bootstrap/routes.swift`
- `server/Sources/MusesServer/Bootstrap/registerServices.swift`

Answer before coding:

1. Is the target module currently registered in routes?
2. Are required migrations registered?
3. Is service wiring present?
4. If not, is this change scaffold-stage, alpha-stage, or live-stage?

## C. Verify client surface truth

Inspect app routing + assembly paths:

- `ios-app/Muses3/Application/AppRoot/AppRootView.swift`
- relevant assembly files under `ios-app/Muses3/Application/DependencyInjection/Assembly/...`

Answer:

1. Is the target destination real or placeholder?
2. Is there already a module pattern in use (e.g., VIPER assembly) for this feature?
3. Are dependencies injected centrally or ad hoc?

## D. Verify implementation depth vs scaffold depth

For the target module and neighbors, check:

- controller/service/model/migration files are non-placeholder,
- tests exist for critical paths,
- observability hooks exist for critical transitions.

If files exist but are mostly placeholder comments, treat module as Scaffold unless explicitly proven Alpha/Live.

## E. Verify contract parity risk

If any API/DTO changes are involved:

- inspect iOS DTOs + endpoint client usage,
- inspect server DTOs + controller/service signatures,
- ensure request/response fields and semantics remain aligned.

Do **not** ship unilateral contract changes on one side only.

## F. Verify migration governance risk

Before adding/changing migrations:

1. ensure migration belongs to the correct bounded context,
2. ensure deterministic registration in startup,
3. ensure no orphan/unregistered migration is introduced,
4. ensure compatibility with existing environment expectations.

## G. Verify observability impact

For any user-visible or infrastructure change:

- define which events/errors/state transitions should be emitted,
- verify where emission belongs (View vs Presenter vs Interactor vs Infrastructure),
- avoid ad hoc telemetry payload schemas.

---

## 3) Layer ownership rules (hard guardrails)

Use these as default placement rules unless an ADR says otherwise.

## 3.1 Domain

Place here:

- pure business models,
- value objects/identifiers,
- invariants/policies,
- domain contracts independent of transport/storage.

Do not place:

- HTTP requests,
- SQL/Fluent/database code,
- websocket/client adapters,
- keychain/file I/O.

## 3.2 Infrastructure

Place here:

- API clients/endpoints/DTO transport mapping,
- database and persistence adapters,
- keychain and storage engines,
- realtime transport clients,
- offline queue persistence mechanics.

Do not place:

- product orchestration policy spanning multiple features,
- generic cross-app primitives that should be shared independently of IO.

## 3.3 PlatformCore

Place here:

- reusable cross-cutting primitives:
  - config,
  - error types and mapping contracts,
  - telemetry contracts and shared engines,
  - security helpers/redaction/validation primitives.

Do not place:

- feature-specific orchestration pipelines,
- concrete transport adapters unless absolutely unavoidable.

## 3.4 PlatformSystems

Place here:

- orchestration systems coordinating multiple layers/features:
  - retry policy coordination,
  - recommendation/search/moderation pipelines,
  - background job coordination and sequencing.

Do not place:

- raw DTO definitions,
- low-level HTTP/DB adapter code,
- duplicated telemetry primitives already owned by PlatformCore.

---

## 4) Pre-coding decision tree (quick go/no-go)

1. **Is this change in an already-live module?**
   - Yes -> continue with tests/observability/contract checks.
   - No -> treat as Scaffold/Alpha activation work, not routine feature tweak.

2. **Will this change cross client/server boundary?**
   - Yes -> define/update contract first, then implement both sides.

3. **Will this change add persistence shape?**
   - Yes -> author migration + register + test parity before exposing route/UI.

4. **Will this change add a route/UI destination?**
   - Yes -> ensure service + tests + observability are in the same change set (or explicitly behind feature flag).

5. **Is the chosen folder based on convenience or ownership?**
   - If convenience, stop and re-place code according to layer guardrails.

---

## 5) Anti-mess patterns to enforce on every change

1. **Vertical slice completeness over folder expansion**
   - Prefer finishing one module from model->migration->service->route->test->observability
     instead of creating more placeholders.

2. **No phantom activation**
   - Do not imply “implemented” merely because folders/files exist.

3. **No partial contract rollout**
   - API evolution must be coordinated client+server.

4. **No silent route exposure**
   - New routes require explicit service wiring and observability coverage.

5. **No observability bypass**
   - Critical success/failure transitions must be measured.

6. **No layer leakage**
   - IO adapters stay in Infrastructure; cross-cutting primitives stay in PlatformCore;
     orchestration stays in PlatformSystems.

7. **No scaffold permanence**
   - Scaffolds must either be promoted via checklist or removed to reduce noise.

---

## 6) Required precheck output format (for AI responses)

Before coding, AI should output a short precheck summary containing:

1. **Target module + intended layer placement**.
2. **Current activation state** (Scaffold/Alpha/Live) with evidence files.
3. **Contract impact** (none / additive / breaking) and both-side touchpoints.
4. **Migration impact** and registration plan.
5. **Observability impact** (events/errors/transitions to add or verify).
6. **Risk flags** (boundary drift, placeholder debt, unregistered artifacts, parity risk).
7. **Go/No-Go recommendation**.

If No-Go, AI should propose the minimum enabling tasks first.

---

## 7) Promotion criteria reminder (module activation)

Respect module activation states:

- Scaffold -> Alpha requires non-placeholder model/migration/contracts/service skeleton/owner.
- Alpha -> Live requires registered migrations/routes, contract reflection, tests, observability mapping, rollout docs.

No evidence means no promotion.

---

## 8) Suggested automation checks to keep this alive

When feasible, enforce in CI:

1. route registration parity checks,
2. migration registration parity checks,
3. contract parity checks (iOS DTO vs server DTO),
4. architecture fitness checks for layer placement violations,
5. placeholder detection in “live” surfaces,
6. required observability coverage for critical module transitions.

---

## 9) Practical default for next major evolution

Given current state, prioritize:

1. Profile + Graph vertical slice completion,
2. replacement of placeholder profile path in iOS app root,
3. deferred activation of broader feed/explore/messaging surfaces until profile/graph is stable,
4. continued hardening of contract + migration + fitness tooling.

This sequencing minimizes rework and prevents superficial feature breadth from outrunning architectural integrity.
