# Feature & Subfeature Surface Refactor Playbook

**Last updated:** 2026-04-10  
**Scope:** iOS app + Vapor backend + shared observability/error/security architecture.

---

## Why this exists

When we add a feature surface (example: Account Center, Help & Learn, Near You, Bookmarks, new Commerce surfaces), consistency breaks when we update only UI/routes and forget observability, error taxonomy, or bootstrap registration.

This playbook separates work into:

1. **Idea-stage changes (no endpoint/UI implementation yet)**
2. **Implementation-stage changes (when coding starts)**

Use this as the canonical checklist before opening PRs.

---

## Phase A — Idea stage (add immediately once feature is approved)

> Goal: establish naming, taxonomy, and folder contracts early so implementation has a safe lane.

### A1) Define canonical names and event/error taxonomy (shared)

**Always update:**
- `observability/catalog/telemetry-catalog.schema.json`
- `tools/observability/generate_telemetry_catalogs.py` (run only; edit if format/pipeline changes)
- generated outputs:
  - `ios-app/Muses3/PlatformCore/LoggingTracking/Contracts/GeneratedObservabilityCatalog.swift`
  - `server/Sources/MusesServer/Core/LoggingTracking/Contracts/GeneratedTelemetryCatalog.swift`

**Why now:** keeps client/server catalog parity and prevents ingestion rejects once implementation starts.

### A2) Register module-level observability ownership (backend)

**Always update:**
- `server/Sources/MusesServer/Core/LoggingTracking/Contracts/ModuleObservability.swift`

Add:
- `ModuleName` case (only for user/product-facing modules)
- `ModuleObservability` registry entry (events, errors, audit actions)

### A3) Ensure feature-area routing knows new event prefixes (backend)

**Always update:**
- `server/Sources/MusesServer/Core/LoggingTracking/Contracts/TelemetryCatalog.swift`

Add prefix mapping in `featureArea(for:)` so events do not collapse into generic defaults.

### A4) Create folder contracts for frontend/backend surfaces

**Always create folders early:**
- Backend root: `server/Sources/MusesServer/Modules/<Feature>/...`
- Frontend root: `ios-app/Muses3/Features/<Feature>/...`

For Commerce specifically, keep one bounded context and split by surface + shared workflow:
- Surface: `ProfileStore`, `GroupStore`, `GlobalStore`, `ShoppingBag`
- Shared: `Domain`, `Pricing`, `Checkout`, `Policies`

Reference docs:
- `server/Sources/MusesServer/Modules/Commerce/README.md`
- `ios-app/Muses3/Features/Commerce/README.md`

### A5) Add architecture/spec note before coding

**Should update:**
- `docs/architecture/` (this folder)
- optionally `docs/specs/` for endpoint/UI behavior contract

---

## Phase B — Implementation stage (when coding starts)

> Goal: wire runtime behavior, routing, persistence, telemetry emission, and tests.

## B1) Backend feature/module wiring

### Routing and endpoint registration

**Add or update:**
- module route/controller files under `server/Sources/MusesServer/Modules/<Feature>/`
  - usually `Controllers/`, `Routes/`, `DTOs/`, `Services/`
- global route bootstrap registration:
  - `server/Sources/MusesServer/Bootstrap/routes.swift`

### Service bootstrap and dependency registration

**Update when new shared services/writers/reporters are introduced:**
- `server/Sources/MusesServer/Bootstrap/registerServices.swift`
- `server/Sources/MusesServer/Core/Extensions/Application+Services.swift`

### Persistence and migration registration

**If new tables/columns needed:**
- add migration in module folder or core migration folders:
  - `server/Sources/MusesServer/Modules/<Feature>/Migrations/`
  - `server/Sources/MusesServer/Core/Database/Migrations/`
  - `server/Sources/MusesServer/Core/LoggingTracking/Migrations/` (if observability schema changes)
- register migration in:
  - `server/Sources/MusesServer/Bootstrap/configure.swift`

### Request pipeline and middleware touchpoints

**Review for cross-cutting behavior impact:**
- `server/Sources/MusesServer/Bootstrap/configure.swift` (global middleware stack)
- `server/Sources/MusesServer/Middleware/ErrorMiddleware.swift`
- `server/Sources/MusesServer/Middleware/LoggingContextMiddleware.swift`
- `server/Sources/MusesServer/Middleware/RequestTraceMiddleware.swift`
- auth/security middleware in `server/Sources/MusesServer/Middleware/`

### Observability + error emission in implementation code

**Use from controllers/services/workers:**
- `Observability.recordTelemetry(...)`
- `Observability.recordAudit(...)`

**Key contracts and persistence involved:**
- `server/Sources/MusesServer/Core/LoggingTracking/Contracts/TelemetryContracts.swift`
- `server/Sources/MusesServer/Core/LoggingTracking/Diagnostics/ErrorEventWriter.swift`
- `server/Sources/MusesServer/Core/LoggingTracking/Persistence/ErrorEventRecord.swift`
- `server/Sources/MusesServer/Core/LoggingTracking/Persistence/TelemetryEventRecord.swift`

### Backend tests to add/update

**Coverage expectations:**
- route/controller tests: `server/Tests/MusesServerTests/TelemetryControllerRouteTests.swift` + feature route tests
- catalog behavior: `server/Tests/MusesServerTests/TelemetryCatalogTests.swift`
- client/server catalog parity: `server/Tests/MusesServerTests/ObservabilityCatalogParityTests.swift`

---

## B2) iOS feature/subfeature wiring

### Feature folders and composition

**Add implementation inside:**
- `ios-app/Muses3/Features/<Feature>/<Subfeature>/`

### Navigation and route registration

**Update when a new screen/flow route is introduced:**
- `ios-app/Muses3/Application/Navigation/Models/AppRoute.swift`
- `ios-app/Muses3/Application/Navigation/Services/AppRouter.swift`
- `ios-app/Muses3/Application/AppRoot/AppRootView.swift` (destination switch)

### Dependency injection and app-root wiring

**Update if the feature needs assembly/composition changes:**
- `ios-app/Muses3/Application/DependencyInjection/`
- `ios-app/Muses3/Application/AppRoot/AppRootState.swift`
- `ios-app/Muses3/Muses3App.swift`
- `ios-app/Muses3/Application/DependencyInjection/DependencyContainer.swift`

### Client observability and error framework

**For instrumentation at screen + subview + interactor level:**
- catalog/contracts:
  - `ios-app/Muses3/PlatformCore/LoggingTracking/Contracts/ObservabilityCatalog.swift`
  - `ios-app/Muses3/PlatformCore/LoggingTracking/Contracts/TelemetryContracts.swift`
- runtime telemetry:
  - `ios-app/Muses3/PlatformCore/LoggingTracking/InfrastructureTelemetry.swift`
  - `ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/AnalyticsEngine.swift`
  - `ios-app/Muses3/PlatformCore/LoggingTracking/ObservabilityLifecycleCoordinator.swift`
- diagnostics/logging:
  - `ios-app/Muses3/PlatformCore/LoggingTracking/Diagnostics/DiagnosticsCenter.swift`
  - `ios-app/Muses3/PlatformCore/LoggingTracking/Logging/LogCategory.swift`
- error framework:
  - `ios-app/Muses3/PlatformCore/Errors/AppError.swift`
  - `ios-app/Muses3/PlatformCore/Errors/ErrorPresenter.swift`
  - `ios-app/Muses3/PlatformCore/Errors/CrashReportDelivering.swift`

### Client tests to add/update

- `ios-app/Muses3Tests/PlatformCore/LoggingTracking/TelemetryCatalogParityTests.swift`
- `ios-app/Muses3Tests/PlatformCore/LoggingTracking/AnalyticsEngineTests.swift`
- feature-level tests under corresponding feature test targets

---

## Observability evolution model for subfeatures/subviews

When subfeatures appear (example: `Commerce/ProfileStore/ProductDetail`, `Commerce/ShoppingBag/CheckoutSummary`), evolve telemetry with a layered pattern:

1. **Module remains stable** (`commerce`) for ownership and alerting.
2. **Surface metadata segments dashboards** (`surface=profile|group|global|bag`).
3. **Subview metadata adds precision** (`subview=product_detail|bag_summary|checkout_review`).
4. **Event name hierarchy remains predictable**:
   - `commerce.profile_store.view.started`
   - `commerce.profile_store.view.completed`
   - `commerce.profile_store.view.failed`
5. **Error code hierarchy mirrors event taxonomy**:
   - `COMMERCE_PROFILE_STORE_LOAD_FAILED`
   - `COMMERCE_SHOPPING_BAG_CHECKOUT_FAILED`

This avoids module explosion while enabling deep observability slices.

---

## Security, observability, and error consistency rules

1. **Do not create user-feature modules for internal concerns** (e.g., security as a product surface) unless the feature is explicitly user-facing.
2. Security remains cross-cutting in middleware/policy/services, not a user surface taxonomy by default.
3. Any new error exposed to client/server pipelines must be cataloged and parity-generated.
4. Any new telemetry event sent by clients must exist in shared schema before rollout.

---

## “Always check” command set before PR

```bash
# 1) ensure catalog source of truth contains expected names
rg -n "<feature_prefix>|<ERROR_CODE_PREFIX>" observability/catalog/telemetry-catalog.schema.json

# 2) regenerate client/server catalogs
python tools/observability/generate_telemetry_catalogs.py

# 3) verify client/server catalog parity
python tools/observability/check_catalog_parity.py

# 4) ensure new route/module is registered in server bootstrap
rg -n "register\(|routes\(" server/Sources/MusesServer/Bootstrap

# 5) ensure iOS route wiring exists for new screens
rg -n "case <route>|destinationView\(for:" ios-app/Muses3/Application
```

---

## Final readiness checklist (copy into PRs)

- [ ] Feature/subfeature naming exists in shared telemetry schema.
- [ ] Generated iOS/server catalogs regenerated.
- [ ] Backend `ModuleObservability` updated (user-facing modules only).
- [ ] Backend `TelemetryCatalog.featureArea(for:)` updated.
- [ ] Backend routes + services + migrations registered (if applicable).
- [ ] iOS routes + assemblies + root wiring updated (if applicable).
- [ ] Error taxonomy updated (client/server as needed).
- [ ] Observability metadata includes `surface` (and `subview` when useful).
- [ ] Parity/build/tests pass.

