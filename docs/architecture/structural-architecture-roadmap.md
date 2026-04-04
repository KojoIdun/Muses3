# Muses Structural + Architectural Roadmap (Post-Spec Review)

_Date: 2026-03-28_

## 1) What the product docs are asking for

I reviewed:
- `ChatGPTDataSources/Formal_Design_Spec.pdf`
- `ChatGPTDataSources/App_Brainstorm.pdf`

The common product direction is:

1. **Fashion-focused social graph + content app**
   - Global feed, profile system, explore, groups, messaging, notifications.
2. **Commerce built into social identity**
   - Creator shops, global creator storefront, in-app purchases, sales fee layer.
3. **Role-aware experience**
   - Different user categories/roles (designer/model/stylist/etc.) with role-dependent profile tabs and capabilities.
4. **Gamified ranking + quality signals**
   - Social score / leaderboard concepts that affect creator visibility and distribution.
5. **Trust + abuse resistance**
   - Verified onboarding, phone/email verification, moderation and safety emphasis.

---

## 2) Current implementation reality (codebase scan)

## Backend shape right now

### What is actively wired at runtime
- Startup currently registers only auth + telemetry-related migrations in `configure.swift`.
- Route registration currently mounts only `AuthController` and `TelemetryController`.

This means the **runtime server surface is intentionally narrow** (auth + observability first), even though many additional module folders exist.

### Database shape status
- The only Fluent `@Model` entities currently implemented are auth models:
  - `users`, `sessions`, `verification_codes`, `signup_drafts`, `signup_verification_challenges`, `username_reservations`.
- There is a large observability schema migration (`CreateObservabilityErrorPlatformSchema`) and supporting telemetry migrations.
- Many non-auth domain migrations and model files exist in module folders but are currently empty placeholders.

### Structural gap discovered
- There are many module files present for Groups, Messaging, Feed, Explore, Profiles, Settings, Commerce, etc., but a large portion of these are scaffolds/empty files.
- This creates a **“wide tree, narrow executable core”** architecture state.

## iOS app shape right now

- App routing in `AppRootView` includes many product destinations, but several are still explicit placeholders.
- Signup/auth flows are more concretely implemented than downstream feature surfaces.

**Interpretation:** you have a valid vertical slice for authentication + observability foundations, and broad folder-level scaffolding for future modules, but not yet production-grade domain persistence + service wiring for the broader app vision.

---

## 3) Critical architectural priorities before the next major feature block

These are ordered so you avoid rework and “feature debt”.

## Major (must-do) items

1. **Define authoritative domain model boundaries (bounded contexts)**
   - Lock module ownership and aggregate roots before feature expansion:
     - Identity/Auth
     - Profile & Graph
     - Content (posts/showcase/articles)
     - Messaging
     - Groups/Tasks
     - Commerce (Creator Shop + Orders)
     - Reputation/Leaderboard
     - Moderation/Safety
   - Outcome: avoids circular dependencies and duplicated business rules.

2. **Create a migration governance strategy**
   - Decide whether empty migration files should be removed until ready, or filled and registered behind stable order.
   - Establish a strict migration registration policy (single source of truth + deterministic ordering + no “orphan migrations”).
   - Outcome: prevents schema drift and environment inconsistencies.

3. **Stabilize an “API contract first” workflow**
   - `BackendSchemaSpec.swift` is currently empty.
   - Make this (or an equivalent OpenAPI/contract package) authoritative and versioned.
   - Introduce compatibility checks in CI (client DTO ↔ server DTO parity).
   - Outcome: keeps iOS and backend aligned as teams/modules grow.

4. **Separate product domain DB from observability DB concerns**
   - Observability is very advanced relative to core product data.
   - Define explicit retention/indexing/storage policies so telemetry volume cannot degrade core transactional workloads.
   - Outcome: preserves performance and keeps operational cost predictable.

5. **Implement module activation pattern (scaffold -> alpha -> live)**
   - For each module, require:
     - model + migration + service + route + tests + observability contract
   - Only then register in bootstrap.
   - Outcome: avoids half-wired modules entering production accidentally.

6. **Introduce architecture fitness tests**
   - Add tests that fail if:
     - routes are declared without service coverage,
     - migrations exist but are not registered,
     - non-empty controllers have no tests,
     - placeholders remain in “live” app flows.
   - Outcome: structural quality enforced continuously, not manually.

## Minor (should-do) items

1. **Document a capability matrix by role** (designer/model/stylist/writer/brand/etc.).
2. **Normalize naming conventions** across iOS/server modules (some legacy naming patterns remain).
3. **Define idempotency + retry policy** for high-risk writes (signup finalization, purchases, message delivery).
4. **Create seed data + local dev bootstrap scripts** for realistic feature development.
5. **Add explicit feature flags** for each future module route and UI surface.
6. **Write ADRs (architecture decision records)** for: ranking strategy, moderation pipeline, store payout/fee semantics.

---

## 4) Recommended “next major piece” to build

Given current maturity, the best next major piece is:

## **Profile + lightweight social graph foundation**

Why this before feed/messaging/commerce:
- It is the dependency for personalization, follow graph, ranking, and profile-based commerce.
- It reduces future rewrites across nearly every remaining feature.

### Suggested execution sequence
1. **Profile Core Vertical Slice**
   - profile model + edit/read API + visibility/privacy controls.
2. **Graph Core Vertical Slice**
   - follow/unfollow + follower counts + minimal relationship edges.
3. **Read-optimized profile projection**
   - profile header view model and tab config generated from role + privacy.
4. **Only then start Feed v1**
   - once identity/profile/graph primitives are stable.

---

## Execution note

A dedicated execution companion for Phase A now exists at:
- `docs/phase-a-execution-playbook.md`

That playbook is the operational tracker and enforces an explicit stop after Phase A completion before any automatic jump into Profile implementation.

---

## 5) Concrete 2-phase implementation plan from today

## Phase A (structural hardening, 1–2 weeks)
- Fill `BackendSchemaSpec.swift` with authoritative contracts.
- Add migration inventory tool/check and enforce registration parity.
- Introduce module activation checklist in docs + CI.
- Add architecture fitness tests for route/migration/test parity.

## Phase B (next capability, 2–4 weeks)
- Build Profile + Graph vertical slice end-to-end (server + iOS).
- Replace placeholder profile destination in iOS with real surface.
- Keep feed/explore/messaging unregistered until profile/graph tests and SLOs pass.

---


## 5.1) Estimated implementation size (Phase A + B)

Approximate **net new code** estimate (server + iOS + tests + tooling):

- **Phase A:** ~1,200 to 2,200 LOC
  - contract definitions + parity checks: 250–500
  - migration inventory / registration guardrails + CI wiring: 250–450
  - architecture fitness tests: 350–700
  - module activation checklist / lightweight infra glue: 150–350

- **Phase B:** ~2,400 to 4,200 LOC
  - Profile vertical slice (models, migrations, service, controllers, DTOs, tests): 1,200–2,000
  - Graph vertical slice (follow edges, counts/projections, APIs, tests): 900–1,600
  - iOS integration replacing profile placeholders + contract alignment: 300–600

**Combined estimate:** **~3,600 to 6,400 LOC**.

Notes:
- This assumes incremental implementation inside current scaffolding (not a large refactor/restructure).
- If you choose stricter infra hardening (full OpenAPI generation, stronger CI policy packs, perf test harnesses), add ~800–1,500 LOC.

---

## Phase A completion status

Phase A structural framework/tooling is now complete, with closeout captured in:
- `docs/phase-a-closeout-report.md`

Per stop-line policy, the next step is a dedicated Profile architecture design pass (no automatic implementation jump).

---

## 6) Risks if you skip this structural work

1. Feature velocity appears high but produces compounding refactors.
2. Data model inconsistencies emerge across role/profile/store domains.
3. iOS/backend contract drift increases QA churn.
4. Observability signal quality can become high while product correctness remains low.

---

## 7) Definition of ready for the next major feature after Profile+Graph

Move to the next major surface (e.g., Feed v1) only when:
- Profile+Graph migrations are registered and tested.
- Contract parity checks pass in CI.
- Placeholder routes/views replaced for that slice.
- Load/perf smoke tests pass on profile read + follow write paths.
- Observability dashboards exist for those endpoints.
