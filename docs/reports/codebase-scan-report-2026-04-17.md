# Codebase Scan Report — Organization, Architecture, Scalability, Security

_Date:_ 2026-04-17  
_Scope scanned:_ `server/`, `ios-app/`, repo-level tooling and infra configs.  
_Method:_ static architecture review + guardrail scripts in `tools/phase_a` and `tools/observability`.

## Executive Summary

The codebase shows **strong intentional architecture direction** (modular server slices, explicit DTO/service boundaries, iOS VIPER-style layering, and many compliance/telemetry checks). However, there are multiple **high-impact consistency and security hygiene gaps** that will cause future refactor friction and potential production risk if left unresolved.

Top priorities:
1. **Fix iOS/server contract drift checks** (false negatives and real drift both exist).
2. **Harden secret/config defaults** so production startup fails fast on insecure config.
3. **Stop tracking runtime uploads/binaries in Git** and update ignore rules.
4. **Reconcile observability catalog generation/parity** to avoid blind spots in telemetry governance.

---

## What I Ran

- `python3 tools/phase_a/check_route_group_parity.py`
- `python3 tools/phase_a/check_auth_endpoint_parity.py`
- `python3 tools/phase_a/check_contract_authority.py`
- `python3 tools/observability/check_telemetry_schema_and_frontend_error_integrity.py`
- `python3 tools/observability/check_catalog_parity.py`
- `python3 tools/observability/check_phase_closure_invariants.py`
- `swift test` (in `server/`; blocked by dependency fetch networking in this environment)

---

## Findings

## 1) iOS ↔ Server infrastructure/contract mismatch guardrails are failing (High)

### Evidence
- Client contract expects route groups only `auth` and `telemetry`, while server currently mounts additional public groups (`media`, `system`) from bootstrapping routes.
- Auth endpoint parity script reports **zero discovered server auth endpoints** despite server `AuthController` clearly registering many `/auth/*` routes.
- This indicates at least one of:
  - Contract spec not updated to current route surface.
  - Parity extraction logic stale/brittle vs current route declaration style.

### Why it matters
- Refactors and release checks can give misleading confidence.
- CI contract checks may fail noisily or be ignored over time, reducing trust in guardrails.

### Recommended actions
- Expand `BackendSchemaSpec.expectedRouteGroups` to include intended public groups, or scope the checker strictly to auth-critical groups.
- Update endpoint parity parser to detect chained `publicAuth.post("signup", ...)` declarations used by `AuthController`.
- Add one integration test that introspects registered routes and compares to spec as authoritative runtime truth.

---

## 2) Observability catalog parity drift on iOS (High)

### Evidence
- `check_catalog_parity.py` fails for iOS generated eventNames and errorCodes.
- Extra iOS catalog entries (not in schema):
  - events: `profile.owner.load.*`, `profile.presenter.*`
  - error code: `PROFILE_LOAD_FAILED`

### Why it matters
- Dashboarding and alert pipelines can silently drop/ignore client events.
- Incident triage and compliance evidence become incomplete or inconsistent.

### Recommended actions
- Regenerate catalogs from a single source of truth as part of CI.
- Block merges when generated catalog files differ from schema-driven output.
- Add catalog-change checklist requiring analytics/ops sign-off.

---

## 3) Frontend error-framework guardrail mismatch (Medium)

### Evidence
- Integrity script requires login presenter snippet presence for banner state and fallback message; script flags missing snippet(s).
- The presenter inherits `bannerErrorText` from `BasePresenter` (shared state), so script assumptions appear out of date with architectural evolution.

### Why it matters
- Valuable guardrails degrade if they overfit old implementation structure.
- Teams may ignore script failures that could hide real regressions.

### Recommended actions
- Update invariant checker to accept inherited banner error ownership from `BasePresenter`.
- Prefer semantic assertions (public protocol conformance + behavior tests) over literal snippet checks.

---

## 4) Production security posture relies on logging critical misconfigs instead of hard-failing (Medium-High)

### Evidence
- `JWT_SIGNING_SECRET` has a dev fallback (`"dev-signing-secret-change-me"`).
- In production, startup logs critical if placeholder is used, but does not hard-stop from this check block alone.

### Why it matters
- Misconfigured production deployments may still start and serve traffic.
- JWT compromise blast radius is severe.

### Recommended actions
- Enforce startup failure when production uses placeholder signing secret or empty DB password.
- Add deployment-time policy checks (CI/CD) validating required secrets before rollout.

---

## 5) Repository hygiene/security: runtime uploads tracked in Git + incomplete ignore policy (Medium)

### Evidence
- Binary photos exist in tracked path: `server/dev-uploads/profile-photos/...jpg`.
- `.gitignore` currently omits `server/dev-uploads/` and similar runtime artifact directories.

### Why it matters
- Risk of PII leakage in Git history.
- Repo bloat and noisy diffs.
- Harder incident response if accidental sensitive uploads are committed.

### Recommended actions
- Remove tracked runtime upload artifacts from Git history or at minimum from HEAD.
- Add `server/dev-uploads/` to `.gitignore`.
- Route all uploads to ephemeral/local untracked paths in dev and object storage in non-dev.

---

## 6) Architecture cleanliness observations (Positive + watchlist)

### Positive signals
- Server controllers generally stay thin and delegate business logic to services.
- Route registration is modularized with authenticated/public split.
- iOS shared presenter abstraction centralizes loading/error state.

### Watchlist
- Some scripts check strict snippets and appear brittle to architectural refactors.
- Potentially wide route surface under single telemetry controller can grow into maintenance burden; monitor for split by bounded context.

---

## Prioritized Remediation Plan

1. **(P0)** Fix/realign parity scripts and contract spec with runtime route registration.
2. **(P0)** Restore observability catalog parity (schema ↔ generated iOS contract).
3. **(P1)** Change production startup checks from log-only to fail-fast for secret misconfigurations.
4. **(P1)** Remove tracked runtime uploads and harden `.gitignore`.
5. **(P2)** Refactor brittle snippet-based audit scripts into behavior/assertion-based checks.

---

## Risk Snapshot

- **Security risk:** Medium-High (secret fallback policy + tracked upload artifacts).
- **Architecture/refactor risk:** High (guardrail drift causing false negatives/positives).
- **Scalability/extensibility risk:** Medium (mostly good structure, but telemetry controller/checking ecosystem needs consolidation).
- **Operational reliability risk:** Medium-High (observability parity drift undermines signal quality).
