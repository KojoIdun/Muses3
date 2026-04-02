# Telemetry framework reshaping plan (ready-to-execute)

Date: 2026-04-01
Owner: Platform Observability
Status: Execution-ready plan replacing prior audit-only document

## Goal
Reshape the telemetry framework to improve:
1. scalability under higher event volume,
2. extendability for new feature pipelines,
3. elimination of brittle hardcoded behavior.

This plan is written to be actionable immediately and includes a full file manifest of all code/docs intended to change.

---


## Current implementation status (live)
- ✅ Phase 1 completed: canonical schema + generator + parity checker are in place, CI runs generation/parity checks, and iOS namespaced catalog constants now come from generated definitions.
- 🟡 Phase 2 started: `TelemetryDeliveryConfiguration` introduced and wired with default-equivalent behavior.
  - ✅ Increment landed: unit coverage added for delivery configuration bounds/default-preservation behavior (clamp invalid values to safe minimums while preserving explicit valid knobs).
  - ✅ Increment landed: analytics flush path now emits queue snapshot diagnostics (`pending_count`, `oldest_age_seconds`) from full outbox snapshot state (including retry-scheduled entries) before delivery attempts, and unit coverage added for this behavior.
  - ✅ Increment landed: outbox snapshot contract simplified to `snapshot()` (removed unused `asOf` parameter) to align API semantics with implementation.
  - ✅ Increment landed: snapshot diagnostics are now best-effort (snapshot failures warn but do not abort flush), with warning emission rate-limited until a successful snapshot reset; successful recovery now emits an info signal to make recovery explicit.
  - ✅ Increment landed: queue snapshot handling extracted into a dedicated `AnalyticsEngine` helper, reducing flush-loop branching complexity while preserving behavior.
- 🟡 Phase 3 started: ingestion validation/enrichment/persistence/attempt stages are now scaffolded; controller delegates validation, enrichment, ingest write, and attempt recording through pipeline adapters; dedicated pipeline unit tests now added.
  - ✅ Increment landed: ingestion pipeline tests now explicitly cover performance metric catalog validation path (`validatePerformanceMetricName`) for accept/reject behavior.
  - ✅ Increment landed: validation stage now emits metric-specific uncataloged failure metadata (`rejected_uncataloged_metric_name` + metric-focused reason), and controller performance ingest now reuses stage-provided failure metadata to avoid duplicated reason/result literals.
  - ✅ Increment landed: performance metric validation now has a dedicated stage API (`validatePerformanceMetricName`) and pipeline metric-object helper (`validatePerformanceMetric`), reducing controller knowledge of validation internals while preserving rejection semantics.
  - ✅ Increment landed: validation stage now exposes event/error/performance object-level validation entrypoints used by pipeline adapters, reducing stage API leakage into pipeline/controller wiring while preserving validation ordering semantics.
  - ✅ Increment landed: attempt-recording stage now logs explicit skip/debug context once when writer is unavailable (to avoid noisy repeated logs) and warns on write failures (with runtime/validation/catalog-version/retryability context), improving operational visibility without changing ingest outcomes.
  - ✅ Increment landed: controller attempt-recording call-sites now build a shared attempt context (event/metric ID, runtime, catalog version, payload size, optional error code), reducing duplicated wiring while preserving status/result behavior.
  - ✅ Increment landed: controller ingest paths now emit attempts through a context-based `recordAttempt` helper that centralizes server catalog/version-status derivation, preserving result semantics while reducing repeated branch arguments.
  - ✅ Increment landed: controller best-effort supplemental persistence blocks now use a shared helper that preserves existing warning messages while reducing repeated try/catch logging scaffolding.
  - ✅ Increment landed: controller now routes accepted/validation-failure/ingestion-write-failure attempt outcomes through dedicated helper methods, reducing repeated status/result constants while preserving ingest behavior.
  - ✅ Increment landed: attempt-recording metadata is now carried as a typed pipeline struct (`AttemptMetadata`) across controller/pipeline boundaries, reducing repeated scalar argument plumbing while preserving stored attempt semantics.
  - ✅ Increment landed: operations-reporting endpoints now resolve reporter availability and query-limit bounding through shared controller helpers, reducing repeated guard/query boilerplate while preserving route status/error semantics and default limit behavior.
  - ✅ Increment landed: event/error ingest paths now share one controller helper for ingestion + accepted/failed-attempt lifecycle orchestration, reducing duplicated do/catch attempt wiring while preserving validation ordering, supplemental persistence behavior, and response status semantics.
  - ✅ Increment landed: attempt-recording calls now use a single typed request object (`AttemptRecordRequest`) across controller and pipeline boundaries, enforcing one canonical parameter shape for shared attempt fields while preserving stored attempt semantics.
  - ✅ Increment landed: operations mutation/timeline routes now use shared controller helpers for required UUID parameter decoding and optional-result not-found resolution, reducing repeated guard blocks while preserving existing 400/404 route semantics and reason strings.
  - ✅ Increment landed: validation-result identifiers are now centralized as canonical constants (`TelemetryValidationResultCode`) and reused by validation stage, controller attempt recording, and operations reporting summaries to prevent literal drift while preserving stored values/analytics semantics.
  - ✅ Increment landed: operations endpoints now delegate request decoding/default-limit/parameter validation/not-found mapping through a typed route-context helper (`TelemetryOperationsRouteContext` + route specs), reducing repeated controller plumbing while preserving route behaviors and reason semantics.
  - ✅ Increment landed: manifest reconciliation is now executable via `tools/observability/check_phase_manifest_reconciliation.py` and wired into guardrail CI with an explicit deferred-entry list (`observability/catalog/telemetry-manifest-deferred.txt`) so phase-closure drift is measured deterministically.
  - ✅ Increment landed: ingress runtime classification now flows through a dedicated typed classifier (`TelemetryIngressRuntimeClassifier`) that centralizes runtime resolution/fingerprint/client-crash/client-diagnostics decisions while preserving existing precedence and fallback semantics.
  - ✅ Increment landed: analytics/error payload shaping now flows through a dedicated typed ingress payload context (`TelemetryIngressPayloadContext`) that centralizes kind/runtime-resolution telemetry metadata injection and context field derivation while preserving existing event/error enrichment contracts.
  - ✅ Increment landed: runtime alias parsing now delegates to a dedicated alias registry (`TelemetrySourceRuntimeAliasRegistry`) with normalized alias/token/contains matching and shared best-effort runtime selection, reducing parser drift while preserving existing runtime inference precedence.
  - ✅ Increment landed: event-side supplemental persistence (analytics fact/session, experiment assignment, funnel step, request span) now delegates through a dedicated ingestion stage (`TelemetryEventSupplementalPersistenceStage`) from controller ingest flow, reducing controller policy/SQL coupling while preserving persistence write semantics.
  - ✅ Increment landed: error-side supplemental persistence (crash report, context snapshot, session/request span, release budget, fingerprint impact, user-case/security incident) now delegates through a dedicated ingestion stage (`TelemetryErrorSupplementalPersistenceStage`) from controller ingest flow, reducing controller policy/SQL coupling while preserving persistence write semantics.
  - ✅ Increment landed: performance-side supplemental persistence (metric stream row + optional request span) now delegates through a dedicated ingestion stage (`TelemetryPerformanceSupplementalPersistenceStage`) with a typed request shape, further reducing controller coupling while preserving metric ingestion and attempt semantics.
  - ✅ Increment landed: supplemental persistence SQL/date/request-span normalization now flows through a shared ingestion SQL support helper (`TelemetryIngestionSQLSupport`) consumed by performance-stage writes, centralizing parameter/literal/shape handling while preserving existing persistence contracts and fallback semantics.
  - ✅ Increment landed: controller ingest entrypoints now delegate event/error/performance acceptance and attempt lifecycle handling to a dedicated orchestration layer (`TelemetryIngestionOrchestrator`), reducing controller branching while preserving status/reason semantics and best-effort supplemental persistence behavior.
  - ✅ Increment landed: ingestion request factory now provides a canonical error request builder and uses one canonical metric payload shape for both accepted/rejected attempt contexts, ensuring shared parameter/object contracts stay aligned across ingest paths.
- 🟡 Phase 4 started: typed `source_runtime` contract added to ingress event model with backward-compatible payload fallback support.
  - ✅ Increment landed: ingress decode now maps legacy `payload.runtime` / `payload.source` hints into typed `source_runtime` when explicit `source_runtime` is absent, preserving rollout compatibility while keeping typed precedence.
  - ✅ Increment landed: ingress decode now reuses centralized `TelemetrySourceRuntime.infer(...)` logic, keeping decode-time compatibility mapping aligned with ingress helper runtime inference paths.
  - ✅ Increment landed: runtime parser now normalizes common legacy aliases (for example `mobile_app`, `ios_app`, `backend`, worker/dependency flavored sources) into typed runtime values during compatibility mapping.
  - ✅ Increment landed: ingress helpers now normalize legacy alias values before persisting/annotating runtime fields, reducing heuristic string drift while preserving fallback behavior for unknown values.
  - ✅ Increment landed: runtime inference logic is now centralized in `TelemetrySourceRuntime.infer(...)` and reused by helper paths, reducing duplicated heuristic branches while preserving typed-precedence behavior.
  - ✅ Increment landed: controller persistence paths now use ingress runtime helpers for runtime/platform fields (instead of ad-hoc payload string fallback), improving consistency of stored runtime classification.
  - ✅ Increment landed: ingress support now provides an event-level runtime resolver helper used by controller pipeline call-sites, reducing repeated payload/source-runtime wiring logic.
  - ✅ Increment landed: ingress runtime helpers now share a single internal resolver for runtime-value and event-inference paths, preserving existing fallback differences while removing duplicated resolution branches.
  - ✅ Increment landed: client-source classifiers (crash/diagnostic snapshot detection) now normalize source hints (case/whitespace + underscore/hyphen aliases) before matching, reducing brittle literal comparisons while preserving runtime-gated behavior.
  - ✅ Increment landed: runtime/source alias normalization now flows through one canonical token normalizer reused by parser + client-source classifiers, and fingerprint routing now keys off parsed typed runtime values (preserving fallback behavior for unknown runtime strings).
- 🟡 Phase 5 started: non-dev/test no-op observability fallbacks now fail fast unless explicitly overridden via `ALLOW_NOOP_OBSERVABILITY_SERVICES=1`.
  - ✅ Increment landed: override parsing now accepts common truthy values (`1`, `true`, `yes`, `on`) for `ALLOW_NOOP_OBSERVABILITY_SERVICES`, reducing emergency-override misconfiguration risk.
  - ✅ Increment landed: fail-fast error messaging now references truthy override semantics (`1/true/yes/on`) to align operator guidance with runtime parsing behavior.
  - ✅ Increment landed: fallback-policy parsing and fail-fast message formatting now share one canonical truthy-override set, preventing drift between runtime behavior and operator guidance.
  - ✅ Increment landed: bootstrap now validates required observability writer/reporter bindings in non-dev/test environments immediately after service registration, failing fast with explicit missing-binding names when configuration is incomplete.
  - ✅ Increment landed: bootstrap validation now centralizes required-binding checks through a canonical binding list and eagerly resolves fallback-guarded services (`telemetryService`, `auditService`, `alertNotificationDeliverer`) so no-op misconfiguration fails during startup instead of first runtime access.
  - ✅ Increment landed: fallback policy now has an explicit local/test environment classifier helper, bootstrap missing-binding discovery is reusable/sorted for deterministic diagnostics, and service registration emits a success log once bootstrap binding validation passes.
- ✅ Docs alignment increment landed: framework map/catalog/error-framework/implementation-plan docs now explicitly distinguish canonical schema sources from generated artifacts and document the current implementation baseline, reducing future plan-vs-reality drift.

**How we know a phase is done:**
- A phase is done only when its deliverables are merged **and** all listed validation checks pass.

---

## Success criteria (definition of done)
- Single-source catalog generation is active for iOS + server.
- Client flush/retry knobs are runtime configurable and no longer hardcoded in constructors.
- Server ingestion controller is thin; validation/enrichment lives in dedicated ingestion pipeline services.
- Runtime/source classification is typed (not heuristic string matching).
- Startup guardrails fail fast (outside tests) when no-op telemetry fallbacks are active.
- Tests cover catalog parity, ingestion pipeline behavior, and config-driven delivery knobs.

---

## Execution order

### Phase 1 — Catalog unification (highest ROI)
**Objective:** remove split-brain event catalog maintenance.

**Work:**
- Introduce canonical schema source file.
- Add codegen script to emit iOS + server catalog artifacts.
- Replace manually maintained event/error lists with generated output.
- Add CI/parity check command.

**Deliverables:**
- Generated catalog code for iOS/server.
- Scripted regeneration workflow.
- Catalog parity test.

---

### Phase 2 — Client telemetry delivery configurability
**Objective:** make flush/retry behavior tunable per environment.

**Work:**
- Introduce telemetry delivery config model (interval, batch sizes, retry ceiling, backoff strategy).
- Wire config into `ObservabilityCenter` and `AnalyticsEngine`.
- Keep safe defaults but remove hardcoded literals from core logic.
- Add diagnostics metrics for queue depth/age + flush outcomes.

**Deliverables:**
- Configurable delivery pipeline.
- Unit tests for knob behavior and boundary handling.

---

### Phase 3 — Server ingestion pipeline extraction
**Objective:** separate ingestion policy from controller routing.

**Work:**
- Add dedicated ingestion pipeline service with stages:
  1. schema validation,
  2. catalog validation,
  3. enrichment,
  4. persistence write,
  5. attempt recording.
- Refactor `TelemetryController` to delegate to pipeline.
- Move ingress helpers into composable enrichers/normalizers.

**Deliverables:**
- Thin controller.
- Reusable ingestion pipeline components + tests.

---

### Phase 4 — Typed source/runtime contracts
**Objective:** replace string heuristics (`"worker"`, `"ios"`, etc.) with typed input contracts.

**Work:**
- Extend incoming telemetry envelope with explicit typed source/runtime enum.
- Add compatibility mapper for legacy payloads.
- Remove heuristic classification branch logic once migration is complete.

**Deliverables:**
- Strongly typed runtime source classification.
- Backward compatibility during rollout.

---

### Phase 5 — Startup safety guardrails
**Objective:** prevent silent observability misconfiguration.

**Work:**
- Add bootstrap-time health checks for telemetry service bindings.
- Permit no-op implementations only in test/local modes.
- Emit startup failure/logging in non-test environments when no-op bindings are active.

**Deliverables:**
- Misconfiguration fail-fast behavior.
- Environment-aware safety policy tests.

---

## Complete file manifest (every file intended to change)

> Note: This is the implementation manifest for the reshaping plan. If scope expands, update this section first.

### A) iOS telemetry framework files
1. `ios-app/Muses3/PlatformCore/LoggingTracking/ObservabilityCenter.swift`
2. `ios-app/Muses3/PlatformCore/LoggingTracking/ObservabilityLifecycleCoordinator.swift`
3. `ios-app/Muses3/PlatformCore/LoggingTracking/InfrastructureTelemetry.swift`
4. `ios-app/Muses3/Features/SharedFeatureTelemetry.swift`
5. `ios-app/Muses3/PlatformCore/LoggingTracking/Contracts/ObservabilityCatalog.swift` (replaced by generated artifact output path as part of Phase 1)
6. `ios-app/Muses3/PlatformCore/LoggingTracking/TelemetryCatalogVerifying.swift`
7. `ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/AnalyticsEngine.swift`
8. `ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/HTTPTelemetryBatchDeliverer.swift`
9. `ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift`
10. `ios-app/Muses3/PlatformCore/LoggingTracking/PersistentTelemetryStores.swift`
11. `ios-app/Muses3/PlatformCore/LoggingTracking/Diagnostics/DiagnosticsCenter.swift`
12. `ios-app/Muses3/PlatformCore/LoggingTracking/Logging/LogDestination.swift`

### B) server telemetry framework files
13. `server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryController.swift`
14. `server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryIngressSupport.swift`
15. `server/Sources/MusesServer/Core/LoggingTracking/Contracts/TelemetryCatalog.swift` (replaced by generated artifact output path as part of Phase 1)
16. `server/Sources/MusesServer/Core/LoggingTracking/Tracking/AnalyticsCollector.swift`
17. `server/Sources/MusesServer/Core/LoggingTracking/Tracking/EventWriter.swift`
18. `server/Sources/MusesServer/Core/LoggingTracking/Services/DatabaseEventWriter.swift`
19. `server/Sources/MusesServer/Bootstrap/registerServices.swift`
20. `server/Sources/MusesServer/Core/Extensions/Application+Services.swift`
21. `server/Sources/MusesServer/Core/LoggingTracking/Persistence/TelemetryEventRecord.swift`
22. `server/Sources/MusesServer/Core/LoggingTracking/Persistence/TelemetryIngestionAttemptRecord.swift`
23. `server/Sources/MusesServer/Core/LoggingTracking/Services/DatabaseTelemetryIngestionAttemptWriter.swift`
24. `server/Sources/MusesServer/Core/LoggingTracking/Contracts/TelemetryOperationsSummary.swift`

### C) new files to add for this reshaping effort
25. `observability/catalog/telemetry-catalog.schema.json` (single source of truth)
26. `tools/observability/generate_telemetry_catalogs.py` (codegen)
27. `tools/observability/check_catalog_parity.py` (CI guard)
28. `ios-app/Muses3/PlatformCore/LoggingTracking/Contracts/GeneratedObservabilityCatalog.swift` (generated)
29. `server/Sources/MusesServer/Core/LoggingTracking/Contracts/GeneratedTelemetryCatalog.swift` (generated)
30. `ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/TelemetryDeliveryConfiguration.swift`
31. `server/Sources/MusesServer/Modules/Telemetry/Ingestion/TelemetryIngestionPipeline.swift`
32. `server/Sources/MusesServer/Modules/Telemetry/Ingestion/Stages/TelemetryValidationStage.swift`
33. `server/Sources/MusesServer/Modules/Telemetry/Ingestion/Stages/TelemetryEnrichmentStage.swift`
34. `server/Sources/MusesServer/Modules/Telemetry/Ingestion/Stages/TelemetryPersistenceStage.swift`
35. `server/Sources/MusesServer/Modules/Telemetry/Ingestion/Stages/TelemetryAttemptRecordingStage.swift`

### D) tests/docs/automation files to change
36. `docs/telemetry-framework-map.md`
37. `docs/observability-catalog.md`
38. `docs/observability-error-framework.md`
39. `implementationplan.txt`
40. `ios-app/Muses3Tests/PlatformCore/LoggingTracking/AnalyticsEngineTests.swift`
41. `ios-app/Muses3Tests/PlatformCore/LoggingTracking/TelemetryCatalogParityTests.swift`
42. `server/Tests/MusesServerTests/Telemetry/TelemetryControllerTests.swift`
43. `server/Tests/MusesServerTests/Telemetry/TelemetryIngestionPipelineTests.swift`
44. `.github/workflows/ci.yml` (or equivalent CI workflow used in this repo)


### E) front-end error presentation files that will also be affected
45. `ios-app/Muses3/PlatformCore/Errors/AppError.swift`
46. `ios-app/Muses3/PlatformCore/Errors/ErrorPresenter.swift`
47. `ios-app/Muses3/Features/Authentication/Login/LoginPresenter.swift`
48. `ios-app/Muses3/Features/Authentication/Login/LoginView.swift`
49. `ios-app/Muses3/Features/Authentication/VerificationMethodSelection/VerificationMethodSelectionPresenter.swift`
50. `ios-app/Muses3/Features/Authentication/VerificationMethodSelection/VerificationMethodSelectionView.swift`
51. `ios-app/Muses3/Features/Authentication/PhoneVerification/PhoneVerificationPresenter.swift`
52. `ios-app/Muses3/Features/Authentication/PhoneVerification/PhoneVerificationView.swift`
53. `ios-app/Muses3/Features/Authentication/EmailVerification/EmailVerificationPresenter.swift`
54. `ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupPresenter.swift`
55. `ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupIdentifierPresenterLogic.swift`
56. `ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupPasswordPresenterLogic.swift`
57. `ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupUsernamePresenterLogic.swift`
58. `ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupVerificationPresenterLogic.swift`
59. `ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupLocationPresenterLogic.swift`
60. `ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupDisplayNamePresenterLogic.swift`
61. `ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupRolePresenterLogic.swift`
62. `ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupInterestsPresenterLogic.swift`
63. `ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupProfilePhotoAndGuidelinesPresenterLogic.swift`
64. `ios-app/Muses3/Features/Authentication/Signup/Views/SignupMethod/SignupMethodView.swift`
65. `ios-app/Muses3/Features/Authentication/Signup/Views/Identifier/SignupIdentifierView.swift`
66. `ios-app/Muses3/Features/Authentication/Signup/Views/Password/SignupPasswordView.swift`
67. `ios-app/Muses3/Features/Authentication/Signup/Views/DisplayName/SignupDisplayNameView.swift`
68. `ios-app/Muses3/Features/Authentication/Signup/Views/Role/SignupRoleView.swift`
69. `ios-app/Muses3/Features/Authentication/Signup/Views/Interests/SignupInterestsView.swift`
70. `ios-app/Muses3/Features/Authentication/Signup/Views/Location/SignupLocationView.swift`
71. `ios-app/Muses3/Features/Authentication/Signup/Views/ProfilePhoto/SignupProfilePhotoView.swift`
72. `ios-app/Muses3/Features/Authentication/Signup/Views/Guidelines/SignupGuidelinesView.swift`
73. `ios-app/Muses3/Features/Authentication/Signup/Views/VerifyIdentifier/SignupVerifyIdentifierView.swift`
74. `ios-app/Muses3/Features/Authentication/Signup/Views/Birthday/SignupBirthdayView.swift`

---

## Milestones and timeline (suggested)
- Week 1: Phase 1 (catalog unification) + parity CI.
- Week 2: Phase 2 (client configurability) + tests.
- Week 3: Phase 3 (server ingestion extraction) + regression coverage.
- Week 4: Phase 4 + Phase 5 rollout + docs alignment.

---

## Risks and rollout controls
- **Risk:** generated catalogs diverge from existing naming assumptions.
  - **Control:** parity tests + temporary compatibility aliases.
- **Risk:** ingestion refactor changes accepted payload behavior.
  - **Control:** snapshot tests for legacy + typed payloads.
- **Risk:** runtime configuration introduces unsafe values.
  - **Control:** strict bounds validation and fallback to safe defaults.

---

## Immediate next 5 tasks (start now)
1. Close **Phase 2** as done by proving all delivery knobs are used consistently at runtime and that boundary/default behavior remains covered by passing checks.
2. Close **Phase 3** as done by proving controller thinness + pipeline-stage ownership with compatibility checks and route-level validation coverage.
3. Close **Phase 4** as done by removing remaining heuristic runtime/source branches that are superseded by typed contracts while preserving legacy compatibility mapping.
4. Close **Phase 5** as done by proving bootstrap guardrails fail fast for misconfiguration in non-dev/test and remain overrideable only through documented truthy semantics.
5. Perform manifest reconciliation pass (items 1–74) and mark any intentionally deferred files explicitly so no scope drift remains at phase close.

---

## Phase closure checklist (remaining work to declare completion)

Use this section as the “are we done yet?” gate. A phase should only flip from 🟡 to ✅ when all items below are true.

### Executable closure tracking contract
- Machine-readable status file: `observability/catalog/telemetry-phase-closure-status.json`
- Validation command: `python3 tools/observability/check_phase_closure_status.py`
- Strict completion command (fails unless every checklist item is `done`):
  `python3 tools/observability/check_phase_closure_status.py --require-closed`
- Rendered report command:
  `python3 tools/observability/render_phase_closure_report.py --output docs/telemetry-phase-closure-report.md`
- Evidence expectation command (file/test guardrails):
  `python3 tools/observability/check_phase_evidence_expectations.py`
- Rule coverage command (status items ↔ evidence rules):
  `python3 tools/observability/check_phase_closure_rule_coverage.py`
- Source invariant command (structural code-order/ownership checks):
  `python3 tools/observability/check_phase_closure_invariants.py`
- Telemetry schema/frontend integrity command (DB parity + user-visible error rendering guardrails):
  `python3 tools/observability/check_telemetry_schema_and_frontend_error_integrity.py`
- Evidence assessment command (dry run):
  `python3 tools/observability/assess_phase_closure_evidence.py`

Status update command example:
`python3 tools/observability/update_phase_closure_status.py --item-id phase2.compatibility_parity_checks --status done --evidence "python3 tools/observability/check_catalog_parity.py (PASS)"`

Contract rules:
1. Each checklist bullet below must map 1:1 to exactly one status item in the JSON file (matched by phase + description text).
2. Status values are constrained (`open`, `in_progress`, `done`) for items and (`not_started`, `in_progress`, `done`) for phase-level status.
3. Keep evidence links current when item status changes to `done`.
4. Each status item may include `checklist_key` to lock mapping semantics when punctuation/markdown formatting changes.
5. Each status item must have at least one executable evidence rule, and each rule must reference only declared evidence commands.
6. Evidence expectations must remain anchored to concrete files/tests (validated by `check_phase_evidence_expectations.py`).
7. Source invariants for delegation/runtime precedence/bootstrap guardrails must pass (validated by `check_phase_closure_invariants.py`).

### Phase 2 closure gate
- Delivery configuration behavior remains default-equivalent for existing callers unless explicitly overridden.
- Queue snapshot diagnostics and flush outcome diagnostics are still emitted in expected paths.
- Relevant compatibility/parity checks pass.

### Phase 3 closure gate
- `TelemetryController` remains orchestration-thin; validation/enrichment/persistence/attempt logic lives in pipeline stages.
- Performance/event/error validation metadata comes from stage/pipeline APIs (not duplicated literals in controller paths).
- Relevant compatibility/parity checks pass.

### Phase 4 closure gate
- Typed `source_runtime` remains preferred when present.
- Legacy payload/runtime/source compatibility mapping remains functional and covered.
- Remaining classification heuristics are either centralized or intentionally documented.

### Phase 5 closure gate
- Non-dev/test bootstrap fails fast on missing/misconfigured observability bindings.
- Emergency override remains explicit and constrained to documented truthy semantics.
- Bootstrap validation behavior is deterministic and documented.
