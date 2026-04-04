# Telemetry reshaping completion gap assessment

Date: 2026-04-02
Source baseline: `docs/telemetry-scalability-extendability-audit.md` + `implementationplan.txt`

## Why the codebase is not "finished" yet

The telemetry audit document marks Phases 2, 3, 4, and 5 as **started** (🟡), not complete. It also defines explicit closure gates that must pass before each phase flips to done.

In practical terms, the codebase has significant progress, but it has not yet met all phase-completion criteria and manifest closure requirements.

## Concrete unfinished work

### 1) Phase closure gates are still open
The audit still lists closure gates for:
- Phase 2 (runtime delivery-knob consistency + diagnostics checks),
- Phase 3 (controller thinness + stage ownership + checks),
- Phase 4 (typed runtime/source preference + compatibility coverage + heuristic centralization),
- Phase 5 (deterministic bootstrap guardrails + constrained override behavior).

Until those gates are demonstrably satisfied, the reshaping plan is not complete.

### 2) Manifest reconciliation is not closed
The execution plan says to reconcile the full manifest and explicitly defer any intentional misses.

Running the reconciliation tool currently reports 5 missing manifest entries:
- `ios-app/Muses3Tests/PlatformCore/LoggingTracking/AnalyticsEngineTests.swift`
- `ios-app/Muses3Tests/PlatformCore/LoggingTracking/TelemetryCatalogParityTests.swift`
- `server/Tests/MusesServerTests/Telemetry/TelemetryControllerTests.swift`
- `server/Tests/MusesServerTests/Telemetry/TelemetryIngestionPipelineTests.swift`
- `.github/workflows/ci.yml`

These are tracked as deferred paths in `observability/catalog/telemetry-manifest-deferred.txt`, but they remain unresolved implementation debt for true closeout.

### 3) Later implementation phases remain pending (from implementation plan)
`implementationplan.txt` still identifies major forward work:
- activating richer observability schema paths,
- broadening vertical instrumentation coverage across product pipelines,
- completing operational alerting/release-health/dashboard surfaces.

## Estimated remaining LOC to finish from current baseline

This is a planning estimate intended for roadmap sizing (not a quote).

### A) Close current audit phases (2–5) and manifest debt
- Fill/restore missing test coverage files + pipeline/controller regression tests: **~600–1,100 LOC**
- CI workflow wiring for parity/reconciliation gates: **~60–180 LOC**
- Phase gate hardening/refactors (thin-controller and runtime/source cleanup + docs proof points): **~300–700 LOC**

Subtotal A: **~960–1,980 LOC**

### B) Implement remaining roadmap phases (as documented in implementation plan)
- Schema activation/backfill/writer updates: **~900–1,800 LOC**
- Cross-feature instrumentation expansion (auth refinements + messaging/realtime/feed/search + remaining verticals): **~1,500–3,500 LOC**
- Operational layer (alerts, release health/reporting plumbing): **~700–1,600 LOC**

Subtotal B: **~3,100–6,900 LOC**

## Total estimate

- **To close the current telemetry audit plan only (near-term completion): ~1.0k–2.0k LOC**
- **To complete the full implementation-plan horizon after that: additional ~3.1k–6.9k LOC**
- **Grand total from today to "fully finished" against both docs: ~4.1k–8.9k LOC**

## Notes

- Range width reflects uncertainty in migration strategy (single large migration vs staged production migrations), and whether instrumentation rollout uses lightweight adapters vs deeper feature-specific telemetry surfaces.
- If the team narrows scope to "audit close only" and keeps later implementation phases out of definition-of-done, completion can be achieved at the lower near-term range.
