# Location Signup Slice Plan (Grounded to Current Code)

## 1) Current flow map from app/server entry points

### iOS runtime entry and routing
1. `Muses3App` builds one long-lived `SessionManager`, `AppRouter`, and `AppRootState`, then renders `AppRootView`.
2. `AppRootView` renders route roots and sends `.signupBirthday` to `SignupAssembly.build(router:)`.
3. `SignupAssembly` wires `SignupFlowState` + `VaporAPIClient` + `SignupInteractor` + `SignupPresenter` + `SignupFlowView`.
4. `SignupFlowView` switches by `flow.step` and currently shows a placeholder for `.location`.

### Client signup progression
1. `SignupPresenter` owns per-step UI state, local validation/sanitization, and backend-step mapping (`moveToStep`).
2. Step-specific presenter extensions call step-specific interactor extensions.
3. Interactor extensions sanitize boundary input then call typed `APIClient` methods.
4. `VaporAPIClient` endpoint extensions send typed DTOs over shared private pipeline helpers.

### Server entry and auth flow
1. `Entrypoint.main` creates `Application`, calls `configure`, then executes.
2. `configure` binds DB/migrations and registers routes via `routes(app)`.
3. `routes` registers `AuthController`.
4. `AuthController` decodes request DTOs and delegates to `AuthService` (thin controller pattern).
5. `AuthService` delegates to focused services (`SignupDraftService`, `SignupUsernameService`, `SignupPasswordService`, `SignupDisplayNameService`, etc.).
6. `SignupDisplayNameService` already advances `draft.currentStep` to `location`.

## 2) Existing naming/style patterns to preserve

1. **Step-specific vertical files**:
   - iOS: `SignupPresenter/Signup<Step>PresenterLogic.swift`, `SignupInteractor/SignupInteractor+<Step>.swift`, `Views/<Step>/...`
   - Server: `DTOs/Signup<Step>RequestDTO.swift`, `DTOs/Signup<Step>ResponseDTO.swift`, `Services/Signup<Step>Service.swift`
2. **Server-authoritative progression**: client advances through `nextStep` from responses (never local guessing only).
3. **Thin controllers / fat services** on backend.
4. **Sanitize + validate at both boundaries**, with server as final authority.
5. **Draft-scoped signup contract**: all mid-signup mutations use `draftId`.

## 3) What is already done for location data

1. Backend step enums already include `location`.
2. `SignupDraft` model and migration already include:
   - `locationPermissionGranted`
   - `locationCountryCode`
   - `locationRegionCode`
   - `locationCity`
3. `User` model and migration already include matching location fields.
4. The missing part is the **location step endpoint + client step wiring/UI implementation** (currently a placeholder screen).

## 4) Next slice implementation plan (location permission + optional data)

### Step A — Add server DTO + route/service for location step
- Add `SignupLocationRequestDTO` with:
  - `draftId: UUID`
  - `locationPermissionGranted: Bool`
  - optional `countryCode`, `regionCode`, `city` (nil allowed)
- Add `SignupLocationResponseDTO`:
  - `draftId`, accepted location fields, `nextStep`
- Add `SignupLocationService.signupLocation(request:req:)`:
  - verify draft exists/not expired/not completed
  - verify draft has reached `location` readiness (`hasReached(.location)` guard)
  - if permission is false: forcibly clear optional location fields
  - if permission is true: sanitize optional strings and persist
  - set `draft.currentStep = "role"`
- Wire in `AuthService.signupLocation(...)` and `AuthController` `POST /auth/signup/location`.

**Why this won’t break existing code:**
- It is additive (new DTOs + new endpoint).
- Existing routes/contracts remain unchanged.
- Existing step sequence still works; only `.location` behavior becomes implemented.

### Step B — Keep iOS networking contract extension-based
- Extend `APIClient` with `submitSignupLocation(_:)`.
- Add iOS DTOs:
  - `SignupLocationRequestDTO`
  - `SignupLocationResponseDTO`
- Add `VaporAPIClient+SignupLocation.swift` using existing `sendJSONRequest` path `auth/signup/location`.

**Why this won’t break existing code:**
- Keeps same networking architecture and does not mutate existing endpoint implementations.
- New method is only consumed by location step flow.

### Step C — Add interactor + presenter step logic following existing pattern
- Add `SignupInteractor+Location.swift` boundary sanitization + delegation.
- Add `SignupLocationPresenterLogic.swift` with:
  - `wantsLocation` state
  - pending permission request state
  - submit action for both branches:
    - branch 1: user taps “Not now” -> submit `locationPermissionGranted = false`
    - branch 2: user taps “Allow location” -> trigger iOS permission prompt, then submit
  - map backend `nextStep` via existing `moveToStep`.

**Why this won’t break existing code:**
- Isolated to location step extension files.
- Reuses existing presenter/interactor state machine and error mapping.
- Does not alter username/password/display-name behavior.

### Step D — Implement location UI screen (replace placeholder)
- Create `Views/Location/SignupLocationView.swift`.
- Keep visual language aligned with existing signup views:
  - heading + helper text
  - bordered/prominent primary button
  - optional secondary button (“Not now”)
  - inline error text style matching existing steps.
- Replace `.location` placeholder in `SignupFlowView` with `SignupLocationView()`.

**Why this won’t break existing code:**
- Only swaps placeholder with real view at one switch case.
- Uses existing environment-injected presenter.

### Step E — Permission prompt and data extraction strategy (iPhone prompt)
- Add a tiny `LocationPermissionClient` wrapper around `CLLocationManager` to:
  - request `whenInUse` authorization
  - read coarse location info (country/region/city via reverse geocoding) when allowed
- Keep this wrapper called from presenter layer boundary (or interactor helper) so the SwiftUI view stays dumb.

**Why this won’t break existing code:**
- New helper is isolated and only invoked in location step.
- Avoids touching unrelated auth/session/navigation code.

## 5) Compatibility proof checklist (to run during implementation)

1. Compile check ensures new APIClient requirement is implemented by `VaporAPIClient`.
2. Route check confirms existing auth endpoints still return same payloads.
3. Manual signup path check:
   - birthday -> method -> identifier -> verify -> username -> password -> display name -> location
4. Branch checks:
   - Skip location (`permission=false`) advances to role.
   - Allow location prompts iOS dialog and persists accepted data.
5. Regression check for display-name next-step mapping remains `location` and now resolves to real view.

## 6) Execution order I will use when coding

1. Server DTO/service/controller/authservice wiring.
2. iOS transport DTO/API client method.
3. iOS interactor + presenter location logic.
4. UI screen replacement in flow switch.
5. Validation/sanity checks.

This order preserves server-first contract safety, then transport, then feature logic, then UI.
