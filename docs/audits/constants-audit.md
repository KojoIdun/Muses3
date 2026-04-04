# Constants Audit: hardcoded limits and refactor plan

## Scope and method
- Audited iOS frontend (`ios-app/Muses3`) and Vapor backend (`server/Sources/MusesServer`) with focus on input limits and duplicated policy values.
- Used targeted searches for length/count guards, truncation (`prefix`), resend cooldowns, and OTP/password/username/display-name constraints.

## High-confidence input-limit hotspots

### Frontend (iOS)
| Policy value | Current locations | Recommendation |
|---|---|---|
| OTP length = `6` | `VerificationCodeTextField` hard-cap, `SignupVerificationPresenterLogic` truncation/submit guard, `PhoneVerificationEntity` strict validation | **Global auth constants** (shared within frontend auth module). This value is protocol-level and reused across screens/components. |
| Phone digits = `10` and mask groups `3-3-4` | `MaskedPhoneTextField` cap and formatting segments, `SignupPresenter` sanitization/enable checks | **Local constants in a `PhoneInputPolicy`** (frontend-only, locale-dependent). Keep near masking logic, not app-global. |
| Username min/max = `3/30` | `SignupPresenter` sanitize/validate | **Global signup policy constants** (frontend auth-wide) because the same rule is mirrored in multiple frontend+backend files. |
| Display name max = `50` | `SignupPresenter` sanitize/validate, `SignupInteractor+Helpers` sanitize | **Global signup policy constants**; currently duplicated in at least two frontend layers. |
| Password min/max = `8/32` | `SignupPasswordPresenterLogic`, `SignupInteractor+Password`, `SignupPasswordView` max field length | **Global signup policy constants**; duplicated across view/presenter/interactor. |
| Email max length = `254` | `SignupPresenter.isValidEmail` | **Keep local** to email validator unless backend introduces authoritative email-length contract. |
| Location text max = `80` and country code max = `3` | `SignupInteractor+Location` | **Global signup policy constants** in frontend auth module because backend uses same limits. |
| Phone verification resend cooldown = `30s` | `PhoneVerificationInteractor` | **Global auth constants** if this flow must align with backend policy. |

### Backend (Vapor)
| Policy value | Current locations | Recommendation |
|---|---|---|
| OTP length = `6` | `VerificationService.verifyCode` guard, `CodeGenerator` default digits (`6`) | **Global auth policy constants**; protocol-level contract. |
| OTP attempts = `5`, resend cooldown = `30s` | `VerificationPolicyService`, `SignupDraftService` challenge creation | **Global auth policy constants** (single source, already partially centralized; finish migration). |
| Username min/max = `3/30` | `SignupUsernameService`, duplicated again in `AuthService` | **Global auth signup constants**; remove duplicate definitions from `AuthService`. |
| Password min/max = `8/32` | `SignupPasswordService`, duplicated in `AuthService`, plus `PasswordHasher` has `>=8` floor | **Global auth password constants** + define clear boundary between generic hasher floor and signup policy. |
| Display name max = `50` | `SignupDisplayNameService` | **Keep local to signup policy constants** unless reused elsewhere. |
| Signup min age = `13` | `SignupDraftService`, duplicated in `AuthService` | **Global signup constants**; avoid divergent legal policy enforcement. |
| Draft lifetime = `20m` | `SignupDraftService` | **Keep local in signup draft policy** (domain-specific lifecycle, not generic app constant). |
| Username reservation lifetime = `15m` | `SignupUsernameService`, duplicated in `AuthService` | **Global signup constants** for username reservation behavior. |
| Location text max = `80`, country code max `3` | `SignupLocationService` | **Global signup policy constants** to align with frontend transport sanitization. |

## Does each limit belong where it is now?

### Keep local (good as-is)
- **UI/formatting-only constraints** (e.g., phone visual grouping `3-3-4`) should remain close to formatting components.
- **One-off algorithmic guardrails** (e.g., `CodeGenerator` valid digit range `4...10`) can stay local if not a product contract.
- **Validator-internal limits** (like email `254`) can stay local if not externally shared and not duplicated.

### Move to module-global/shared constants
- Any value that is both:
  1) **business policy**, and
  2) **repeated across layers** (view + presenter + interactor + service),
  should be centralized.
- In this codebase, that includes: OTP length, username min/max, password min/max, display-name max, location max lengths, resend cooldown, age floor.

## Safe refactor plan (non-breaking)

### Phase 1: introduce constants only (no behavior change)
1. Add frontend constants container (e.g., `SignupInputPolicy` in `ios-app/.../SignupEntity/SignupInputPolicy.swift`) with exact current values.
2. Add backend constants container (e.g., `AuthPolicy` under `Modules/Auth/Domain` or `Services`) with exact current values.
3. Keep existing literals in place initially and add temporary compile-time aliases where needed.

**Why non-breaking:** no call sites changed yet; runtime behavior is unchanged.

### Phase 2: literal replacement with equality-preserving edits
1. Replace hardcoded literals with constants **one value family at a time** (OTP, username, password, etc.).
2. Do not change error message text, regexes, or branching order.
3. Keep serialization/contracts unchanged (`"email"`, `"phone"`, DTO field names).

**Why non-breaking:** each replacement is referentially transparent (`literal == constantValue`), so control flow and outputs remain identical.

### Phase 3: duplication removal + consistency checks
1. Remove duplicate definitions in `AuthService` where logic is delegated to focused services.
2. Ensure frontend and backend policy sets are intentionally mapped (documented parity table).
3. Add tests/assertions to detect drift (e.g., OTP length and password bounds in both layers).

**Why non-breaking:** removing unused duplicates reduces drift risk; authoritative paths stay in existing services.

### Phase 4: targeted regression tests
- Backend tests:
  - Signup password boundaries (`7/8/32/33`).
  - Username boundaries (`2/3/30/31`).
  - OTP format rejection when not exactly 6 digits.
- Frontend tests:
  - Presenter/interactor validation parity for password/username/display-name/location.
  - Input components enforce same caps as presenter rules.

**Why non-breaking:** tests verify old and new behavior equivalence before/after refactor.

## Quick parity risks discovered
1. `AuthService` still carries duplicated policy constants even though dedicated services now own most logic. This is drift-prone.
2. Frontend has an empty `SignupInputPolicy.swift`, while limits are spread across presenter/interactor/views — clear opportunity for centralization without changing behavior.
3. Phone verification cooldown (`30s`) is local in iOS interactor and policy-driven in backend; should reference one frontend constant linked to backend policy docs.

## Suggested target constant layout
- Frontend:
  - `SignupInputPolicy` (username/password/display-name/location caps, OTP length).
  - `PhoneInputPolicy` (US formatting segmentation and max digits).
  - `VerificationPolicy` (resend cooldown).
- Backend:
  - `AuthPolicy.Signup` (age, username/password/display-name/location limits, draft lifetimes where appropriate).
  - `AuthPolicy.Verification` (OTP length, attempts, resend cooldown).

This structure keeps UI-only formatting local while centralizing true product/business constraints.
