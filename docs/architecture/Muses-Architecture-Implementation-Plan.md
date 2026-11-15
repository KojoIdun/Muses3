# Muses architecture remediation: preserved implementation plan

Repository: **KojoIdun/Muses3**. Source baseline: **4a569604a60fb397b98628df491a559f1354fd07**, branch `Main/11-13-26`.

This document preserves the preceding chat response without abridging its technical content. Part A is the copied response. Part B retains the fuller source-review notes from which it was produced, including additional detailed steps, consumers and verification scenarios. No application fix code is included and no empty-file cleanup is requested.

The companion [dependency and breakage map](Muses-Architecture-Dependency-Impact-Map.md) is the subsequent review. Use its correction register and coordinated change chains before implementing this historical plan; preservation does not mean an earlier recommendation is immune from correction.

## Contents

- [Part A — Preserved chat response](#part-a--preserved-chat-response)
- [Part B — Expanded source-review notes](#part-b--expanded-source-review-notes)

## Part A — Preserved chat response

<!-- PRESERVED_CHAT_BEGIN -->
**The deeper review changes the priority: protect telemetry operations, prevent unverified signup progression, and repair session/refresh-family identity before treating auth as complete.** The rest can be completed within the existing auth work and profile phases.

This plan refers to [commit `4a569604a60fb397b98628df491a559f1354fd07`](https://github.com/KojoIdun/Muses3/tree/4a569604a60fb397b98628df491a559f1354fd07). Line numbers are **one-based and specific to that snapshot**.

To keep the paths readable:

- **`I/`** = `ios-app/Muses3/`
- **`S/`** = `server/Sources/MusesServer/`
- Other paths start at the repository root.
- A listed block identifies an edit boundary or affected caller; it does not mean every line in that block should be replaced.

Empty-file cleanup is excluded. Nonempty methods that falsely report success remain included. Inactive-path risks are marked as such. This is a source-grounded implementation plan for the identified scorecard concerns, without a claim of exhaustive runtime proof. No application code was changed.

---

**1. Unify request handling**

The shared client already has useful dependencies and endpoint extensions. Extend that implementation, then move profile onto it.

**Change sites**

| Current block | Required change |
|---|---|
| `I/Infrastructure/Networking/Auth/VaporAPIClient+PrivatePipeline.swift:9–42` | Allow bodyless requests and explicitly distinguish JSON-response operations from no-content success. |
| Same file `44–74` | Make request-body presence explicit. Stop encoding a body and setting JSON Content-Type for every method. |
| Same file `76–83` | Preserve centralized path validation; make profile use it too. |
| Same file `88–145` | Execute using explicit authorization/recovery policy; retain status, headers and request context through decoding. |
| Same file `19–27, 93–145, 243–275` | Move logical completion reporting after decoding; fix duplicate failure events and actual retry accounting. |
| `I/Infrastructure/Networking/Core/AuthenticatedAPIClient.swift:14–48` | Extend the wrapper to delegate bodyless requests. Extending it alone is insufficient: profile currently bypasses it. |
| `I/Infrastructure/Networking/VaporAPIClient+Profile.swift:23–145` | Replace manual GET construction, execution, status mapping and decoding with the shared operation. |
| Same file `9–14, 150–164` | Remove obsolete manual-GET explanation and unused profile-specific error helpers after migration. |
| `I/Infrastructure/Networking/VaporAPIClient.swift:21–37, 46–47, 60–71, 83–87` | Preserve single-flight recovery, but replace its Boolean outcome and carry session context. |

Primary source: [shared pipeline](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BPrivatePipeline.swift#L9-L145).

**Implementation sequence**

1. Extend the existing request builder to represent an absent body. GET must have no encoded JSON body, including no dummy empty object.
2. Set JSON Content-Type only when sending JSON. Preserve Accept, timeout, request ID and trace ID.
3. Carry authorization policy into execution. Distinguish:
   - Public request: no app-session recovery.
   - Current-session request: one permitted recovery attempt.
   - Captured logout credential: recovery disabled.
   - Refresh credential: recovery disabled.
   - External signed URL: app bearer prohibited.
4. Keep response expectations explicit. A successful no-content operation should not enter a DTO decoder; an empty response must not become a fabricated DTO.
5. Move owner-profile GET through the common builder/executor. Preserve its path, feature telemetry area and response DTO.
6. Remove the profile retry chain at `VaporAPIClient+Profile.swift:88–112`. It currently hides retry timeout, throttling, server failure and decoding failure behind the original 401.
7. Preserve one recovery maximum. Before replaying a request, verify that its initiating account/session is still current. Categories 3–4 provide that ownership rule.
8. Do not introduce generic automatic retries for arbitrary writes. An authorization rejection must be known to precede mutation, or the endpoint needs its own idempotency/recovery contract.
9. Make request completion mean “the logical operation finished, including decoding.” Currently a successful HTTP response can emit success before decoding subsequently fails.
10. Ensure nested retry catches cannot emit two failure completions. Increment the actual attempt count and preserve one logical correlation.
11. Record cancellation separately from offline failure. Cancellation must not trigger refresh or another retry.
12. Preserve response status and relevant headers for error mapping, including Retry-After.

**Every direct shared-helper caller**

All paths below are under `I/Infrastructure/Networking/`. These callers should inherit the shared correction; they should not receive independent status switches.

| Endpoint extension and call block | Required policy |
|---|---|
| `Auth/VaporAPIClient+DeviceToken.swift:6–12` | Current-session authorization; no-content success. |
| `Auth/VaporAPIClient+Login.swift:46–53` | Public; rejected credentials do not recover another session. |
| `Auth/VaporAPIClient+SignupStart.swift:67–74` | Public; signup policy rejection remains local to signup. |
| `Auth/VaporAPIClient+SignupUsername.swift:41–48` | Draft capability; preserve username versus lifecycle conflicts. |
| `Auth/VaporAPIClient+SignupPassword.swift:40–47` | Draft capability; preserve validation, expiry and service failure distinctions. |
| `Auth/VaporAPIClient+SignupDisplayName.swift:36–43` | Draft capability and common error handling. |
| `Auth/VaporAPIClient+SignupLocation.swift:19–26` | Same. |
| `Auth/VaporAPIClient+SignupRole.swift:21–28` | Same. |
| `Auth/VaporAPIClient+SignupInterests.swift:16–23` | Same. |
| `Auth/VaporAPIClient+SignupProfilePhoto.swift:15–22` | Same, with upload-operation validation from category 8. |
| `Auth/VaporAPIClient+SignupGuidelines.swift:18–25` | Same, with completion recovery from category 7. |
| `Auth/VaporAPIClient+SignupVerification.swift:47–54, 72–79, 86–93` | Verify, resend and back use the draft context; no app-session recovery. |
| `Auth/VaporAPIClient+Verification.swift:48–55, 74–81` | Public verification semantics; no global recovery. |
| `Media/VaporAPIClient+Media.swift:45–52` | Signup draft capability; preserve its distinction from a future authenticated upload. |

**Other direct HTTP paths**

Separate HTTP execution is justified for some operations. Their policy still needs explicit treatment.

| Current block | Implementation instruction |
|---|---|
| `I/Application/Lifecycle/TokenRefreshService.swift:8–10, 22–32, 82–119` | Inject transport/configuration dependencies; share low-level mechanics without recursive recovery. Preserve response classification and cooldown. |
| `I/Infrastructure/Networking/Auth/VaporAPIClient+Logout.swift:17–44` | Use captured-credential, no-recovery execution. Category 5 defines acknowledged revocation. |
| `I/Infrastructure/Networking/Media/MediaUploadService.swift:69–97, 104–119` | Keep signed-object-storage semantics; inject transport and distinguish invalid response from a real HTTP status. Never attach app bearer. |
| `I/Application/Lifecycle/AppVersionGateService.swift:22–58` | Preserve its deliberate fail-open launch policy; distinguish unchecked compatibility from positively verified compatibility. |
| `I/PlatformCore/LoggingTracking/TelemetryCatalogVerifying.swift:29–52` | Preserve matching/mismatch/failed outcomes without session recovery or recursive diagnostics. |
| `I/PlatformCore/LoggingTracking/Analytics/HTTPTelemetryBatchDeliverer.swift:23–51` | Preserve batch semantics and cooldown; do not recursively instrument telemetry delivery through itself. |
| `I/PlatformCore/Errors/CrashReportDelivering.swift:27–50` | Same; retain positive acknowledgement information. |

**Two additional caller repairs**

- `I/Application/Lifecycle/PushNotificationService.swift:34–46, 50–55` currently retries every error and suppresses sleep cancellation. Restrict retries to temporary failures, honor cooldown, stop on cancellation, and bind work to the initiating session generation. An old registration task must not silently retry using a newly signed-in user’s bearer.
- Batch acknowledgement handling needs tightening at:
  - `HTTPTelemetryBatchDeliverer.swift:39–50`
  - `AnalyticsEngine.swift:85–109`
  - `CrashReportDelivering.swift:41–50, 58–60`
  - `I/PlatformCore/Errors/AppError.swift:169–188`

  Empty 207 responses must not imply complete delivery. Validate requested, delivered and failed ID sets; reject unknown or contradictory IDs; keep unacknowledged items queued. The current crash path discards positive delivered IDs and infers success from absence in the failures dictionary.

**Closure checks**

Exercise valid/invalid JSON, no-content success, every relevant HTTP failure, cancellation, recovery success and recovery failure. Assert correct headers/body, one logical terminal event, one recovery maximum, actual retry count, and no removal of unacknowledged telemetry/crash records.

---

**2. Preserve error meaning**

Fix this end to end: server classification → HTTP envelope/headers → client error → feature action.

**Adopt this outcome contract**

| Outcome | Required behavior |
|---|---|
| Invalid input | Show relevant validation; retain input. |
| Public login/verification rejection | Show operation-specific credential/code feedback. |
| Protected-request 401 | Request one session-owner recovery attempt. |
| Forbidden | Permission/policy feedback; no refresh or logout. |
| Target unavailable | Missing/unavailable state under the endpoint’s disclosure policy. |
| Conflict | Resolve the actual conflict; do not assume username taken. |
| Expired lifecycle | Distinguish expired draft from expired verification code. |
| Throttled | Retain input/credentials and honor retry timing. |
| Temporary/ambiguous failure | Safe bounded retry or explicit recovery; preserve credentials. |
| Invalid successful payload | Contract failure; no invented success or revoked-session conclusion. |
| Cancelled/superseded | Discard without offline messaging or automatic replay. |

**Server change sites**

| Block | Required change |
|---|---|
| `S/Core/Errors/ErrorMapper.swift:33–40, 69–79, 91–101` | Add truthful treatment of 410 and 422; they currently fall into internal-error classification. Preserve meaningful domain codes. |
| `S/Core/Errors/AppError.swift:4–13, 38–53, 82–92, 112–137, 240–274` | Extend the existing envelope/model only where the active outcome contract needs it. |
| `S/Middleware/ErrorMiddleware.swift:64–73` | Preserve relevant error headers, especially Retry-After, rather than rebuilding a response that loses them. |
| `S/Core/Security/RateLimitResponseComposer.swift:12–20, 44–69, 151–167` | Preserve cooldown headers; calculate retry timing consistently from the policy clock. |
| `S/Middleware/AuthRateLimitMiddleware.swift:277–293` | Reconcile its direct throttle response with the canonical envelope or documented compatibility decoder. |
| `S/Middleware/GlobalRateLimitMiddleware.swift:172–195` and response construction immediately following | Same. |
| `S/Modules/Auth/Services/VerificationService.swift:75, 231, 322, 347–351, 451, 476` | Separate resend cooldown, exhausted attempts, expired challenge and expired draft; include actual timing where applicable. |

Primary source: [server mapper](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Core/Errors/ErrorMapper.swift#L33-L101).

**Client change sites**

| Block | Required change |
|---|---|
| `I/Infrastructure/Networking/Auth/VaporAPIClient+PrivatePipeline.swift:4–7, 149–236` | Decode the existing typed envelope, not only its reason. |
| `I/Infrastructure/Networking/Core/APIClientError.swift:3–24` | Add the missing semantic cases and associated status/cooldown/domain information. |
| `I/PlatformCore/Errors/AppError.swift:3–20, 24–42, 51–99` | Preserve field errors, correlation and retry information; stop treating all coding errors as persistence-write failures. |
| Profile extension `154–164` | Remove its duplicate decoder after category 1 migration. |

**Implementation sequence**

1. Reuse `APIErrorResponseEnvelope`; do not introduce another error framework.
2. Preserve `errorCode`, `errorCategory`, `retryable`, `validationErrors`, `requestId` and `traceId`.
3. Retain HTTP status and retry headers even when the error body is empty or malformed.
4. Parse Retry-After as either delta seconds or HTTP date. Validate malformed, negative and past values using an injectable clock.
5. Use status plus request authorization policy to decide recovery. An arbitrary response body must not force logout or authorize replay.
6. Keep a compatibility fallback for legacy reason-only and error-string responses.
7. Replace message-fragment inference with stable domain codes.
8. Give unknown server codes a safe fallback while preserving their raw value for diagnostics.
9. Keep transport decoding errors separate from persistence encoding errors. Wrap errors at the boundary that knows what failed.
10. Add only required codes to the existing canonical schema and handwritten error enums; regenerate catalogs through the existing generator.

**Every identified feature error consumer**

| Consumer block | Specific repair |
|---|---|
| `I/Infrastructure/Networking/Core/APIErrorMapper.swift:15–32, 36–69` | Use central classification; preserve offline, forbidden, throttle, unavailable and lifecycle distinctions. |
| `I/Features/Profiles/Core/ProfileOwnerError.swift:13–25, 29–39, 44–64` | Stop combining authorization with authentication; preserve retry policy. Its “non-retryable” server-error description currently disagrees with its retry flag. |
| `I/Features/Authentication/Login/LoginPresenter.swift:289–318` | Separate rejected credentials, policy denial, cooldown and temporary failure. |
| `I/Features/Authentication/Shared/AuthInputPolicy.swift:94–167, 186–197` | Replace broad 401/403 and “expired” message handling with operation/domain codes. |
| `I/Features/Authentication/Signup/SignupPresenter/SignupPresenter.swift:569–606, 609–663` | Remove screen-dependent guesses that turn generic failures into duplicate email, taken username, invalid code or unavailable display name. |
| `SignupUsernamePresenterLogic.swift:114–148, 153–185` in the same presenter directory | Only a specific username-unavailable outcome means “taken.” A generic 409 can mean an invalid/completed draft. |
| `SignupIdentifierPresenterLogic.swift:187–228` | Remove duplicate-account inference from generic reasons. |
| `SignupPasswordPresenterLogic.swift:96–119` | Reserve password guidance for actual password validation. |
| `SignupVerificationPresenterLogic.swift:31–45` | Stop translating every unauthorized result into an incorrect OTP. |

Also reconcile:

- `observability/catalog/telemetry-catalog.schema.json:151–181`
- `S/Modules/SharedDomain/Errors/SharedErrorCodes.swift:3–28`

The latter supplies independent code-only defaults and has no identified production consumers. It should not override concrete error retryability.

**One correction to avoid an unnecessary repair:** ordinary database errors already propagate through `LoginService.swift:369–409`. The remaining hardening site is `415–421`, where schema compatibility is inferred from error strings. Restrict compatibility handling to explicitly supported legacy schema faults, or retire it after migration. Do not report ordinary database outages as already swallowed.

**Closure checks**

Test the actual auth limiter, global limiter and verification response shapes—not just invented mapper fixtures. Verify 410/422 are not critical retryable internal errors; generic service failures never fabricate duplicate-account facts; forbidden access never produces expired-session copy.

---

**3. Give session recovery one decision-maker**

Keep the existing single-flight refresh. Replace the ambiguous result and move transition authority into the session layer.

**All active recovery sites**

| Block | Required change |
|---|---|
| `I/Application/Lifecycle/TokenRefreshService.swift:17–20, 41–119` | Replace Boolean outcome with refreshed, terminal rejection, recoverable failure, cancelled/superseded and protocol-failure outcomes. |
| `I/Application/Session/Protocols/SessionManaging.swift:65–132` | Express the shared transition contract and expected session context. |
| `I/Application/AppRoot/AppRootState.swift:100–117` | Stop clearing the session for every false refresh result. |
| `I/Application/Session/Services/SessionBootstrapService.swift:36–52` | Distinguish absent access credentials from valid refresh-only credentials and inaccessible storage. |
| Same file `55–65` | Recover missing-snapshot identity from a trusted server result; current refresh cannot adopt a successful response without current/fallback user identity. |
| Same file `68–92` | Preserve credentials on temporary recovery failure; distinguish provisional local restoration from server revalidation. |
| Same file `95–118` | Prevent pre-bootstrap initial-nil publication from erasing the stored snapshot before it is read. This ordering risk needs a controlled-scheduler test. |
| `I/Application/Lifecycle/AppLifecycleManager.swift:37–48, 51–90` | Use the same outcome rules for launch, short foreground and long-background restoration. |
| `I/Application/Navigation/Services/AppCoordinator.swift:93–117` | Consume session state; stop invoking destructive expiry cleanup while deciding navigation. |
| `I/Application/Session/Services/SessionManager.swift:107–129, 229–275` | Separate access expiry from refresh invalidity; apply terminal failure only to its initiating session. |
| `I/Application/Lifecycle/TokenRefreshService.swift:122–144` | Supersede in-flight recovery as well as its timer; handle an already-near-expiry session deliberately. |
| `I/Muses3App.swift:59–80, 93–108` | Wire the shared owner into existing bootstrap, lifecycle and logout services. |

Primary source: [refresh service](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift#L41-L144).

**Implementation sequence**

1. Define the typed recovery outcome before modifying callers.
2. Treat explicit refresh revocation/rejection as terminal under the endpoint contract.
3. Treat offline, timeout, 408, 429 and ordinary 5xx as recoverable or ambiguous. Preserve cooldown and the distinction between those outcomes.
4. Treat malformed successful responses as protocol failures, not proof that credentials were revoked.
5. Have the session owner decide whether to retain credentials, publish recovering state, adopt a bundle, or terminate the session.
6. Update all rows together so bootstrap and foreground cannot retain the old destructive interpretation.
7. Make missing-snapshot recovery return authoritative user and stable session identity. Do not trust an unvalidated token payload as proof of identity.
8. Start snapshot persistence after restoration, or explicitly suppress its initial pre-bootstrap write.
9. Keep routing responsive to authenticated/recovering/terminal state without duplicating credential rules.
10. Preserve existing protections against duplicate launch/foreground work and unnecessary navigation resets.

**Closure checks**

Cold start with valid credentials; expired access plus valid refresh; refresh-only state; missing snapshot; locked Keychain; revoked family; offline restoration; concurrent foreground/request recovery; near-expiry scheduling; initial nil publisher before bootstrap finishes.

Assert credentials, session state and navigation—not merely the returned recovery value.

---

**4. Protect session changes, persistence and late responses**

This category must update storage and every adoption caller together.

**Storage and owner blocks**

| Block | Required change |
|---|---|
| `I/Infrastructure/Networking/AuthTokenStore.swift:33–36, 55–97` | Correct atomicity/backup claims; replace delete-before-add access-token writes and ignored OSStatus. |
| Same file `111–149` | Distinguish missing item from locked/unavailable/corrupt storage. |
| Same file `155–177` | Make deletion results observable. |
| Same file `182–217` | Include refresh credentials in coherent bundle persistence. |
| Same file `220–266` | Separate durable pending revocation records from the active bundle. |
| `I/Application/Session/Models/AuthSession.swift:12–25` | Distinguish stable server session identity from local operation generation. |
| `I/Application/Session/Services/SessionManager.swift:103–198` | Validate and persist a complete bundle before publishing success; remove/isolate invented expiry. |
| Same file `132–154, 205–275` | Emit the actual adoption/termination cause once; login/bootstrap should not masquerade as refresh. |

**Implementation sequence**

1. Introduce an injectable Keychain adapter around the existing Security calls.
2. Persist a versioned bundle containing user identity, stable server session identity, access/refresh credentials and trusted lifetimes.
3. Prefer updating the existing item. A failed replacement must not first destroy the last valid credentials.
4. Migrate existing separate items safely: retain them until the replacement bundle is confirmed saved.
5. Define explicit Keychain accessibility/device-migration behavior. Keychain placement alone does not prove backup exclusion.
6. Return save/delete failures. A silently returning `startSession` cannot tell its caller that adoption failed.
7. Publish authenticated state only after validated persistence succeeds.
8. Remove the implicit 24-hour fallback at `SessionManager.swift:182–198`, or isolate it behind an explicit, supported legacy-server compatibility policy.
9. Reject incomplete current-contract credentials. Current conditional refresh-token saves can otherwise leave a previous account’s refresh token alongside a new account’s access token.
10. Validate incoming expired/empty data without clearing a different currently valid session.

**Every credential-adoption caller**

| Caller and block | Coordinated change |
|---|---|
| `I/Features/Authentication/Login/LoginInteractor.swift:68–108, 116–127` | Adopt once; report login success only after storage succeeds. Preserve verification-required flow. |
| `I/Features/Authentication/EmailVerification/EmailVerificationInteractor.swift:65–123` | Remove fallback expiry/separate refresh write; validate returned identity and await adoption. |
| `I/Features/Authentication/PhoneVerification/PhoneVerificationInteractor.swift:100–158` | Same; emit analytics/presenter success after committed adoption. |
| `I/Application/DependencyInjection/Assembly/Auth/SignupAssembly.swift:45–52` | Replace the nonthrowing completion path with one that can acknowledge adoption failure; retain refresh expiry currently discarded. |
| `I/Features/Authentication/Signup/SignupPresenter/SignupPresenter.swift:97–98` | Update completion contract accordingly. |
| `SignupProfilePhotoAndGuidelinesPresenterLogic.swift:133–148` | Do not reset successful signup state before adoption is acknowledged. Distinguish created-account recovery from not-created retry. |
| `I/Application/Lifecycle/TokenRefreshService.swift:104–114` | Remove separate token saves; adopt the complete validated response once. |
| `I/Application/Session/Services/SessionBootstrapService.swift:68–92, 109–123` | Restore from the secure bundle; treat UserDefaults snapshot as disposable metadata. |

**Wire blocks that must agree**

- Client `I/Infrastructure/Networking/Auth/DTOs/AuthDTO.swift:36–69`
- Client `RefreshSessionResponseDTO.swift:3–9` in that DTO directory
- Server `S/Modules/Auth/DTOs/LoginResponseDTO.swift:19–39, 63–84`
- Server `S/Modules/Auth/DTOs/SessionManagementDTOs.swift:44–63`

Refresh currently does not provide the complete authoritative identity/session information needed for safe missing-snapshot recovery.

**Fence asynchronous work**

Edit:

- `SessionManager.swift:38–39, 107–175, 205–226, 258–275`
- `TokenRefreshService.swift:17–20, 48–70, 82–114, 122–144`
- All adoption callers above
- `AppRootState.swift:109–116`
- `SessionBootstrapService.swift:36–92`

Then:

1. Advance a local generation on logout, account replacement and terminal teardown.
2. Capture generation, user, stable session and credential revision before awaiting network work.
3. Compare that context before applying credentials **or applying a failure**.
4. Stop reading whichever `currentSession.userID` happens to exist after refresh completes. That can associate A’s response with B’s current user.
5. Cancel obsolete requests, timers and backoff. Still use generation checks because cancellation cannot undo a server commit.
6. Scope single-flight tasks to the same generation/revision. Old task cleanup must not erase a newer task slot.
7. Apply the rule to login, signup and verification as well as refresh.
8. On session change, invalidate retained private feature state according to category 10.

**Closure checks**

Inject Keychain add/update/delete failures and locked reads. Hold responses through logout/account switch. Verify an old success cannot restore A, an old failure cannot sign out B, and a missing refresh token cannot retain A’s credential in B’s bundle.

---

**5. Make logout and revocation consistent**

The server needs stable session/family association before per-device logout can be truthful.

**Server repair register**

| Block | Current inconsistency and required change |
|---|---|
| `S/Modules/Auth/Services/SessionSecurityService.swift:86–111` | Initial session and refresh family are issued without a persistent association. Bind them. |
| `S/Modules/Auth/Models/RefreshTokenFamily.swift:14–21, 58–79` | Add stable owning-session association. |
| `S/Modules/Auth/Migrations/CreateRefreshTokenFamily.swift:7–18` | Historical schema reference only; add a forward migration rather than editing the deployed create migration. |
| `S/Modules/Auth/Services/RefreshTokenFamilyStore.swift:12–40` | Carry the association through issuance/store results. |
| `SessionSecurityService.swift:294–324, 553–604` | Refresh uses token-record identity as JWT sid and can create another Session. Preserve the original stable session across rotations. |
| Same file `496–550` | Validate the session owning this family, not any compliant session belonging to the user. |
| Same file `327–361` | Ordinary logout revokes one Session but all user refresh families. Apply current-session scope consistently. |
| Same file `146–186, 204–249, 252–275` | Revoke-one/others/all must revoke corresponding refresh authority as well as Session rows. |
| `RefreshTokenFamilyStore.swift:139–158` | Keep user-wide revocation for deliberate revoke-all; add narrow session/family operations. |
| `S/Modules/Auth/Controllers/AuthController.swift:242–250, 260–310` | Pass trusted stable identity and report the committed scope/result. |
| `S/Middleware/JWTMiddleware.swift:164–178` | Stop treating missing session/read failure as an authenticated valid session. Verify user association, revocation and relevant lifetimes. |
| `S/Middleware/AuthGuardMiddleware.swift:25–48` | Consume that authoritative validation result; preserve safe handling of service failure. |

Primary source: [session security service](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift#L294-L460).

**Implementation sequence**

1. Add a nullable stable-session association to refresh families.
2. Deploy writes that always populate it.
3. Backfill only relationships provable from stored history.
4. For unresolvable legacy families, use a deliberate expiry/revocation/reauthentication policy. Do not pair families arbitrarily by user.
5. Enforce the final constraints/indexes after migration.
6. Keep JWT sid stable through refresh. Token history IDs identify token records; they do not identify new device sessions.
7. Preserve original session creation time so refresh cannot reset absolute lifetime.
8. Make logout, revoke-one, revoke-others and revoke-all operate on the same session/family authority inside transactions.
9. Serialize refresh and revocation using a consistent lock order.
10. Distinguish session lookup outage from revoked/unknown session. A temporary database failure should produce the declared service failure, not false authentication or a fabricated revocation claim.

**Client logout sites**

| Block | Required change |
|---|---|
| `I/Application/Sidebar/SidebarPresenter.swift:38–71` | Move orchestration to one shared logout operation; retain confirmation UI. |
| `I/Features/Settings/SettingsInteractor.swift:44–46` | Call that same operation when Settings activates. |
| `I/Features/Settings/SettingsPresenter.swift:55–68` | Consume its observable result. |
| `I/Application/Session/Services/SessionManager.swift:205–226` | Invalidate generation and handle credential-removal failure. |
| `I/Application/Session/Services/PendingLogoutService.swift:37–55` | Drain individual durable revocation records, not one replaceable shared token slot. |
| `I/Infrastructure/Networking/AuthTokenStore.swift:220–266` | Persist a bounded collection of immutable pending revocation intents. |
| `I/Infrastructure/Networking/Auth/VaporAPIClient+Logout.swift:17–44` | Decode explicit revocation acknowledgement; stop treating any 401 as proof of refresh-family revocation. |
| `I/Infrastructure/Networking/Core/APIClient.swift:205–216` | Update logout contract. |
| `S/Modules/Auth/DTOs/SessionManagementDTOs.swift:66–69` | Return the agreed scoped result. |

**Durable logout sequence**

1. Capture immutable session/revocation context.
2. Persist pending intent **before** credential removal or the first network request.
3. Invalidate old work and remove active credentials with observable error handling.
4. Send a scoped revocation operation without refreshing the logged-out session.
5. Remove only the acknowledged pending record.
6. Retain recoverable failures with bounded backoff/cooldown.
7. Define a revocation proof usable after access-JWT expiry, limited to revoking its issuing session/family.
8. Separate permanently invalid proof from temporary delivery failure.
9. Ensure A’s late logout cannot clear B’s active credentials or B’s pending record.

**Closure checks**

Two devices; each revoke scope; refresh retains sid; offline logout followed by access expiry; termination before/after local erase; server commit with lost acknowledgement; A/B logout reordering; unknown/wrong-owner/revoked/expired sid.

---

**6. Enforce signup rules at the server boundary**

This is more than inconsistent expiry checks. Username/password continuation and finalization do not independently establish the verification invariant.

All service paths in the next table are under `S/Modules/Auth/Services/`.

**Every active draft mutation boundary**

| Service block | Required correction |
|---|---|
| `SignupUsernameService.swift:37–60, 88–101` | Require possession, selected-method verification, active lifecycle, allowed step and clock expiry before reservation/write. |
| `SignupPasswordService.swift:34–59` | Add missing verification/step prerequisites; require reserved username. Recheck under lock after expensive hashing. |
| `SignupDisplayNameService.swift:35–67` | Replace status-only/permissive progression with the shared decision; retain password prerequisite. |
| `SignupLocationService.swift:14–50` | Same; preserve clearing location when permission is false. |
| `SignupRoleService.swift:12–45` | Same, then canonical account-type validation. |
| `SignupInterestsService.swift:12–46` | Same, then count/taxonomy validation. |
| `SignupProfilePhotoService.swift:14–56` | Same, then validated upload-operation attachment. |
| `SignupGuidelinesService.swift:15–44, 87–130` | Lock and independently verify the complete invariant set before account creation. |
| `VerificationService.swift:309–343, 440–473` | Preserve existing clock/status checks; additionally bind possession, signup method and channel. |
| `SignupDraftService.swift:257–281, 317–355` | Preserve stronger lifecycle checks; add possession and serialize with continuation/finalization. |
| `S/Modules/SharedDomain/Services/MediaService.swift:72–92` | Apply the same authorized draft lifecycle before presigning. |

Primary sources: [username](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupUsernameService.swift#L37-L101), [finalization](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift#L15-L130).

**Implement the common lifecycle rule**

1. Define permitted statuses, method-specific verification, allowed current step, hard expiry and operation transition beside existing SignupStep/AuthPolicy.
2. Acquire the draft lock in the transaction that commits the write.
3. Evaluate one captured time after lock acquisition.
4. Reject `expiresAt <= now` even if cleanup has not marked the draft expired.
5. Reject cancelled/completed drafts according to the operation’s explicit replay contract.
6. Require the chosen signup method’s verified flag before post-verification continuation.
7. Repeat the full invariant check during finalization.
8. Keep value validation local to each focused service.
9. Use one lock order across draft, challenge and reservation changes.

**Authorize possession**

Current `draftToken` is generated and returned, but continuation operates using draft UUID alone.

Change:

- `SignupDraftService.swift:99–128, 174–181`
- `S/Modules/Auth/Models/SignupDraft.swift:43–47`
- Historical schema reference `CreateSignupDraft.swift:28–29, 53`
- `S/Modules/Auth/Controllers/AuthController.swift:22–37, 106–227`
- `S/Modules/Auth/Services/AuthService.swift:78–208`
- `I/Features/Authentication/Signup/Core/SignupFlowState.swift:43–49, 128–146`
- `SignupIdentifierPresenterLogic.swift:165–166`

Implementation:

1. Use a high-entropy draft capability, store its verifier/hash, and bind it to the draft/expiry.
2. Carry it as a dedicated draft authorization context/header through the existing transport.
3. Verify it before verify/resend/back/continuation/presign/attachment/finalization.
4. Keep it separate from account bearer authentication.
5. Clear it when abandoning/replacing the draft.
6. Exclude it from URLs, logs, telemetry and displayed errors.
7. Define deployment compatibility explicitly; do not retain indefinite UUID-only writes.

**All server request contracts affected**

Under `S/Modules/Auth/DTOs/`:

| DTO | Existing block |
|---|---|
| `SignupUsernameCheckRequestDTO.swift` | `10–18` |
| `SignupPasswordRequestDTO.swift` | `7–14` |
| `SignupDisplayNameRequestDTO.swift` | `10–18` |
| `SignupLocationRequestDTO.swift` | `5–20` |
| `SignupRoleRequestDTO.swift` | `5–11` |
| `SignupInterestsRequestDTO.swift` | `4–6` |
| `SignupProfilePhotoRequestDTO.swift` | `9–24` |
| `SignupGuidelinesAcceptRequestDTO.swift` | `5–20` |
| `SignupBackRequestDTO.swift` | `5–6` |
| `SignupVerifyCodeDTO.swift` | `10–28` |
| `SignupResendCodeRequestDTO.swift` | `5–8` |

With header-based authorization, these need coherent controller/context updates rather than duplicated secret fields. Update the client continuation methods and all signup helper calls listed in category 1.

**Make transitions deterministic**

Edit:

- `S/Modules/Auth/Domain/SignupStep.swift:55–72`
- `SignupDisplayNameService.swift:58–72`
- `SignupLocationService.swift:29–58`
- `SignupRoleService.swift:27–50`
- `SignupInterestsService.swift:27–51`
- `SignupProfilePhotoService.swift:29–62`
- `SignupGuidelinesService.swift:34–35`
- Username/password blocks above
- `SignupDraftService.swift:283–355`

Steps:

1. Normal Continue should mutate its expected step.
2. Explicit Back should first change the authoritative server step.
3. Repeated submission of an accepted operation should return its defined replay result.
4. Stop allowing `hasReached` followed by an unconditional immediate-next-step assignment to accidentally rewind newer state.
5. Define downstream invalidation when upstream identity, password, role or media changes.
6. Resolve Back-from-username semantics at `320–323`: if verification is cleared, provide a usable new challenge/resend path; otherwise retain verification until the identifier changes.
7. Reject stale concurrent mutation using the locked current state/revision.

**Canonical role and interest changes**

| Block | Required change |
|---|---|
| `SignupRoleService.swift:31–49, 54–71` | Accept only `no_role`, `brand`, `designer`, `stylist`, `model`, `illustrator`, `writer`. |
| `SignupGuidelinesService.swift:99, 204–220` | Strictly decode/revalidate stored account type; remove arbitrary malformed-text fallback. |
| `I/Features/Authentication/Signup/Core/SignupRoleOption.swift:3–31` | Align canonical wire values. |
| `SignupInteractor+Role.swift:7–24, 39–55` | Same; avoid silently transforming arbitrary values. |
| `I/Domain/Common/CreatorRole.swift:25–54` | Preserve six creator types plus legitimate separate no-role semantics; do not merge with RBAC. |
| `SignupInterestsService.swift:31–46, 55–79` | Enforce 1–10 canonical unique interests and membership. |
| `S/Modules/Auth/Domain/AuthPolicy.swift:33–52` | Own count constraints and taxonomy version/reference. |
| `I/Domain/Common/FashionTaxonomy.swift:1–30` | Establish a versioned shared/server authority and legacy mapping for stored display strings. |
| `SignupInteractor+Interests.swift:7–16` | Remove silent `prefix(10)` truncation. |
| `SignupInterestsPresenterLogic.swift:5–8, 12–27` | Retain matching immediate feedback; server remains authoritative. |

**Use the reservation system already present**

Change:

- `SignupUsernameService.swift:64–101, 108–147`
- `S/Modules/Auth/Models/UsernameReservation.swift:17–27, 38–49`
- Historical constraint reference `CreateUsernameReservation.swift:7–17`
- `SignupDraftService.swift:325–331`
- `SignupGuidelinesService.swift:114–130`

Steps:

1. Use the existing unique reservation table instead of querying recently touched drafts as the reservation authority.
2. Replace/release the draft’s old reservation and insert/renew the requested normalized username transactionally.
3. Safely reclaim expired reservations.
4. Map uniqueness races to a stable conflict.
5. Save `usernameNormalized` consistently.
6. Return actual reservation expiry, separate from draft hard expiry.
7. Consume the reservation on finalization.
8. Preserve User’s username uniqueness constraint at `CreateUser.swift:14–34`.
9. If email/phone uniquely identify accounts, add normalized nullable unique indexes after inspecting and resolving existing duplicates. Current availability queries do not establish those constraints.
10. Reject invalid/overlong usernames rather than silently filtering/truncating them into a different reserved value.

**Other active validation sites**

- `SignupDraftService.swift:62–94, 231–245`: validate supported canonical email/phone shape and bounded length, not merely nonempty sanitized text.
- `VerificationService.swift:299–307, 209–215`: consistently enforce the numeric OTP format before bcrypt work.
- `SignupGuidelinesService.swift:46–49, 193–201`: require a server-recognized published legal version; do not accept arbitrary/truncated nonempty strings.

**Closure checks**

Direct API attempts to skip OTP; all statuses/step/expiry boundaries; missing/wrong capability; competing username reservations; stale Back/Continue; malformed identifiers; canonical role/taxonomy cases; unknown legal version. Assert committed state after rejection.

---

**7. Make finalization and refresh safe across transactions and lost responses**

A transaction can still lose required rejection state or strand the caller after commit.

**Commit required rejection state before returning the error**

| Block | Required repair |
|---|---|
| `S/Modules/Auth/Services/VerificationService.swift:309–375` | Failed signup OTP attempt is saved at `359–363`, then an exception rolls back the transaction. Return an invalid-code outcome from the transaction, commit its increment, then emit the HTTP rejection. |
| `SignupDraftService.swift:257–276` | Either reject expired drafts without writing, or commit the expired marker before translating to Gone. |
| `SessionSecurityService.swift:383–418` | Persist replay/lifetime revocation before returning the unauthorized outcome. |
| Same file `421–433, 496–550` | Ensure session-policy rejection does not roll back the session/family invalidation it intended to perform. |

Primary source: [OTP transaction](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/VerificationService.swift#L309-L375).

1. Use typed transaction outcomes for expected rejected operations that must commit security state.
2. Throw HTTP errors after the transaction returns.
3. Keep unexpected infrastructure failures rollback-capable.
4. Serialize challenge attempts so concurrent wrong guesses cannot lose increments.
5. Read state from a fresh query/connection after each rejected request during testing.

**Repair historical refresh lookup**

Blocks:

- `RefreshTokenFamilyStore.swift:49–86, 89–98`
- `SessionSecurityService.swift:392–397, 443–446`

Steps:

1. Keep active-only lookup for callers that genuinely need it.
2. Add a focused rotation lookup that can locate and verify the presented historical token.
3. Classify unknown, active, rotated, revoked, expired and compromised states explicitly.
4. A rotated token currently becomes no-match because lookup excludes revoked rows before reuse classification.
5. Lock stable session/family authority as well as relevant token history so descendant rotation cannot escape concurrent family revocation.
6. Decide whether successor-row identity is needed. `replaced_by_family_id` currently receives the same family ID and does not distinguish successive token records.
7. Combine this with committed rejection outcomes above.

**Make SQL and tests match**

Blocks:

- `RefreshTokenFamilyStore.swift:61–77`
- `server/Tests/MusesServerTests/SOC2/AuthRefreshFamilyRouteTests.swift:111–118`

Steps:

1. Restrict PostgreSQL `NOW()`/`FOR UPDATE` handling to an explicit supported dialect path.
2. Use one consistent supplied-clock policy for lifecycle decisions.
3. Do not assume every SQLDatabase supports PostgreSQL syntax; SQLite also conforms.
4. Update test fixtures with lookup-hash, stable-session and required metadata/security schema.
5. Keep fast SQLite validation tests.
6. Run lock/concurrency cases with independent PostgreSQL connections.

**Make signup completion recoverable**

Blocks:

- `SignupGuidelinesService.swift:15–189`
- `SessionSecurityService.swift:22–111`
- `VerificationService.swift:245–274`
- `I/Features/Authentication/Signup/SignupPresenter/SignupProfilePhotoAndGuidelinesPresenterLogic.swift:106–155`

Steps:

1. Lock the draft and persist a durable draft→created-user completion result atomically with account creation.
2. Recognize an authorized repeat of the same completion before rejecting all completed drafts.
3. Revalidate category 6’s invariants under the lock.
4. Preserve database uniqueness as final authority and map conflicts deterministically.
5. Choose a concrete recovery result: completed account requiring normal login is sufficient initially; seamless retry requires a bound, expiring credential-issuance operation.
6. Do not let a completed UUID retrieve fresh credentials.
7. Make Session creation, concurrent-session enforcement and refresh-family creation one atomic issuance operation.
8. Use the caller’s transaction connection where atomicity is intended; avoid hidden `req.db` writes or nested transactions.
9. Validate signing prerequisites before irreversible commit, or provide an explicitly recoverable issuance outcome.
10. Apply the issuance primitive to login, normal verification and signup finalization.
11. Update response DTOs/client state only as required by the chosen completion receipt. Do not restart account creation after an already-created-account failure.

**Repair refresh’s post-commit boundary**

Blocks:

- `SessionSecurityService.swift:436–460`
- Same file `294–324`

Steps:

1. Put activity data required for lifetime enforcement in the rotation transaction.
2. Keep genuinely cosmetic metadata best-effort and prevent its failure from suppressing an already-issued response.
3. Prepare/validate the access-token result before allowing rotation to commit, or support its explicit recovery.
4. Return a complete immutable successful result.
5. Inject activity/signing failure and prove either no rotation committed or a known safe recovery remains.

**Define lost-response recovery**

Client block: `TokenRefreshService.swift:61–71, 97–118`.

1. Do not treat a timeout as proof the server did not rotate.
2. Specify the initial policy explicitly: reauthentication on an ambiguous rotation is acceptable.
3. Seamless recovery requires a bounded authenticated operation identity/replay contract.
4. Do not casually accept old refresh tokens through a broad grace window.
5. Test server commit followed by dropped response.

**External delivery and audit boundaries**

| Block | Required change |
|---|---|
| `SignupDraftService.swift:128–148` | Create draft and initial challenge atomically. |
| Same file `152–169` | Deliver after commit; return/recover the known draft when delivery fails. |
| `VerificationService.swift:440–532`, especially `511–524` | Commit resend challenge/delivery intent before provider work; serialize cooldown and active-challenge changes. |
| Same file `47–107` | Serialize ordinary verification challenge replacement. |
| Same file `201–262` | Serialize normal verification attempt/consume/user/session changes; prevent competing correct submissions issuing unintended duplicate sessions. |
| `SignupGuidelinesService.swift:139–165` | Emit success audit after commit or through the transaction’s required audit write. |
| `VerificationService.swift:260–262, 364–404, 536–541` | Do not let audit failure contradict or suppress an already-issued credential result. |

Normal-user failed OTP attempts currently save outside the signup transaction; they do **not** have the identical rollback defect.

**Closure checks**

Extend existing refresh-store, rotation, route and session-bundle suites. Add focused signup tests. Cover persisted attempt ceilings, historical replay and live descendants, finalization races, provider failure, audit failure, signing failure, and dropped responses.

---

**8. Strengthen media and storage guarantees**

Preserve existing purpose/type allowlists, scoped random keys, lifecycle shutdown and the global local-request `10mb` cap. These controls do not establish upload ownership or content validation by themselves.

**Provider/environment blocks**

| Block | Required change |
|---|---|
| `S/Bootstrap/configure.swift:131–179` | Explicit provider selection; fail production startup instead of silently choosing local disk. |
| `S/Core/Config/AppConfig+Storage.swift:9–26, 29–51, 64–71` | Validate credentials, bucket, region, endpoint and local base URL. |
| `S/Core/Extensions/Application+S3Storage.swift:10–12, 38–44` | Preserve one application-scoped provider/lifecycle. |
| `S/Modules/Media/Controllers/MediaController.swift:27–32, 40–44, 72–87, 116–130` | Register and defend dev routes using environment **and** provider. |
| `S/Bootstrap/routes.swift:15–19` | Keep intended signup presigning; do not blanket-require an account before signup. |

Steps:

1. Require an explicit approved production provider.
2. Reject partial credentials, invalid endpoint configuration and unintended development bucket defaults.
3. Permit local storage only in explicitly allowed development/test environments.
4. Register no development upload/read routes in production.
5. Validate startup readiness instead of merely warning about fallback.
6. Keep provider configuration secrets out of logs.

**Ownership, issuance and attachment**

Blocks:

- `S/Modules/SharedDomain/Services/MediaService.swift:49–106`
- `S/Modules/Auth/Services/SignupProfilePhotoService.swift:17–79`
- `S/Modules/SharedDomain/Models/Media.swift:100–125`
- `I/Infrastructure/Networking/Auth/VaporAPIClient+SignupProfilePhoto.swift:9–12, 25–37`

Steps:

1. Apply category 6’s draft possession, verification, step and expiry decision at presign **and** attachment.
2. Record a bounded upload operation tied to exact issued key, draft, purpose, canonical type, limits and expiry.
3. Keep prefix validation only as defense in depth.
4. Stop treating a correct prefix as proof of issuance or object existence.
5. Carry operation identity through attachment instead of accepting arbitrary client-produced keys.
6. Do not sanitize/truncate opaque keys into a different accepted identifier. Validate and reject.
7. Reject contradictory skip/attach payloads.
8. Make repeated attachment of the same operation idempotent.
9. Recheck lifecycle before committing, even if presign was valid earlier.

**Validate bytes and make accepted media immutable**

Blocks:

- `MediaService.swift:23–31, 59–65, 101–121`
- `S/Infrastructure/Storage/StorageService.swift:31–52`
- `S/Infrastructure/Storage/S3StorageService.swift:121–145`
- `AppConfig+Storage.swift:54–62`

Steps:

1. Parse declared type once and use the canonical value.
2. Validate actual object existence, bounded byte size, decoded image format, dimensions and pixel budget.
3. Support only image formats the validator genuinely handles.
4. Treat HEAD metadata as an early check, not image validation.
5. Finalize validated media into an immutable server-controlled object, or bind to an immutable provider version.
6. Do not attach a source key that remains overwriteable with the signed PUT.
7. Avoid holding a draft lock during slow object reads/decoding. Recheck operation/draft state when attaching.
8. Reconcile final-object creation if the subsequent DB write fails.
9. Correct comments that imply URL expiration enforces byte size or that a content-length-range policy is already present in these PUT signatures.

External bucket-policy enforcement was not established from repository source.

**Local-provider blocks**

- `LocalStorageService.swift:71–106, 129–161, 175–188`
- `MediaController.swift:78–106, 122–153`
- `configure.swift:50`

Steps:

1. Authorize an exact pending local upload operation with a real expiry. Base64 key encoding is not authorization.
2. Enforce expected method/type/size and prevent final-object overwrite.
3. Make local read lifetime truthful; current key URLs are permanent despite signed/expiring terminology.
4. Serve validated canonical media type rather than trusting a filename suffix.
5. Reject malformed identifiers instead of rewriting them.
6. Canonicalize paths, enforce containment and define symlink behavior.
7. Surface local-directory creation failure during startup.
8. Retain the existing global cap and add purpose-specific acceptance limits.

**Client staged upload and crop changes**

| Block | Required change |
|---|---|
| `I/Features/Authentication/Signup/SignupInteractor/SignupInteractor+ProfilePhoto.swift:44–95` | Preserve presigned/uploaded/unattached progress and inject upload dependency. |
| `SignupProfilePhotoAndGuidelinesPresenterLogic.swift:37–102` | Retain operation identity at PUT completion, not only after attachment succeeds. |
| `I/Features/Authentication/Signup/Core/SignupFlowState.swift:85–98, 147–148` | Track current selection revision and upload stage. |
| `SignupProfilePhotoView.swift:244–270` | Invalidate prior upload state when saving a new crop. |
| `SignupPresenter.swift:325–334` | Make Back/reset consistent with selection/operation invalidation. |
| `SignupDraftService.swift:283–292` | Align server Back semantics with photo replacement. |
| `I/Infrastructure/Networking/Media/MediaUploadService.swift:69–97` | Classify expiry/cancellation/provider failure without app-session recovery. |

Steps:

1. Capture draft identity, flow generation and selected-photo revision before awaiting.
2. Ignore obsolete completion after Back/reset/new photo.
3. Preserve uploaded-but-unattached operation on attachment failure or lost response.
4. Retry attachment using the same operation; do not upload another object automatically.
5. Renew an expired upload grant before PUT.
6. On selecting photo B, clear/invalidate A’s pending upload state.
7. Continue must select the operation matching the current revision, not any nonnil old key.
8. Preserve current committed photo until replacement commits.
9. Validate upload URL/provider origin according to environment policy.
10. Never attach app bearer or sign out on object-storage 403.

**Coordinated wire/caller blocks**

| File/block | Required coordinated update |
|---|---|
| `S/Modules/SharedDomain/DTOs/MediaDTO.swift:30–42, 53–68` | Draft proof/context and operation/expiry/limits response. |
| `I/Infrastructure/Networking/Media/MediaNetworkDTOs.swift:43–53, 60–76` | Mirror server contract. |
| `I/Infrastructure/Networking/Core/APIClient.swift:175–193` | Presign protocol context. |
| `I/Infrastructure/Networking/Media/VaporAPIClient+Media.swift:34–51` | Encode context through common backend transport. |
| Server `SignupProfilePhotoRequestDTO.swift:9–24` | Validated operation reference and explicit skip contract. |
| Client counterpart `4–7` | Same. |
| Server `SignupProfilePhotoResponseDTO.swift:5–17`; client counterpart `3–9` | Return authoritative attachment identity/state. |
| `VaporAPIClient+SignupProfilePhoto.swift:5–37` | Pass operation; remove opaque-key mutation. |
| `SignupInteractor.swift:86–102`; `SignupInteractor+ProfilePhoto.swift:6–34, 44–95` | Update protocol and orchestration together. |
| `SignupGuidelinesService.swift:98–130` | Promote only validated final media. |

**Cleanup and signed reads**

Change:

- `SignupDraftService.swift:283–292`
- `SignupProfilePhotoService.swift:48–56`
- `S3StorageService.swift:187–195`
- `LocalStorageService.swift:110–119`
- `StorageService.swift:51–52`

No production object-deletion caller was identified. Make cleanup failures observable, retain bounded cleanup obligations, and delete abandoned/superseded temporary objects only after checking they are not committed references.

For signed reads, change:

- `S3StorageService.swift:148–175`
- `ProfileOwnerService.swift:72–95, 117–133`
- Owner response DTOs and client snapshot in categories 9–10

Carry actual expiry, distinguish absent photo from temporarily unresolved photo, and renew through the authorized app API.

**Closure checks**

Full signup photo/skip→finalization→owner avatar journey; fabricated key; wrong capability; invalid/oversized image; source overwrite after validation; local expiry; changed crop; late completion; PUT success with lost attachment response; deletion outage; DB attachment failure; displayed image past URL expiry.

---

**9. Correct profile semantics**

The current owner path is real. Its derived metric meaning is not yet reliable.

**Change register**

| Block | Required change |
|---|---|
| `S/Modules/Profiles/Services/ProfileOwnerService.swift:66–81, 90–94, 136–140` | Remove trust→visible-score substitution and zero-filled fallback presented as computed metrics. |
| `S/Modules/Profiles/Models/ProfileMetrics.swift:17–45, 55–78` | Define metric meaning/owner and computation status; use `lastComputedAt` appropriately. |
| Historical schema reference `CreateProfileMetrics.swift:9–25` | Zero defaults do not prove computation. Preserve uniqueness; use forward migrations for genuinely new metric meaning. |
| `ProfileOwnerService.swift:83–96` | Remove random identity/current-time join-date fabrication; distinguish legitimate presentation defaults from corrupt required state. |
| `OwnerProfileController.swift:68–96` | Represent metric availability and media validity in the owner DTO. |
| `I/Infrastructure/Networking/Profile/DTOs/ProfileOwnerResponseDTO.swift:10–15, 23–76` | Mirror contract and correct comments claiming unperformed joins/computation. |
| `I/Features/Profiles/Core/ProfileOwnerSnapshot.swift:24–54, 59–71` | Make mapping validated/failable; reject invented identity and invalid metrics. |
| `I/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerInteractor.swift:58–100` | Require response user ID to equal requested owner; preserve contract/cancellation errors. |
| `I/Domain/Common/CreatorRole.swift:44–48`; `I/Features/Profiles/Core/ProfileTab.swift:42–49` | Distinguish unknown type from legitimate no-role without granting unknown capabilities. |
| `ProfileOwnerViewState.swift:13–23, 35–45, 49–68` | Add freshness and nonblocking refresh-failure information. |
| `ProfileOwnerPresenter.swift:41–75, 79–113, 117–126` | Unify success normalization, retain transient stale state, clear terminally inaccessible data, guard obsolete responses. |
| `ProfileOwnerView.swift:67–89, 95–128, 147–174` | Render freshness and dismiss owner-specific sheets after access/identity invalidation. |
| `ProfileAssembly.swift:64–90`; `MainTabShellView.swift:150–155` | Keep graph identity aligned with owner/session; test StateObject retention across account replacement. |
| `ProfileHeaderView.swift:80–110, 128–132`; `ProfileScoreRing.swift:19–22, 29–64`; `ProfileStatButton.swift:14–16, 20–34` | Render/accessibly describe unavailable metrics rather than measured zero. |

The profile files above are under their existing `I/Features/Profiles/` view/component locations; assembly is under `I/Application/DependencyInjection/Assembly/Profiles/`.

**Implementation sequence**

1. Freeze the endpoint’s actual truth. No production metric writer/computation was identified; do not build a scoring engine just to remove a misleading score.
2. Define computed zero, notComputed and unavailable explicitly. Add private/redacted only for viewer modes that actually exist.
3. Keep moderation trust, profile completion, creative score, rank and rewards semantically separate.
4. Change server/client DTOs together with compatibility handling.
5. Require the found user’s actual ID. Treat unknown historical creation date as explicit unavailable or a data-repair obligation.
6. Retain legitimate optional-name/no-role presentation defaults only where they represent product policy.
7. Validate finite/range-correct progress and valid counts before UI formatting.
8. Compare response and requested identity before accepting the snapshot.
9. Use one success-application path for initial load, retry and refresh. Refresh must normalize selected tabs too; currently only initial load does.
10. On temporary refresh failure, show authorized stale content with a recoverable notice.
11. On terminal permission/session/target loss, clear private content and related modal state.
12. Coalesce or supersede repeated loads; discard obsolete results.
13. Recreate the profile graph for owner/session replacement, not for every token rotation.
14. Update header/ring/stat APIs and accessibility labels with the new availability contract.

**Closure checks**

Missing metrics versus computed zero; trust changes not altering creative score; malformed/mismatched owner identity; unknown/no-role distinction; unavailable join date; creator→no-role refresh while a creator tab is selected; transient versus terminal refresh; repeated retry; account replacement; accessible metric descriptions.

---

**10. Make caches, retained state and media lifetimes safe**

**Current activation fact:** owner controller omits `cachePort`; server cache adapters have no identified production construction. Generic product replay also has no production coordinator caller. Those are activation constraints, not demonstrated current cross-account leaks.

**Server cache/media change sites**

| Block | Required change |
|---|---|
| `OwnerProfileController.swift:31–54`; `ProfileOwnerService.swift:45–60, 98–102` | Preserve owner authorization before private cache access; make enablement explicit. |
| `S/Infrastructure/Cache/CachePort.swift:10–20` | Define stored-value semantics, scope, version and canonical context for each key family before use. |
| Same file `17`; `ProfileOwnerService.swift:54–60, 98–102` | Prevent complete DTO caching beyond actual media validity and agreed identity TTL. |
| `profile_system_build_plan.md:382–409, 995–998` | Reconcile the proposed 900-second identity ceiling with actual activation/URL rules. |
| `StorageService.swift:43–49`; `S3StorageService.swift:161–175`; `LocalStorageService.swift:102–108`; `AppConfig+Storage.swift:56–59` | Propagate actual resolution expiry/status, not just URL strings. |
| `ProfileOwnerService.swift:74–78, 89, 117–133` | Preserve absent versus temporarily unresolved media meaning. |
| Owner DTO `75, 89`; client DTO `41–43, 70`; `ProfileOwnerSnapshot.swift:33–34, 64` | Carry media reference/revision/expiry consistently. |
| `ProfileOwnerView.swift:29–32, 46–59, 98–102`; `ProfileAvatarView.swift:16–39`; `ExpandedProfileAvatarView.swift:53–67` | Update an already-open expanded image when resolution changes; reacquire expired authorization through the app API. |
| `S/Modules/Profiles/Models/Profile.swift:16–26, 36–47`; historical `CreateProfile.swift:10–17` | Existing visibility/projection-version fields are not active policy merely because they exist. |
| `InMemoryCacheService.swift:4–7, 12–21, 28–37`; `RedisCacheService.swift:14–40` | Validate bounded finite TTL and align expiration-boundary behavior without extending security validity. |

**Implementation sequence**

1. Keep unused caching disabled while fixing the active contract.
2. Prefer caching stable facts/media references and signing at authorized response delivery.
3. If complete DTOs are cached, cap TTL by identity policy **and** URL remaining lifetime minus margin. Do not reset URL expiry when reading cache.
4. Use an explicitly owner-only projection namespace. Add viewer/scope when the stored result actually varies by viewer.
5. For future feed caching, include viewer and pagination/filter/content-policy context.
6. For future search caching, replace space→underscore encoding with collision-safe structured context. `a b` and `a_b` must not alias accidentally.
7. Distinguish group-wide membership facts from viewer-specific access decisions before designing their keys.
8. Connect invalidation to committed authoritative writes. Owner identity currently comes from Auth User; updating only Profile does not update those facts.
9. Recheck access on relevant reads/actions. TTL alone cannot fulfill a block/privacy/deletion revocation promise.
10. Preserve the declared limitation that already-issued direct signed URLs may remain usable until expiration.
11. Validate zero/negative/nonfinite/out-of-range TTL without unsafe integer conversion or Redis minimum-TTL extension.

**Local snapshot and queue sites**

| Block | Required change |
|---|---|
| `I/PlatformCore/LoggingTracking/PersistentTelemetryStores.swift:60–79, 97–102` | Add explicit scope before private-feature use; define expiry semantics. |
| `I/Infrastructure/Storage/ClientLocalPersistenceStores.swift:179–207, 443–450` | Enforce expiry on read; featureKey alone cannot identify future private snapshots across accounts. |
| `I/PlatformCore/Errors/PersistentErrorStores.swift:3–31, 65–70` | Preserve real operation idempotency separately from feature classification. |
| `I/PlatformCore/Storage/OfflineQueue.swift:10–42` | Carry owner/session scope before business replay activates. |
| `ClientLocalPersistenceStores.swift:219–279, 294–334` | Preserve owner/idempotency through persisted mapping; stop storing featureArea in a field named idempotencyKey. |
| Same file `283–288, 304–339, 342–352` | Make fallback durability, acknowledgement failure and scoped removal observable. |
| `I/Infrastructure/OfflineQueue/OfflineQueueCoordinator.swift:26–59` | Claim/coalesce replay, reject wrong-owner execution, distinguish terminal/transient errors and persist a real dead-letter disposition. |

Do not activate private business replay merely to repair the plan. These become completion criteria for its existing owning work.

**Repair the current collection-mutation concurrency gap**

Actor isolation serializes each engine read/write, but not a read→modify→write operation split by awaits.

Change `I/Infrastructure/Storage/LocalDatabaseEngine.swift:37–49`, then every affected mutation:

| Store | `ClientLocalPersistenceStores.swift` blocks |
|---|---|
| Telemetry outbox | `86–91, 111–139` |
| Breadcrumbs | `151–167` |
| Feature snapshots | `179–184, 195–207` |
| Retry operations | `219–224, 237–271` |
| Crash reports | `364–369, 380–410` |

Steps:

1. Add a no-suspension serialized collection mutation at the existing engine boundary.
2. Perform read, transformation, retention and write as one mutation.
3. Move each listed caller onto it.
4. Preserve read/corruption errors instead of replacing a malformed collection with empty data.
5. Do not confuse atomic file replacement with protection against concurrent lost updates.

**Account retention policy**

- Diagnostics currently use redacted telemetry/crash state; there are no identified private profile snapshot readers.
- Keep diagnostic retention separate from future private UI retention.
- Before private snapshots/replay activate, scope read/remove/replay to the originating account.
- Quarantine unknown-owner legacy operations rather than replaying them under the next user.
- On logout, cancel old work and purge/quarantine private state without deleting pending revocation intent indiscriminately.
- Failed acknowledgement must not be reported as durable replay success.

**Closure checks**

Cache scope/version/TTL boundaries; expired URL in an open avatar sheet; concurrent enqueue/ack/prune preserving unrelated records; expired snapshot read without another save; A→logout→B private-state isolation when activated; failed acknowledgement; simultaneous replay triggers; unknown-owner legacy records.

---

**11. Make offered behavior honest**

This category excludes intentional empty hooks from implementation work. It includes enabled actions and successful-returning nonempty stubs that promise more than they deliver.

**Active shell and navigation**

| Block | Required change |
|---|---|
| `I/Application/MainTabs/MainTabShellView.swift:90–94`; `BottomNavBarView.swift:42–55` | Plus action currently does nothing. Expose capability and disable/show unavailable until publishing works. |
| `MainTabShellView.swift:145–165`; `I/Application/AppRoot/FeatureSurfacePlaceholderViews.swift:7–46` | Describe actual unavailable destinations; activate one existing assembly at a time. |
| `I/Application/AppRoot/AppRootView.swift:78–86` | General profile routes currently build owner UI. Restrict owner routing to signed-in identity until public projection works. |
| `I/Features/Explore/ExploreRouter.swift:23–25`; `I/Features/Feed/FeedRouter.swift:29–31` | Arbitrary-creator navigation must not become an owner-mode request. |
| `AppRootView.swift:122–128`; `LoginPresenter.swift:258–265` | Preserve explicit unsupported password-recovery destination; do not claim a delivered reset flow. |

Keep the server owner-IDOR guard. A rejected request for somebody else’s owner profile should not trigger app-session recovery.

**Settings: currently not the shell’s active settings implementation**

Change:

- `I/Features/Settings/SettingsInteractor.swift:10–15, 28–42`
- `SettingsPresenter.swift:25–26, 39–51, 69–90`
- `SettingsEntity.swift:12–23`

Steps:

1. Separate capability/loading state from the value.
2. Stop returning `.defaultState` as a successful persisted read.
3. Make `updateNotifications`, `updateAnalyticsOptOut` and `updatePrivacyMode` explicitly unsupported until implemented.
4. When Settings is selected for delivery, persist through its authoritative server path and return the saved value.
5. Update presenter state from that confirmed result; retain/revert prior state on failure.
6. Prevent stale load responses from overwriting a later saved setting.
7. Delegate logout to category 5.
8. Test save→fresh read→relaunch.

Opt-out integration sites:

- `I/PlatformCore/LoggingTracking/Analytics/PrivacyAwareEventFilter.swift:11–33`
- `AnalyticsEngine.swift:41–55`
- `I/PlatformCore/LoggingTracking/ObservabilityCenter.swift:54–62`

The existing filter performs classification/redaction, not saved-consent enforcement. On activation, apply persisted consent to both enqueue and pending optional delivery; define essential diagnostics separately.

**Discovery: currently inactive in the shell**

Change:

- `I/Features/Explore/ExploreInteractor.swift:10–18, 32–43`
- `ExploreEntity.swift:12–19, 47–50`
- `ExplorePresenter.swift:48–64, 76–109`

Steps:

1. Distinguish unsupported from genuine successful zero results.
2. When activated, represent unavailable/empty/loaded/failed explicitly.
3. Send normalized query values.
4. Track/supersede both featured and search requests.
5. Prevent older searches and untracked featured loads from replacing newer query results.
6. Give loading state to the current request.
7. Define clearing/short-query behavior instead of retaining unrelated prior results.

**Router methods in nonempty files**

| Block | Treatment |
|---|---|
| `ExploreRouter.swift:27–29` | Gate dedicated search action until route and destination exist. |
| `FeedRouter.swift:25–27, 33–35` | Gate post-detail/comments until their journey is wired. |
| `SettingsRouter.swift:27–41` | All four settings subroutes need explicit availability or working destinations when activated. |
| `I/Application/Sidebar/SidebarRouter.swift:13–23` | Unused full-screen hook; do not create a second sidebar authority. |
| `I/Features/Authentication/Login/LoginRouter.swift:44–52` | Legacy methods are not active button paths; retain/retire deliberately after reference checks. |
| `PhoneVerificationRouter.swift:28–30` | Intentional session-driven hook; no independent routing implementation required. |

**Reachable profile actions**

Change:

- `ProfileOwnerView.swift:46–59, 82–89, 186–217`
- `EditProfileView.swift:23–57`
- `UserRelationshipsView.swift:32–47`
- `ProfileHeaderView.swift:53–73, 138–143`

Steps:

1. Keep unsupported actions explicitly unavailable/coming soon.
2. In existing Phase 7, deliver identity editing without making moodboard/shop completion a prerequisite.
3. An offered Save must wait for a committed write, retain the sheet on failure, then refresh/invalidate the owner projection.
4. In Phase 5, deliver the actual authorized relationship read/action flow.
5. In Phase 6, deliver only the selected real content types.
6. Gate sharing until the generated public profile URL works for another viewer and anonymous browser.
7. Build the URL safely; do not fall back to an unrelated homepage as false success.

**Audit-only services**

- `S/Modules/Settings/Services/SettingsService.swift:4–25`
- `S/Modules/Moderation/Services/ModerationService.swift:4–32`
- `S/Modules/Commerce/Purchases/Services/PurchaseService.swift:4–31`

These are audit helpers without identified active business-operation callers. Clarify that scope. When connected, derive actor identity from auth, commit the business mutation and record its actual outcome. `ModerationService.swift:24` must not infer trusted staff identity merely from a missing actor ID.

**Force-update behavior**

Change:

- `I/Application/Lifecycle/AppVersionGateService.swift:49–57, 61–87`
- `S/Core/Config/AppConfig+System.swift:5–14`
- `S/Modules/System/Controllers/SystemController.swift:9–14`

Steps:

1. Replace placeholder App Store ID with a validated release destination before enabling forced update.
2. Handle inability to open the destination visibly.
3. Strictly validate version components; `compactMap` currently drops invalid components.
4. Validate minimum/latest configuration.
5. Preserve deliberate fail-open behavior for malformed manifests/network failure.
6. Test numeric comparisons, malformed versions, unavailable update destination and offline startup.

---

**12. Clarify ownership, repair checks, and require real completion evidence**

**First protect telemetry operations**

Change:

- `S/Bootstrap/routes.swift:15–19`
- `S/Modules/Telemetry/Controllers/TelemetryController.swift:93–104, 118–152`
- `TelemetryOperationsRouteSupport.swift:79–104, 121–270`
- `S/Middleware/JWTMiddleware.swift:145–152` as composition context

[The current controller registration](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryController.swift#L118-L152) places operations reads/writes on an unguarded group. Global optional JWT hydration does not require authentication.

Implementation:

1. Split intentionally public telemetry ingestion/catalog from guarded operations within the existing controller.
2. Require authenticated operator identity and enforce existing RBAC permissions.
3. Separate read and mutation authority.
4. Derive `acknowledgedBy`, `changedBy`, `resolvedBy` and other audit identity from the authenticated actor.
5. Ignore/remove client-authored operator identity as authority.
6. Bound limit/window parameters, including excessive values and overflow.
7. Update existing anonymous-success tests to authenticated authorized fixtures.
8. Test production composition, not only a directly registered controller.

**Every affected operations route**

All suffixes below are under `/telemetry/operations/`.

| Method | Suffixes |
|---|---|
| GET, controller `120–146` | `summary`, `release-health`, `dashboard`, `alerts/triggers`, `error-fingerprints`, `security-incidents`, `user-error-cases`, `catalog/events`, `catalog/error-codes`, `abuse-signals`, `audit-logs`, `request-traces`, `client-crash-reports`, `security-incidents/:incidentID/timeline`, `client-diagnostic-snapshots`, `performance-metrics`, `analytics-event-facts`, `analytics-session-facts`, `analytics-funnel-steps`, `experiment-assignments`, `request-spans`, `release-error-budgets` |
| POST `124` | `alerts/triggers/:triggerID/acknowledge` |
| POST `126` | `error-fingerprints/:fingerprintID/status` |
| POST `128` | `security-incidents/:incidentID/resolve` |
| POST `130` | `user-error-cases/:caseID/resolve` |
| POST `134` | `abuse-signals/:signalID/action` |
| POST `147` | `alerts/evaluate` |

Preserve intentionally public catalog and validated/rate-limited ingestion routes. Do not break anonymous launch diagnostics by blanket-authenticating all telemetry.

**Make the activation map executable**

Inspect/update:

- `S/Bootstrap/routes.swift:4–27`
- `S/Modules/Auth/Controllers/AuthController.swift:19–44`
- `S/Modules/Operations/Routes/operationsRoutes.swift:3–8`
- `S/Modules/Compliance/Routes/complianceRoutes.swift:3–5`
- `S/Modules/Profiles/Routes/profileRoutes.swift:3–6`
- `S/Modules/Health/Controllers/HealthController.swift:5–7`
- `S/Bootstrap/configure.swift:25–43`

Record actual method/path/auth/permission requirements for public auth, protected session operations, draft-authorized signup/media, owner profile, telemetry operations, incidents, deployments and compliance.

Verify middleware order through composed failure tests before changing it merely to match comments.

Also repair `HealthController.swift:15–35`: readiness currently returns database counts/raw failure details publicly. Check the minimal promised dependencies, return stable redacted failure, and retain detailed errors in server logs.

**Repair contract checks**

| Block | Required correction |
|---|---|
| `I/Domain/Contracts/BackendSchemaSpec.swift:17–43` | State whether required auth endpoints are a minimum; distinguish that from full runtime inventory. |
| `tools/phase_a/check_auth_endpoint_parity.py:24–58, 65–89` | Stop equating `auth.post` text with actual mounted routes; current aliases make it report zero. |
| `tools/phase_a/check_route_group_parity.py:26–36, 43–67` | Measure helper-mounted runtime routes, not direct controller names. |
| `tools/phase_a/check_contract_authority.py:1–45` | Keep as declaration-presence evidence only. |
| `tools/phase_a/check_migration_parity.py:52–60, 80–85` | Count concrete migration declarations, not file stems alone. |
| `tools/phase_a/migration_policy_allowlist.txt:15–17` | Remove stale names and resolve active/deferred overlap. |
| `S/Bootstrap/configure.swift:93–127` | Verify ordered registration of real active migrations and new forward migrations. |

The five inert migration filenames do not justify activating unfinished tables. Repair the checker classification without turning empty-file cleanup into implementation work.

**All identified stale executable documentation paths**

| File | Edit blocks |
|---|---|
| `tools/phase_a/phase_a_policy.py` | `43–82` |
| `tools/phase_a/phase_a_status_dashboard.py` | `19, 43–46` |
| `tools/phase_a/generate_convergence_report.py` | `20–22` |
| `tools/phase_a/run_phase_a_session.py` | `26–28, 55–94` |
| `tools/phase_a/check_auth_checklist_integrity.py` | `395–400` |
| `tools/observability/phase_closure_contract.py` | `9` |
| `tools/observability/check_phase_manifest_reconciliation.py` | `41` |
| `tools/observability/check_phase_evidence_expectations.py` | `28, 91, 125` |
| `tools/observability/render_phase_closure_report.py` | `18` |
| `tools/observability/phase_closure_rules.py` | `73` |
| `.github/workflows/ci.yml` | `73–76` |
| `tools/phase_a/README.md` | `27–28, 60, 153, 218` |
| `docs/architecture/structural-architecture-roadmap.md` | `136–141, 184–189` |
| `tools/observability/tests/test_phase_closure_tools.py` | `15`, where representing actual repository paths |
| `tools/observability/tests/test_phase_closure_assessment.py` | `15`, same condition |

Steps:

1. Point moved documents to their actual `docs/architecture`, `docs/auth` and `docs/telemetry` locations.
2. Retire missing historical-ledger requirements or deliberately map them to the chosen current ledger.
3. Do not fabricate deleted completion history.
4. Use `docs/telemetry/telemetry-phase-closure-report.md` consistently for rendering and diff checks.
5. Update generated instructions so they do not recreate obsolete stop lines.
6. Rerun existing checks after correction.
7. Leave path-independent synthetic test fixtures alone.

**Wire a real iOS test target before adding a test command**

Change:

- `ios-app/Muses3.xcodeproj/project.pbxproj:191–199, 232–255, 287–289, 435–465, 469–499`
- `ios-app/Muses3/Tests/Unit/TelemetryDeliveryConfigurationTests.swift:1–38` membership
- Existing tests under `ios-app/Muses3Tests/PlatformCore/LoggingTracking/`
- `.github/workflows/ci.yml:5–8, 78–98`
- `.github/workflows/phase-a-guardrails.yml:5–26`

Steps:

1. Add a proper XCTest target and application dependency.
2. Assign existing tests to it and exclude test-only files from the synchronized application source group.
3. Commit a shared app/test scheme.
4. Verify actual targets/schemes on Xcode.
5. Select a runner/SDK compatible with the project’s current deployment target and format.
6. Add simulator build/tests alongside existing server CI.
7. Run the auth/session/profile tests introduced by these repairs.
8. Include `Main/11-13-26` or the intended default-branch pattern in push coverage.
9. Keep PR coverage and fix path filters affected by moved-document repairs.
10. Add PostgreSQL transactional cases to server CI; SQLite alone cannot prove PostgreSQL row-lock behavior.

**Reconcile existing ownership documents**

| Block | Required change |
|---|---|
| `docs/architecture/module-dependency-graph.md:6–37, 43–70` | Replace contradictory bidirectional/no-cycle and direct-feature/no-direct-import rules with a directed dependency table. |
| `profile_system_build_plan.md:359–377, 1297–1307, 1504–1512` | Replace empty-base inheritance mandates with actual behavioral/lifecycle requirements. |
| `I/Domain/Base/BaseInteractor.swift:3–10` | Correct the claim that it supplies lifecycle utilities. |
| `profile_system_build_plan.md:438–457` | Correct repository location/mandatory-pattern claims. |
| `S/Modules/SharedDomain/Repositories/UserRepository.swift:5–15`; `FluentUserRepository.swift:4–35` | Document actual unused/narrow scope; do not force every service query through it. |
| `profile_system_build_plan.md:780–1217, 1362–1414` | Distinguish acceptance targets from proved completion; bring relevant tests into each phase. |
| `docs/auth/AUTH_IMPLEMENTATION_CHECKLIST.md:5–11, 60–74, 87–92` | Resolve current-status contradictions while preserving historical completion and linking concrete regressions. |
| `docs/ai/ai-feature-delivery-framework.md:165–176` | Align completion with executed behavior/failure evidence. |
| Historical `docs/plans/profile_system_build_plan_detailed.txt:185–321, 515–567` and `_detailed_v2.txt` same blocks | Mark superseded layouts/names and point to canonical `Features/Profiles` / `Modules/Profiles`. |

Keep alias guidance for Messages/Messaging, Explore/SearchDiscovery/Search and Commerce/CreatorShop. Avoid mass-renaming working code or extracting packages solely to make the diagram look cleaner.

`RedisRuntimeClient.swift:1–1054` remains a responsibility-review signal, not 1,054 lines requiring alteration. New shared infrastructure should have a named user journey, demonstrated security need or measured operational problem.

---

**Execution order within the existing work**

These are coordinated change groups, not twelve new product slices:

1. **Close active authorization and verification gaps:** telemetry operations guards, draft possession, verified-method finalization, committed OTP attempt limits.
2. **Repair server session authority:** stable session/family association, scoped revocation, replay lookup and transaction outcomes.
3. **Complete client auth coordination:** typed errors/recovery, coherent credential persistence, generation fencing and durable logout.
4. **Finish the current owner-profile journey:** shared GET transport, truthful metric/identity state, refresh behavior and media lifecycle.
5. **Bring future capabilities forward only through their existing phases:** relationships, content, editing, moderation and cache/replay activation.
6. **Carry tests and evidence with each change:** repair target/CI/checker wiring early, then add the relevant assertions as each behavior changes.

The verification work must inspect **persisted state, credentials, authorization, UI state and recovery**, not just successful response codes. All source links used in the detailed working review were checked against this snapshot. Swift/Xcode behavior tests and production-provider checks remain implementation verification work; no runtime exploit or race reproduction is claimed here.

<!-- PRESERVED_CHAT_END -->

## Part B — Expanded source-review notes

The following notes are retained in full. Some repeat Part A deliberately; their purpose is to preserve the more detailed source evidence and verification instructions rather than compress them. References to local intermediate plan filenames are provenance labels, not additional required repository documents. The companion impact map supplies repository-relative links to these two published documents.

# Muses: implementation plan for the twelve remedy categories

Source snapshot: 4a569604a60fb397b98628df491a559f1354fd07. Empty-file cleanup excluded. Planning only; no application source changed.

# Categories 1–2: shared transport and error meaning

Source: `4a569604a60fb397b98628df491a559f1354fd07`. All line numbers below refer to that snapshot. These are edits to existing auth/profile work, not proposed new slices. `I` means `ios-app/Muses3/`; `S` means `server/Sources/MusesServer/`. Empty files are excluded. A listed consumer can inherit a corrected shared policy without needing its own replacement implementation.

## 1. Unify request handling

### 1.1 Establish the request contract before moving profile code

Primary edit blocks:

- [I/Infrastructure/Networking/Auth/VaporAPIClient+PrivatePipeline.swift:9–42](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BPrivatePipeline.swift#L9): the two public helpers require an encoded body; one decodes a DTO and one accepts an empty successful response.
- The same file **44–74**: request construction always adds JSON content type and encodes a body, regardless of method.
- The same file **76–83**: retain the existing centralized path validation; profile currently bypasses it.
- [I/Infrastructure/Networking/Core/AuthenticatedAPIClient.swift:14–48](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Core/AuthenticatedAPIClient.swift#L14): wrapper has the same mandatory-body limitation.

Ordered implementation instructions:

1. Keep `VaporAPIClient` as the concrete transport root and the feature extensions as endpoint/DTO owners. Do not introduce a second general network framework.
2. Extend the existing executor/request builder to represent an absent body explicitly. GET must send no encoded JSON, including no dummy empty object. Only attach JSON `Content-Type` when a JSON body exists; retain `Accept` for decoded JSON responses.
3. Represent authorization policy explicitly and carry it through execution, not only request construction. Required cases are unauthenticated/public, current-session bearer with permitted recovery, explicit captured bearer with recovery disabled, refresh credential with recovery disabled, and external signed URL with app authorization forbidden. These policies can be small parameters/value types inside the existing infrastructure.
4. Keep expected-response policy explicit: decoded JSON versus successful no-content response. Do not make every 204 enter the JSON decoder or accept an empty body as a fabricated DTO.
5. Keep existing base URL, timeout, encoder/decoder, injected URLSession, request ID, and trace ID in this common path. Return/carry the HTTP status, relevant headers and request context until status handling and decoding finish; returning only `Data` too early prevents consistent error/cooldown handling.
6. Extend the authenticated wrapper to expose the bodyless operation as a thin delegation. Search finds no active production consumer of the wrapper outside its own declaration, so merely extending this class does not connect profile: the next step must actually move `fetchOwnerProfile` through the common executor.

Closure checks: injected session observes GET with nil body, authorized POST with JSON body, public POST without an app bearer, and no-content success without decoding. All use the same timeout/correlation rules; unsupported or empty path components are rejected locally.

### 1.2 Move the live profile GET onto that contract

Primary edit: [I/Infrastructure/Networking/VaporAPIClient+Profile.swift:23–145](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/VaporAPIClient%2BProfile.swift#L23).

1. Replace the duplicated URL/request/token construction in **24–36** with endpoint declaration plus authorized bodyless execution. Preserve `profiles/{userID}/owner`, `ProfileOwnerResponseDTO`, and `.profilesSocialGraph` telemetry area.
2. Remove local execution/catch logic in **38–73** only after the common path supplies its telemetry/correlation and errors. The existing profile request creates a correlation object but never writes `X-Request-ID` or `X-Trace-ID` onto the request; the shared builder already does.
3. Remove the local status switch in **77–138** and let Category 2’s shared mapper handle it.
4. Eliminate the `try?` retry chain in **88–112**. It currently turns a second-request timeout, 429, 500, malformed response, or DTO decoding failure into the original 401. The common executor must surface the second attempt’s actual outcome.
5. Remove the profile-specific decoder branch in **140–145** after decode is handled once with the endpoint’s safe failure context.
6. Delete now-unused helpers in **150–164** and correct obsolete manual-GET design comments in **9–14**. Do not leave two error decoders as equally valid patterns.

Closure checks: owner GET has common headers; 403 does not recover; 401→successful refresh→success returns DTO; 401→refresh→429/503/offline/malformed JSON returns the retry’s actual failure; one recovery maximum. This refactor changes mechanics, not owner authorization or response fields.

### 1.3 Keep recovery single-flight, but make policy and replay explicit

Blocks:

- [I/Infrastructure/Networking/VaporAPIClient.swift:21–37, 46–47, 60–71, 83–87](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/VaporAPIClient.swift#L21).
- `I/Infrastructure/Networking/Auth/VaporAPIClient+PrivatePipeline.swift` **88–130**.
- `I/Application/AppRoot/AppRootState.swift` **106–117** consumes the recovery callback; Categories 3–4 own session transition/generation logic.

1. Preserve `AuthorizationRecoveryGate`; its task-await behavior is an existing safeguard.
2. Replace the Bool-only callback/gate result together with session recovery work, so recovered, terminal authentication rejection, cancelled/stale session, and temporary inability to recover remain distinct.
3. Carry request authorization policy into `perform`. Currently **109–119** attempts recovery on any first 401, including public login, signup and verification requests. Only a request authorized with the current session may enter session recovery.
4. Remove recovery from **120–130** entirely for 403.
5. For a recoverable authorized 401, wait for the shared recovery result; before replay require the same user/session generation. A concurrent account switch must never replay user A’s operation using user B’s fresh token.
6. Permit one auth replay only. Document the server guarantee that an authorization rejection occurs before the operation’s mutation; for writes without that guarantee use explicit idempotency/recovery at the owning endpoint. Do not add generic network/5xx replay to every JSON write.
7. Keep refresh and logout requests outside recursive recovery. They may share the low-level executor, but must not call the gate that depends on them.

Closure checks: many simultaneous authorized 401s share one refresh; wrong login credentials, under-age/signup-policy 403, incorrect verification code, refresh 401 and S3 403 do not initiate app recovery; logout/account switch during recovery prevents replay under another identity.

### 1.4 Give each logical request one terminal telemetry outcome

Blocks in `I/Infrastructure/Networking/Auth/VaporAPIClient+PrivatePipeline.swift`: **19–27**, **39–41**, **93–145**, **243–275**. Blocks in profile extension: **38–68**, **78–87**, **94–110**, **117–137**, **140–145**.

Confirmed issues: shared `perform` emits success at **136–138** before JSON decoding at **23**, so bad JSON emits both success and failure. Recursive retry errors are logged in the retry catch and then again by the outer catch. `retryCount` is captured once and never incremented for auth replay. Profile retry success returns without completion telemetry; several profile non-success/decode branches produce no terminal event. Request audits are emitted only on the successful shared HTTP branch.

1. Decide that requestStarted/requestCompleted describe a logical endpoint operation through decode. Place the single terminal event at that boundary; retain an independent HTTP-attempt event only if an existing consumer needs it and name it distinctly.
2. Carry one request/trace correlation and logical start time through recovery/replay. Track actual attempt number separately; increment it on replay instead of reusing the original `retryCount` value.
3. Centralize terminal failure recording so nested catches cannot emit duplicate completion events. Record HTTP status for error responses and safe classification/cooldown metadata, not bodies or tokens.
4. Capture request audit for both successful and failed HTTP responses according to the existing audit contract. Failures before a response should have no invented status code.
5. Handle cancellation as cancellation: do not turn `CancellationError` or URLSession’s cancelled error into an offline failure, user-facing retry prompt, or refresh trigger. Ensure the chosen telemetry contract has a terminal cancelled outcome without reporting success.
6. Decode first, then emit successful logical completion. No-content operations complete after their successful status check.

Closure checks: count exactly one started and one terminal event per logical operation for 200-valid, 200-invalid JSON, 204, 400/401/403/429/503, timeout, cancellation, retry success and retry failure. Audit/status metadata matches actual attempts and retry count increases.

### 1.5 All 17 direct shared-helper call sites

These are the complete direct helper calls found under nonempty `Infrastructure/Networking` files, excluding the helper definitions and the authenticated wrapper. Correct transport/error policy once; do not paste status switches into these extensions. Preserve the listed authorization choice and local endpoint payload validation. Recompile the listed consumers when helper signatures change.

All paths below are under `I/Infrastructure/Networking/`:

| File and current call block | Current authorization | Required adoption |
|---|---|---|
| `Auth/VaporAPIClient+DeviceToken.swift` **6–12** | Required | Current-session policy; test authorized 401/403 and no-content response. |
| `Auth/VaporAPIClient+Login.swift` **46–53** | Public | No session recovery; endpoint-specific credential rejection. |
| `Auth/VaporAPIClient+SignupStart.swift` **67–74** | Public | No session recovery for age/policy/identifier failure. |
| `Auth/VaporAPIClient+SignupUsername.swift` **41–48** | Public | Preserve typed username conflict and draft errors. |
| `Auth/VaporAPIClient+SignupPassword.swift` **40–47** | Public | Preserve validation versus expired draft versus service failure. |
| `Auth/VaporAPIClient+SignupDisplayName.swift` **36–43** | Public | Same common request/error path. |
| `Auth/VaporAPIClient+SignupLocation.swift` **19–26** | Public | Same common request/error path. |
| `Auth/VaporAPIClient+SignupRole.swift` **21–28** | Public | Same common request/error path. |
| `Auth/VaporAPIClient+SignupInterests.swift` **16–23** | Public | Same common request/error path. |
| `Auth/VaporAPIClient+SignupProfilePhoto.swift` **15–22** | Public | Same common request/error path. |
| `Auth/VaporAPIClient+SignupGuidelines.swift` **18–25** | Public | Preserve completion/recovery semantics from signup finalization work. |
| `Auth/VaporAPIClient+SignupVerification.swift` **47–54**, **72–79**, **86–93** | Public | Confirm, resend and back must not recover the current app session. Retain operation-specific errors. |
| `Auth/VaporAPIClient+Verification.swift` **48–55**, **74–81** | Public | Confirm/resend return verification errors, not global expiry transitions. |
| `Media/VaporAPIClient+Media.swift` **45–52** | Public | Public signup presign keeps draft-capability policy; future authenticated upload uses an explicit different auth policy. |

### 1.6 Direct transport census: consolidate policy, preserve justified exceptions

Repository-wide URLSession call search finds nine implementation files (profile has two execution call sites). The common pipeline and profile are handled above. The others require these exact treatments:

| Existing block | Implementation instruction | Verification |
|---|---|---|
| `I/Application/Lifecycle/TokenRefreshService.swift` **8–10, 22–32, 82–119** | Inject session/base URL/clock through existing DI; use no-recursive-recovery request execution. Replace broad 400…499 permanent classification at **115–116** with typed auth rejection versus 408/429/temporary failure. Preserve retry headers; do not hide malformed 200 as revoked credentials. Session adoption remains owned by Categories 3–4. | Inject refresh 429 + Retry-After, 401, malformed 200, cancellation and offline; no recursive refresh. |
| `I/Infrastructure/Networking/Auth/VaporAPIClient+Logout.swift` **17–44** | Use the shared executor’s explicit-captured-token/no-recovery/no-content policy. Preserve logout-specific revocation result; Categories 5/7 resolve why an access-token 401 does not prove family revocation. | No token-store read, no recovery, captured token unchanged; every result retains its real status. |
| `I/Infrastructure/Networking/Media/MediaUploadService.swift` **69–97, 104–119** | Keep external signed-URL credential semantics. Inject upload session for tests; classify expired/mismatched signed URL separately from app authentication. A signing 403 requests renewed upload permission as appropriate; never attach app bearer or clear app session. | Captured signed PUT has only intended media headers; 403 never calls auth recovery; malformed response is not an invented real HTTP -1 status. |
| `I/Application/Lifecycle/AppVersionGateService.swift` **22–58** | Keep deliberately documented fail-open product policy; bodyless HTTP mechanics may be shared. Do not convert network/manifest failure into forced signout or blocking launch. If diagnostics are added, distinguish unchecked from actual compatibility success. | Offline/non-200/malformed manifest still follow declared fail-open behavior; real force-update response still blocks as designed. |
| `I/PlatformCore/LoggingTracking/TelemetryCatalogVerifying.swift` **29–52** | Keep typed matching/mismatch/failed outcomes and no-session-recovery policy. No need to route its own diagnostics through recursively instrumented feature transport. | Catalog failure does not clear a user session or recursively emit unlimited network telemetry. |
| `I/PlatformCore/LoggingTracking/Analytics/HTTPTelemetryBatchDeliverer.swift` **23–51** | Keep batch/207 semantics and independent telemetry delivery. Its unsuccessful-status error presently loses Retry-After; when integrating the shared cooldown primitive, retain retry header/status for the existing queue instead of blindly adopting auth retry. Do not add recursive telemetry around telemetry delivery. | 207 partial success retains delivered/failed IDs; 429 postpones delivery according to server cooldown; 401 never invokes session recovery. |
| `I/PlatformCore/Errors/CrashReportDelivering.swift` **27–50** | Same no-recursive-diagnostics/no-auth-recovery rule; preserve batch result and cooldown/status for existing retry scheduling. | Mixed delivery is not reported as total success; temporary 429 does not discard reports or reauthenticate. |

These separate entry points are not each a defect solely because they call URLSession directly. The policy divergences and missing outcome information above are the repair scope.

### 1.7 Apply retry eligibility to the existing push-registration caller

Blocks: `I/Application/Lifecycle/PushNotificationService.swift` **34–46, 50–55**; `I/Infrastructure/Networking/Auth/VaporAPIClient+DeviceToken.swift` **4–12**.

1. Restrict the three-attempt loop to explicitly retryable temporary failures; it currently retries every thrown error, including forbidden, permanent validation, revoked credentials and contract mismatch. Use Category 2’s typed outcome and deadline.
2. Stop on cancellation and propagate cancellation from the sleep. `try?` at **45** currently suppresses cancellation and lets later attempts run.
3. Bind registration/retry work to the initiating session generation and coalesce superseded device-token work. The observer at **50–55** launches an independent task with no session identity guard; after account switching, a later attempt reads the then-current bearer in the shared helper. Categories 3–4 provide the session generation owner; do not create another session manager here.
4. Define device-token ownership transfer/logout handling in the existing push/auth journey before claiming that retrying under a new account is always correct. Report terminal failure through existing diagnostics rather than silently equating it with success.

Closure checks: transient 503 retries within the bounded policy; 403/invalid payload do not retry; 429 obeys deadline; cancelled task sends no later attempts; account switch supersedes the original registration rather than accidentally completing an operation under the wrong user.

### 1.8 Verify batch acknowledgement integrity at the existing response boundary

Blocks: `I/PlatformCore/LoggingTracking/Analytics/HTTPTelemetryBatchDeliverer.swift` **39–50**; `I/PlatformCore/LoggingTracking/Analytics/AnalyticsEngine.swift` **85–109**; `I/PlatformCore/Errors/CrashReportDelivering.swift` **41–50, 58–60**; `I/PlatformCore/Errors/AppError.swift` **169–188**. Server contract: `S/Modules/Telemetry/Controllers/TelemetryController.swift` **78–81, 287–315, 333–349**.

This is a confirmed permissive response path, with data-loss risk requiring failure injection rather than a claim that production has already lost reports. Both deliverers accept an empty body even for a 207 partial-status response. Telemetry marks all requested events delivered for an empty body; crash returns no failures, causing its coordinator to mark all requested reports uploaded. The crash decoder also ignores its decoded deliveredIDs and infers success from absence in failedIDs.

1. Confirm and document whether empty 200/202 means an acknowledged atomic batch. Do not infer that an empty 207 acknowledges every member. The current server emits explicit acknowledgement sets; preserve that contract.
2. Validate response IDs against the requested IDs: reject unknown IDs and contradictory delivered/failed membership; classify every requested ID as explicitly acknowledged success, explicitly failed, or unacknowledged.
3. Keep unacknowledged items queued with a bounded retry/reconciliation outcome; never infer delivered solely because the server omitted an ID from failedIDs.
4. Preserve the existing outbox/staging stores and per-item delivery semantics. Update the crash delivery result to carry positive acknowledgements if needed rather than redesigning telemetry infrastructure.
5. Make delivery telemetry report actual acknowledged successes/failures/unacknowledged items; retain cooldown information as in 1.6.

Closure checks: valid whole-batch success, valid 207 partial response, empty 207, malformed JSON, missing requested IDs, unknown IDs, overlapping success/failure sets, duplicate IDs and a lost response. No unacknowledged report/event is removed.

## 2. Preserve error meaning end to end

### 2.1 Agree a compact status/outcome matrix and keep the existing envelope

Use the existing server `APIErrorResponseEnvelope`; do not add a parallel error framework. Required distinctions:

| Trigger | Meaning and UI behavior | Recovery/retry rule |
|---|---|---|
| Local request validation / 400 / 422 | Invalid field or request, with field details | Preserve user input; fix relevant input. |
| Public login/verification 401 | Credential or verification rejection for that operation | No app-session recovery; verification code error only when its domain code says so. |
| Current-session protected 401 | Access credential rejected | One session-owner recovery attempt, subject to session generation and replay policy. |
| 403 | Authenticated caller lacks permission / explicit product policy denial | No refresh or logout; permission-specific feedback. |
| 404 | Target unavailable under that endpoint’s disclosure policy | Missing/unavailable state; no suggestion to edit arbitrary input. |
| 409 | Specific conflict such as username already taken or draft already completed | Domain-specific resolution/recovery; do not label every conflict username taken. |
| 410 | Resource lifecycle ended: expired draft or expired code | Draft expiry restarts signup; code expiry requests a new code. The endpoint/domain code must distinguish them. |
| 429 | Throttled | Keep input/credentials; honor server retry time. Distinguish provider cooldown from exhausted OTP attempts. |
| 408, network timeout, 5xx | Temporary or ambiguous failure | Bounded endpoint-safe retry or user retry. Preserve credentials and mutation ambiguity. |
| Successful status with invalid payload | Contract/decoding failure | No fabricated success or invalid-credential claim; diagnostic plus safe user message. |
| Cancellation/stale session | Operation cancelled/discarded | No offline prompt, no recovery, no unsafe automatic replay. |

### 2.2 Fix the server mapper’s semantic gaps

Primary blocks:

- [S/Core/Errors/ErrorMapper.swift:33–40, 69–79, 91–101](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Core/Errors/ErrorMapper.swift#L33).
- `S/Core/Errors/AppError.swift` **4–13**, **38–53**, **82–92**, **112–137**, **240–274**.
- `S/Middleware/ErrorMiddleware.swift` **64–73**.

1. Add explicit lifecycle-expired/gone and unprocessable-validation treatment. Currently 410/422 fall through `classify` to internalError, which defaults to system/critical/retryable=true despite their actual HTTP status remaining 410/422.
2. Stop assigning UNKNOWN to every Abort except 400. HTTP status can supply fallback semantics, but product decisions require stable domain codes. Use existing appropriate catalog codes, and add narrowly scoped conflict/lifecycle/throttle codes only where no equivalent exists.
3. Preserve `validationErrors` and safe domain code/category through existing envelope generation. Add a retry time only if a header is insufficient for the declared consumers; do not proliferate envelopes.
4. Preserve allowed `AbortError` response headers such as Retry-After through error mapping/middleware. Current conversion drops the original Abort and `ErrorMiddleware` builds a fresh response with only correlation headers. Do not blindly copy unsafe headers; carry the contract-relevant ones explicitly.
5. Keep server safety/disclosure policy: e.g. a permission-hidden target may deliberately return unavailable rather than disclose existence. The client must follow the endpoint’s semantic result, not force 403 everywhere.

Closure checks: server envelope tests cover 400/401/403/404/409/410/422/429/503 and assert classification, code, category, retryability, field details and correlation. 410/422 must not become retryable critical internal errors. Header preservation is tested independently.

### 2.3 Reconcile the two real throttle response shapes

Blocks:

- `S/Core/Security/RateLimitResponseComposer.swift` **12–20**, **44–69**, **151–167**.
- `S/Middleware/AuthRateLimitMiddleware.swift` **277–293**.
- `S/Middleware/GlobalRateLimitMiddleware.swift` **172–193** including payload/return.
- `S/Modules/Auth/Services/VerificationService.swift` **75**, **231**, **322**, **347–351**, **451**, **476** are actual cooldown/attempt/lifecycle throw sites.

1. Preserve the composer’s existing Retry-After headers. Correct `RetryWindow.from` if adopting an injectable clock: calculate from the supplied request/policy instant, round positive fractional remaining time up, and avoid promising retry before reset.
2. Make auth/global limiter responses use the existing error envelope or explicitly support their legacy `{error: string}` shape in the decoder during migration. Today limiter middleware returns a response directly, so `ErrorMiddleware` does not reshape it.
3. At verification cooldown throw sites, attach the actual resend/attempt reset time where known. Do not invent a retry deadline for permanently exhausted code attempts; represent request-new-code separately from wait-until-resend.
4. Distinguish expired draft from expired verification challenge at the 410 sites. A message search for “expired” is not sufficient to choose restart-signup versus request-new-code.
5. Keep limiter algorithm/Redis work closed. This category changes response semantics, not bucket implementations.

Closure checks: one API integration fixture each for global limiter, auth limiter, verification resend cooldown, maximum attempts, expired code and expired draft; client gets the correct action/deadline from each actual response shape.

### 2.4 Decode the existing envelope instead of extracting only its reason

Blocks:

- `I/Infrastructure/Networking/Auth/VaporAPIClient+PrivatePipeline.swift` **4–7**, **149–195**, **197–236**.
- The duplicated profile decoder **154–164** is removed by 1.2.
- `I/Infrastructure/Networking/Core/APIClientError.swift` **3–24**.
- `I/PlatformCore/Errors/AppError.swift` **3–20**, **24–42**, **51–81**, **88–99**.

1. Decode optional `errorCode`, `errorCategory`, `retryable`, `validationErrors`, `requestId`, and `traceId` from the server envelope alongside `reason`. The current tiny `ServerErrorDTO` ignores all those existing fields.
2. Retain HTTP status and Retry-After even when body is absent/malformed. Support both delta-seconds and HTTP-date form, clamp/validate malformed or past values, and use a clock for deterministic date tests.
3. Add the semantic cases/associated data needed by the matrix to `APIClientError` and its AppError conversion: forbidden, unavailable/not found, conflict, gone/lifecycle, throttled with deadline, contract mismatch, cancellation handling. Local invalidInput remains valid for actual local validation.
4. Carry typed field errors, lifecycle reason, retry deadline and safe correlation in the existing AppError representation. Choose typed fields versus documented metadata deliberately, and update Codable fixtures where shape changes. Preserve an unknown raw server code for diagnostics without failing to decode the whole error.
5. Make HTTP status/auth request context authoritative for session recovery. Never let an arbitrary body claiming authSessionExpired force logout on a public request, or a body claiming retryable=true authorize replay of a non-idempotent write.
6. Keep existing structured/legacy reason extraction as a compatibility fallback after typed decoding; eliminate per-field hard-coded inference in **209–219** once real validationErrors are available. That inference turns a field’s presence into a guessed policy error rather than preserving its actual failure.
7. Preserve cancellation before the pipeline’s generic catch. For URLError, distinguish cancellation from offline/timeout. For raw EncodingError/DecodingError at **AppError.swift:96–97**, stop claiming every coding error is a persistence write failure: require boundary/context-specific wrapping, or use a neutral contract error fallback. Actual persistence encoders should continue to produce persistence errors through their store boundary.
8. Decide whether `.server` remains a generic fallback for unexpected status. If retained, keep status metadata and truthful retryability; redirects/unexpected 3xx must not be described as a transient 5xx outage.

Closure checks: full envelope, legacy reason-only, legacy error-string, empty body, malformed JSON and unknown server code all produce safe truthful errors; server/request correlation survives; no tokens/bodies are added to metadata; cancellation is not offline; serialization mismatch is not persistence failure by default.

### 2.5 Update every nonempty error consumer; remove fact-inventing message heuristics

The following is the complete APIClientError case-switch/normalization consumer set found by source search, plus profile’s AppError projection. Adding enum cases must compile these switches and preserve endpoint-specific UX.

| Consumer blocks | Exact change instruction | Closure scenario |
|---|---|---|
| `I/Infrastructure/Networking/Core/APIErrorMapper.swift` **15–32, 36–69** | Prefer the central AppError classifier rather than converting raw URLError to generic unknown. Add user copy for forbidden, throttled, unavailable, conflict/lifecycle and contract mismatch; preserve useful safe server detail. | Offline remains offline; 403 does not say session expired; 429 includes wait guidance. |
| `I/Features/Profiles/Core/ProfileOwnerError.swift` **13–25, 29–39, 44–64** | Do not merge authorization with authentication at **58–59**. Preserve forbidden/unavailable/throttle/contract states and original retryability. `serverError` currently claims non-retryable in its comment yet returns true at **47**; unknown/decode failures are also blanket retryable. | 404 has unavailable UI; 403 permission UI; decode mismatch is not endless retry; 503 may retry. |
| `I/Features/Authentication/Login/LoginPresenter.swift` **289–318** | Extend AppError/APIClientError branches; credential rejection is local login feedback, forbidden policy is not bad password, throttle retains input and cooldown, contract mismatch remains distinct. | Login 403/429/503 each gets a different appropriate action, no session clearing. |
| `I/Features/Authentication/Shared/AuthInputPolicy.swift` **94–167, 186–197** | Classify verification failure using domain code and operation. Remove broad message matching once codes exist. In particular 401 and 403 are currently combined at **160–161** and any reason containing expired is treated as expired code. | Expired draft, expired code, forbidden verification, wrong code, resend cooldown and exhausted attempts remain distinct. |
| `I/Features/Authentication/Signup/SignupPresenter/SignupPresenter.swift` **569–606, 609–663** | Preserve sanitizer but replace contextual factual guesses with typed errors. **623–661** currently maps generic failure copy to “email belongs to an account,” “username taken,” “display name unavailable,” or invalid/expired code based only on screen. A service failure must not invent those domain facts. | Same generic 500 on each step reports temporary inability, without falsely claiming duplicate identity or invalid input. |
| `I/Features/Authentication/Signup/SignupPresenter/SignupUsernamePresenterLogic.swift` **114–148, 153–185** | Consume a specific username-unavailable code, not generic 409 or generic error text. Preserve current stale-input guards at **111–112**. Remove generic-conflict helper **164–185** after typed migration; all 409 is also too broad because lifecycle conflicts can occur. | Draft-not-ready/completed, username-taken, unavailable service and throttle cannot all become taken username. |
| `I/Features/Authentication/Signup/SignupPresenter/SignupIdentifierPresenterLogic.swift` **187–228** | Replace `looksLikeGenericSignupConflictReason` and duplicate-account inference from generic reasons with stable duplicate-identifier code + method context. | Expired draft/service outage does not claim email or phone already registered. |
| `I/Features/Authentication/Signup/SignupPresenter/SignupPasswordPresenterLogic.swift` **96–119** | Extend the exhaustive API error switch; use central mapping for system/transient/permission/lifecycle errors and reserve inline password guidance for actual policy validation. | 410 asks to restart the expired draft, 429 asks to wait, 503 does not ask to change the password. |
| `I/Features/Authentication/Signup/SignupPresenter/SignupVerificationPresenterLogic.swift` **31–45** | Replace unconditional unauthorized→incorrect-code mapping with typed verification code/domain mapping. Preserve safe incorrect-code wording only for actual wrong-code outcome. | Unauthorized endpoint request/invalid draft does not masquerade as a mistyped OTP. |

Local validation APIClientError throw sites in the endpoint extensions and signup interactors are not all defects: retain invalidInput for actual empty/invalid locally checked values. They inherit the new central conversion; do not rewrite them merely for uniformity.

### 2.6 Keep catalog/type maintenance proportional

Blocks: `observability/catalog/telemetry-catalog.schema.json` **151–181**; client `I/PlatformCore/Errors/AppError.swift` **3–20**; server `S/Core/Errors/AppError.swift` **38–53**; `S/Modules/SharedDomain/Errors/SharedErrorCodes.swift` **3–28**.

1. Reuse catalog entries only when their meaning matches. Existing AUTH_DENIED/AUTH_POLICY_BLOCKED are catalog strings but not currently enum cases; define their actual semantics before adding cases rather than using MODERATION_BLOCKED for every 403.
2. Add only the codes needed by the active matrix, in the existing canonical schema and handwritten enum sets. Run the existing generator; do not edit generated catalogs by hand or add a second catalog.
3. Audit `SharedErrorCodes` extension: it supplies independent retryability/user-visible guesses from code alone, whereas concrete AppError also carries those fields. Search finds no production callers of these extension properties. Document/remove it as unused or make a single deliberate default source; do not accidentally use code-only defaults to override a concrete throttle/permission result.
4. Extend the existing parity tests for added codes and envelope fixtures. Passing catalog presence is not a substitute for the status/UI behavior tests above.

## Delivery sequence and proof

1. Agree the compact outcome matrix and envelope compatibility; add focused fixtures for actual server shapes.
2. Implement server classification/headers/domain codes and client error model/decoder together. Update all exhaustive consumer switches in the same compiling change.
3. Extend shared builder/executor for bodyless requests and auth policy; move profile onto it.
4. Connect typed session recovery/generation from Categories 3–4 and explicit logout outcome from Category 5. Keep refresh/logout nonrecursive.
5. Consolidate logical telemetry and retry accounting; test duplicate-event/cancellation paths.
6. Run the representative real endpoint tests: public login, signup verify/resend, username conflict, authorized device-token write, owner-profile GET, refresh and logout. A matrix test at the shared mapper covers status combinations; endpoint tests prove actual wiring and operation-specific semantics.
7. Verify the complete 17-helper-call census and nine direct transport implementations against the chosen policies; no endpoint-specific parallel mapper remains for app API GET/JSON.

No runtime behavior or test pass is claimed here. This is a source-grounded edit plan, covering all currently found nonempty HTTP entry points, shared-helper call sites, APIClientError switch consumers, server mapper/envelope/throttle shapers and their immediate presenters. It cannot establish exhaustive dynamic call-graph or production-provider behavior without executing the planned checks.


## 3. Give recovery one authoritative decision-maker

Scope: this section concerns active code, not the empty AuthStateMachine/RouteGuard files. All line numbers refer to commit `4a569604a60fb397b98628df491a559f1354fd07`. Fix these inside existing auth D8–D10/D15 and profile integration work. The existing single-flight refresh is useful and should remain.

### 3.1 Replace the ambiguous refresh result before changing its callers

**Edit blocks:** [TokenRefreshService.swift L17–20, L41–119](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift#L17); [SessionManaging.swift L65–126 and L129–132](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Session/Protocols/SessionManaging.swift#L65).

Confirmed: the public result is Boolean; missing credentials, 200 decode failure, all HTTP 4xx, and exhausted transient retries all become false. The root callback signs out for every false. The internal three-case result is lost before callers can act.

1. Define one application recovery outcome distinguishing refreshed credentials, terminal credential rejection, recoverable network/service/throttle failure, cancelled/superseded operation, and malformed/incompatible response. Preserve a reason and retry timing where appropriate.
2. Give the existing session owner the terminal/recoverable transition decision. Keep networking responsible for reporting response facts and requesting recovery; keep views/coordinator from deleting credentials themselves.
3. Classify 401/explicit revocation as terminal only under the refresh endpoint's agreed contract. Treat 408/429 and ordinary network/5xx as recoverable; preserve Retry-After. Treat malformed success as a protocol failure with an explicit recovery action rather than proof of revocation.
4. Keep refresh outside recursive authenticated-request recovery. Share transport mechanics as covered by categories 1–2, while refresh cannot try to refresh itself.
5. Reconcile blind retry with category 7's lost-response protocol. A network error after a committed rotation may mean the old token was spent. Do not promise that retrying it is safe merely because the network error is transient.
6. Retain coalescing, but bind its task to one credential/session generation. A new account must not await an old account's task as its own recovery.

**Verify:** one refresh for concurrent callers; typed outcome equality for all waiters; 429/offline preserve credentials; revoked credentials terminate; malformed success does not silently erase refresh credentials; lost response follows the server's explicitly tested recovery protocol.

### 3.2 Update every active recovery caller together

| Exact block | Current problem | Required change |
|---|---|---|
| `Application/AppRoot/AppRootState.swift` **100–117** | `false` always calls forceSignOutAfterAuthFailure | Forward the typed outcome to the one session owner. Only terminal outcomes for the captured generation may clear credentials. |
| `Application/Session/Services/SessionBootstrapService.swift` **36–52** | Missing access credential clears everything, including a potentially valid refresh credential; authenticated branch contains a redundant expiry-clear check | Read one coherent credential state first. Recover refresh-only state; distinguish missing from inaccessible/corrupt storage. Route terminal transitions through the owner. |
| Same file **55–65** | Missing snapshot calls refresh with no identity; refresh cannot adopt a 200 when no current user/fallback exists | Recover authoritative user/session identity from the server response or a separately authenticated identity read. Do not infer verified identity from an unvalidated JWT payload. |
| Same file **68–92** | Expired snapshot clears both tokens after any false refresh; unexpired snapshot is adopted without server revalidation | Preserve credentials on temporary failure and expose pending/recoverable state. Decide/document whether an unexpired local snapshot is provisional until revalidation; do not label a local expiry check as server validation. |
| Same file **95–118** | Initial publisher nil can clear the persisted snapshot before bootstrap reads it | Suppress pre-bootstrap snapshot writes, or start observation after initial restoration. Persist subsequent committed transitions only. Add a cold-start test that delivers the publisher's initial nil before the version-gate await completes. |
| `Application/Lifecycle/AppLifecycleManager.swift` **37–48, 51–90** | Long-background/bootstrap and short-background refresh have separate decision branches; expired-session false destroys credentials, near-expiry result is ignored | Retain one lifecycle entry point, delegate recovery to the owner, and consume typed outcomes identically in both branches. Keep launch/foreground overlap protection and add in-flight/idempotent launch behavior if a repeated root task can re-enter. |
| `Application/Navigation/Services/AppCoordinator.swift` **93–117** | Routing calls a destructive expiry-clear operation | Consume authenticated/recovering/terminal state. Preserve current protections against resetting unauthenticated signup and redundant same-user root routing. Routing must not delete refresh credentials. |
| `Application/Session/Services/SessionManager.swift` **107–129, 229–275** | Expired access snapshot is treated as an invalid refresh credential; terminal failure API accepts arbitrary reasons | Reject invalid adoption without deleting unrelated currently valid credentials. Separate access expiry from terminal sign-out. Require expected generation when applying terminal asynchronous failure. |
| `Application/Lifecycle/TokenRefreshService.swift` **122–144** | Only scheduled timer is cancelled after session change; within-buffer expiry gets no schedule | Cancel/supersede network recovery as well as timer; schedule immediate/coalesced recovery when already within refresh window. Do not repeatedly start immediate refresh on each publication. |
| `Muses3App.swift` **59–80, 93–108** | Composition constructs bootstrap/pending logout outside root while root constructs refresh | Wire the one recovery/logout owner into all these existing services. Retain a single VaporAPIClient; do not create a second root graph. |

The bootstrap snapshot race is a concrete ordering risk evident in the subscription, not a reproduced runtime failure in this audit. Use a controlled scheduler to establish it before changing its observation lifecycle. The long-background branch itself does not unconditionally delete valid credentials; its delegated bootstrap behavior is the issue.

**End-to-end verification matrix:** cold start with valid bundle/snapshot; expired access plus valid refresh; missing snapshot plus valid refresh; refresh-only credentials; inaccessible Keychain while locked; revoked family; offline cold start; short and long foreground; simultaneous request recovery and foreground; late failure after user changes; initial nil publisher before restore. Assert retained/deleted credentials, published state, navigation, and exactly one terminal telemetry event.

## 4. Protect credential adoption, persistence and late operations

### 4.1 Make credential storage report its actual guarantees

**Edit blocks:** [AuthTokenStore.swift L33–36, L55–97, L111–149, L155–177, L182–217, L220–266](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/AuthTokenStore.swift#L33).

Confirmed: access, refresh and pending-revocation writes delete before adding, ignore OSStatus, and use separate items. Read failures collapse into nil; delete failures are ignored. Comments overstate atomicity and backup protection; query dictionaries set no explicit accessibility policy.

1. Introduce an injectable Keychain adapter around these existing calls so meaningful storage failures can be exercised. Keep Security implementation in Infrastructure.
2. Distinguish absent item from unavailable/locked storage, corrupt value, and other OS failure. Bootstrap must not wipe recoverable credentials because the device temporarily cannot read Keychain.
3. Persist a versioned credential bundle containing user, stable server session, access/refresh tokens and trusted lifetimes in one item. Update an existing item rather than deleting the last good item before a replacement write. Add migration from current legacy items, without silently deleting them until replacement succeeds.
4. Choose explicit device/accessibility/backup behavior appropriate to the app and document it accurately. Keychain placement alone does not prove an item never migrates through backups.
5. Return failures for saves and removals. Treat local session publication and storage failure explicitly, including logout deletion failure; never claim secure credentials are erased when removal failed.
6. Keep pending revocation records separate from the active bundle so logout cleanup cannot remove undelivered revocation intent. Give that queue independent update/remove semantics, covered in category 5.

**Verify:** add/update/delete failure injection for every current Keychain operation; old valid bundle survives failed replacement; locked-storage read preserves state; legacy migration survives termination between steps; corrupt bundle does not become an authenticated user; logging never prints token material.

### 4.2 Centralize all five credential-adoption paths

**Owner block:** [SessionManager.swift L103–198](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Session/Services/SessionManager.swift#L103). **Protocol block:** `SessionManaging.swift` **76–105**. **Model:** `Application/Session/Models/AuthSession.swift` **12–25**.

1. Change the owner contract to accept the validated complete bundle and report whether adoption succeeded. Validate nonempty credentials, correct identity and coherent trusted expiry before writing.
2. Publish authenticated state only after the bundle write succeeds. Empty/expired incoming data must return failure to the caller instead of silently returning or clearing a different existing session. A new login's absent refresh token must not preserve an earlier account's refresh token: all three login/verification callers only conditionally overwrite it, and startSession writes access alone. Reject an incomplete current-contract bundle or explicitly clear unsupported old fields as part of a coherent legacy adoption.
3. Remove the unversioned **182–198** 24-hour fallback, or isolate a genuinely supported old-server mode behind explicit compatibility policy. The current server already supplies JWT expiry; missing fields are not permission to invent a day of authenticated state.
4. Preserve stable server session identity separately from the local async-operation generation. **168–173** currently creates a new random runtime session identifier on every start, including refresh; that must not masquerade as the server's revocable session.
5. Update session telemetry **132–154** so login/bootstrap/adoption do not all emit refreshStarted/refreshSucceeded; record a committed transition with its actual cause, and avoid duplicate logout/forced-signout terminal events **205–275**.

| Every active adoption caller | Blocks to change | Detailed caller adjustment |
|---|---|---|
| LoginInteractor | `Features/Authentication/Login/LoginInteractor.swift` **68–108, 116–127** | Validate complete authenticated response; use one adoption call; report persistence failure before emitting login success. Retain verification-required path without adopting credentials. |
| EmailVerificationInteractor | `Features/Authentication/EmailVerification/EmailVerificationInteractor.swift` **65–123** | Replace fallback-expiry and separate refresh write with bundle adoption; only call verificationSucceeded/loginSucceeded after committed adoption. Validate returned identity is the intended verified account or explicitly authorized account transition. |
| PhoneVerificationInteractor | `Features/Authentication/PhoneVerification/PhoneVerificationInteractor.swift` **100–158** | Apply exactly the same bundle/failure/identity rule; move both analytics and presenter success after committed adoption. |
| SignupAssembly completion | `Application/DependencyInjection/Assembly/Auth/SignupAssembly.swift` **45–52**; `Features/Authentication/Signup/SignupPresenter/SignupPresenter.swift` **97–98**; `SignupProfilePhotoAndGuidelinesPresenterLogic.swift` **132–148** | Replace a nonthrowing completion callback that cannot acknowledge failed persistence; await/observe adoption result before resetting flow at line140 or reporting session success. Preserve refresh expiry currently discarded by `_`; do not treat completed-account/session-storage failure as a reason to create a second account. Follow category 7 recovery. |
| TokenRefreshService | **104–114** | Validate complete response, captured original identity/session, then adopt once. Remove direct access save, direct refresh save and second access save through startSession. |
| Bootstrap restoration | `SessionBootstrapService.swift` **68–92, 109–123** | Restore through the same validation contract, using secure bundle as identity authority; retain UserDefaults as optional disposable UI metadata if needed. Do not rewrite/publish a bundle based solely on an unrelated stored snapshot. |

**Wire contracts:** iOS `Infrastructure/Networking/Auth/DTOs/AuthDTO.swift` **36–69**, `RefreshSessionResponseDTO.swift` **3–9**; server `Modules/Auth/DTOs/LoginResponseDTO.swift` **19–39, 63–84** and `SessionManagementDTOs.swift` **44–63**. Refresh currently lacks user ID and stable session ID. Add authoritative identity/session fields consistently to actual issuer responses and decoding fixtures; do not simply trust local fallback identity.

### 4.3 Fence all asynchronous session-changing work

**Edit blocks:** `SessionManager.swift` **38–39, 107–175, 205–226, 258–275**; `TokenRefreshService.swift` **17–20, 48–70, 82–114, 122–144**; all adoption caller blocks above; `AppRootState.swift` **109–116**; `SessionBootstrapService.swift` **36–92**.

1. Give the current account/session attempt an opaque monotonically changing local generation. Advance it on explicit logout, account replacement, and terminal teardown; distinguish an allowed new login attempt from old work that merely finishes late.
2. Capture identity, session ID, refresh credential revision and generation before the first network await. On resumption, compare the captured context before applying credentials or clearing anything.
3. Never obtain the target user by reading whatever currentSession happens to be after a request. **TokenRefreshService 109–113** can pair user A's response with user B's current identity after an account switch. Discard superseded results instead.
4. Cancel in-flight requests/backoff/timers on generation invalidation. Treat cancellation as cancellation, not a transport retry. **61–71** currently ignores sleep cancellation; **97–99** maps any thrown request error into transient.
5. Keep cancellation as an optimization and the generation check as the correctness barrier. Servers may still commit after local cancellation.
6. Guard terminal failure too: a late 401 from A cannot clear B. Guard login/verification/signup responses as well as refresh, so navigating away/logout cannot be undone by an older response.
7. Preserve coalescing only for the matching generation/revision. A late task's cleanup must not clear a newer task slot.

**Verify with held responses:** A refresh→logout→release response; A refresh→B login→release response; A recovery failure→B login; verification/login/signup response after cancellation; logout during backoff; generation change while storage is unavailable. Assert no stale writes, no stale forced logout, no duplicate refresh, and no credential/account mismatch.

### 4.4 Scope local retained state without inventing a new cache project

Current `SessionManager.swift` **205–226** has no scoped data invalidation hook. `ClientLocalPersistenceStores.swift` **179–198** keys snapshots only by featureKey; retry operations **219–234** have no visible owner filter. `PlatformCore/Storage/OfflineQueue.swift` **10–34** carries no user/session owner; `OfflineQueueCoordinator.swift` **26–57** replays without checking one.

The generic replay coordinator has **no production constructor/call site** in this snapshot, so this is a pre-activation condition, not a demonstrated cross-account replay. The snapshot store is actively supplied to diagnostics in `ObservabilityCenter.swift` **48–52**, which does not prove private profile data is currently cached there.

1. Register explicit session-scoped memory-state invalidation with the session owner, including profile presenters/loaded snapshots when retained beyond their view lifetime.
2. Before user-owned snapshots or queued business writes activate, add explicit account/session scope to records and lookup/replay operations. Do not replay A's work with B's bearer token.
3. Define logout/account-switch retention per data class. Purge private UI projections and cancel old work; keep bounded audit/telemetry and undelivered revocation intent according to their own policy rather than deleting everything indiscriminately.
4. Verify A→logout→B cannot read or replay A's private state when each relevant feature activates. Keep this acceptance criterion within existing cache/offline/profile phases.

## 5. Make local logout and server revocation agree

### 5.1 Repair the server session/family identity before promising per-device logout

Confirmed source inconsistencies:

| Block | What actually happens | Required bounded repair |
|---|---|---|
| `SessionSecurityService.swift` **86–111** | Initial Session ID and new refresh family are issued without a persistent association | Associate every family with its stable owning Session at issuance. Category 7 owns transaction atomicity. |
| `Modules/Auth/Models/RefreshTokenFamily.swift` **14–21, 58–79**; `Migrations/CreateRefreshTokenFamily.swift` **7–18**; `RefreshTokenFamilyStore.swift` **12–40** | Family stores user and lineage but no Session ID | Add an additive association migration and update model/issuance/store-return contract. Do not rewrite an already shipped create migration. |
| `SessionSecurityService.swift` **294–324** and **553–604** | Refreshed JWT sid becomes the new token-record ID, and activity upsert creates another Session for that ID | Keep stable Session ID across rotations; update activity on that session. Token record ID remains token history, not a new device session. Preserve original session-created-at for absolute lifetime. |
| Same file **496–550** | Refresh lifetime validation accepts any policy-compliant active Session belonging to the user | Validate the specific Session owning this family, with matching user, expiry, revoked state and absolute lifetime. Another device cannot sustain a revoked device's refresh. |
| Same file **327–361** | logoutCurrentSession revokes one Session, then all user refresh families | Revoke only current session's family for ordinary logout; retain explicit logout-all separately. If product intends global logout, rename/describe that behavior; current per-session naming and implementation disagree. |
| Same file **146–186, 204–249, 252–275** | revokeSession/revokeOthers/revokeAll update Session rows without matching family revocation | Apply matching scope to both session and refresh authority in a transaction; keep already-revoked idempotency. |
| `RefreshTokenFamilyStore.swift` **139–158** | Existing helper is explicitly user-wide | Keep it for revoke-all/security actions; add/use narrow session/family revocation for ordinary logout/revoke-one/revoke-others. |
| `AuthController.swift` **242–250, 260–310** | Controller supplies identity and audit success according to current helpers | Retain authenticated actor ownership, pass stable server sid, and report committed results/scopes. Audit failures after a committed revocation must not imply revocation was rolled back. |

**Migration sequence:** add nullable association; deploy new writes that always set it; backfill only associations provable from actual persisted history; expire/revoke or force a deliberate one-time reauthentication for unresolvable legacy families rather than arbitrarily pairing by user; then enforce non-null/index/foreign-key constraints. Review deletion semantics and ensure refresh/logout races lock the same session/family authority. This is a necessary identity repair, not a replacement auth platform.

**Middleware companion fix:** [JWTMiddleware.swift L164–178](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Middleware/JWTMiddleware.swift#L164) uses try? Session.find, accepts absent/read-error state, and only checks revokedAt. Distinguish lookup error from absent session; enforce Session user == claims.sub and the relevant lifetime/revocation contract. If lookup is temporarily unavailable, return a recoverable service failure rather than treating the credential as revoked. Preserve public-route anonymous pass-through, but never hydrate an authenticated actor for an unknown/revoked sid. `Bootstrap/configure.swift` **34** already installs this middleware; `AuthGuardMiddleware.swift` **25–48** consumes its decision. Test the composed chain, not just bare routes.

**Verify:** two devices on same account; refresh retains same sid; per-device logout leaves other device refreshing; revoke-one/others/all affects precisely matching families; logout vs refresh on independent DB connections; lifetime cannot reset through rotation; absent/wrong-owner/revoked/expired sid fails protection; DB outage yields declared recoverable behavior. Existing suites to extend include `SessionLogoutJWTCoverageTests`, `LogoutRefreshFamilyCoverageTests`, `SessionRevokeOthersJWTCoverageTests`, `AuthControllerRouteProtectionTests` and JWT middleware tests.

### 5.2 Share one client explicit-logout operation

**Edit blocks:** [SidebarPresenter.swift L38–71](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Sidebar/SidebarPresenter.swift#L38); `Features/Settings/SettingsInteractor.swift` **44–46**; `SettingsPresenter.swift` **55–68**; `SessionManager.swift` **205–226**; `Muses3App.swift` **68–79**.

1. Move logout orchestration out of the sidebar into one shared application operation. Sidebar keeps confirmation UI; Settings invokes the same operation when it activates. Do not make Settings create an alternative revocation policy.
2. Capture immutable user/session/revocation data before erasing credentials; persist the pending revocation intent **before** the first network attempt/local irreversible credential removal. Current sidebar writes pending intent only inside catch, leaving a termination window where local logout succeeds and intent is lost.
3. Invalidate generation/cancel old work immediately, purge session-scoped private memory, and clear active credentials with observable failure handling. Keep local navigation responsive without pretending failed Keychain deletion succeeded.
4. Send the scoped revocation request, remove only that completed intent, and leave it queued on recoverable delivery failure. Late completion of A's logout must never mutate B's live credentials or delete B's pending record.

### 5.3 Make offline revocation durable and truthful

**Edit blocks:** `AuthTokenStore.swift` **220–266**; [PendingLogoutService.swift L37–55](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Session/Services/PendingLogoutService.swift#L37); [VaporAPIClient+Logout.swift L17–44](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BLogout.swift#L17); `Infrastructure/Networking/Core/APIClient.swift` **205–216**; server `SessionManagementDTOs.swift` **66–69** and `AuthController.swift` **38–43, 242–250**.

1. Replace the single replaceable pending bearer slot with a small bounded durable collection keyed by immutable revocation ID/session scope. Current save deletes any earlier token, and drain unconditionally clears the shared slot after await; rapid A/B logouts can overwrite or erase each other's intent.
2. Define a server-authorized revocation proof usable after an access JWT expires, limited to revoking the issuing session/family. An opaque revocation capability or a carefully scoped refresh-proof revocation operation can satisfy this; possession must not grant new access or affect other sessions. Never silently refresh the logged-out session merely to revoke it.
3. Do not treat any HTTP 401 as proof the refresh family is revoked. Current **40–43** assumes this, although access-JWT expiry can reject the request before logout runs. Require an explicit terminal revocation result or cryptographically/DB-verifiable already-revoked state.
4. Decode and validate the scoped response; distinguish acknowledged, already-revoked, retry-later and invalid/unrecoverable intent. Remove a record by its identity only after verified terminal handling. Preserve 429 cooldown and bounded backoff; do not retry permanent invalid intents forever.
5. Keep logout exempt from automatic auth recovery; use the captured revocation proof, not whichever active token a later login puts in Keychain. Add common correlation/error mechanics without changing that policy.
6. Correct comments in all three files: backup guarantees, 401 semantics, and scope must reflect tested behavior.

**Verify with termination/reordering:** kill after intent persistence; kill after local erase; kill after server commit before acknowledgement; A logout request delayed while B logs out; drain A while B adds intent; expired access token with still-live refresh family; permanently invalid proof; 429/offline; repeated identical revoke; application relaunch. Assert each intended family is eventually revoked, unrelated devices survive, active credentials are never revived, and only the acknowledged queue entry is removed.

### Scope and proof limits

This plan covers all active source call sites found for startSession, saveRefreshToken, endSession, clearAll, clearExpiredSessionIfNeeded, forceSignOutAfterAuthFailure, attemptRefresh and logout, plus their actual server endpoints. It does not claim that all races have been reproduced. Empty AuthStateMachine/RouteGuard files are excluded; no plan step requires implementing them. Queue/private-cache expansion remains a pre-activation acceptance rule where there is no current product caller. All proposals are prose instructions; no production code or tests were changed or executed for this plan.

### Final gap check: login lookup failures already propagate ordinary outages

**Checked against the pinned Git object, not just the extracted working file:** `Modules/Auth/Services/LoginService.swift` **369–409** catches errors in all three username/email/phone helpers but rethrows unless `isSchemaCompatibilityError` accepts the error. Therefore an ordinary connection timeout/pool outage is **not** currently converted into invalid credentials by these helpers. `AuthService.swift` **27–36** delegates to LoginService; its telemetry wrapper **211–225** also rethrows the original error. Its unused-looking signup availability helpers **229–254** query directly and likewise propagate errors. Do not add a false-positive “all DB failures are swallowed” repair.

One bounded hardening opportunity remains at `LoginService.swift` **415–421**: legacy-schema classification uses substrings of an arbitrary error description. If compatibility must remain supported, match explicit driver error kinds/codes plus the particular legacy columns actually allowed to be absent, rather than any descriptive string containing “column” and “undefined/no such/does not exist.” Otherwise remove the runtime compatibility fallback after the migration compatibility window closes. Return a schema/deployment service failure if required identity columns are absent, rather than silently treating that deployment fault as an unknown account. The current no-user branch **85–87** is 404, while wrong password **97–99** is 401; preserve that product policy only deliberately under category 2, and do not conflate either with database unavailability. Verification: inject genuine missing-column compatibility, required-column deployment error, connection timeout, pool exhaustion and genuine missing account; assert only the explicitly permitted compatibility case falls through and dependency failures remain 5xx/recoverable with no session teardown.


## 6. Enforce signup rules at the server boundary

Scope: the mounted signup routes and their nonempty controller, facade, service, DTO, model, migration and iOS caller paths at commit `4a569604a60fb397b98628df491a559f1354fd07`. These are repairs to current signup/auth work. Empty-file cleanup is excluded. “Confirmed” below describes visible source behavior; concurrency outcomes require the specified DB tests.

### 6.1 First close the missing verification and lifecycle gates

**Confirmed:** username and password writes have no expected-step or identifier-verification check. The later services generally check only expired/completed status. The finalizer requires username/password but does not independently require a verified identifier. Consequently an API client can advance an unverified draft through the continuation endpoints; this is more concrete than merely inconsistent expiry handling.

Change every block in this register. `A/` means `server/Sources/MusesServer/Modules/Auth/Services/`.

| Exact edit block | Current behavior | Required edit |
|---|---|---|
| `A/SignupUsernameService.swift:37–60, 88–101` | Loads UUID-addressed draft, checks two statuses, writes username and `password` step; may extend an already clock-expired draft. | Require draft possession, matching verified method, allowed current step, active status and `expiresAt > now` before availability/reservation work. Do not extend an already expired draft. Save normalized name, reservation and step atomically. |
| `A/SignupPasswordService.swift:34–59` | Same status-only checks; no username/verification/step prerequisite. | Apply the same authorized lifecycle decision, require reserved username and the password transition, and recheck locked draft after expensive hashing before commit. |
| `A/SignupDisplayNameService.swift:35–67` | Requires password but only two statuses and `hasReached`. | Add possession, clock-expiry, verified-method and allowed-transition checks; retain password prerequisite. |
| `A/SignupLocationService.swift:14–50` | Two statuses and `hasReached`; writes permission and location. | Same guard; preserve clearing location when permission is false. |
| `A/SignupRoleService.swift:12–45` | Two statuses and `hasReached`; accepts any sanitized nonempty string. | Same guard, followed by account-type membership validation in 6.4. |
| `A/SignupInterestsService.swift:12–46` | Two statuses and `hasReached`; accepts empty/unknown interests. | Same guard, followed by canonical membership/count validation in 6.4. |
| `A/SignupProfilePhotoService.swift:14–56` | Two statuses and `hasReached`; key-prefix validation. | Same guard and exact issued/completed upload verification from category 8. |
| `A/SignupGuidelinesService.swift:15–44, 87–130` | Transaction, but no wall-clock/cancelled/verified-method check or draft row lock. | Lock draft, verify possession and all finalization prerequisites, then create account once. Revalidate canonical stored data rather than assuming previous client screens ran. |
| `server/Sources/MusesServer/Modules/SharedDomain/Services/MediaService.swift:72–92` | Public presign validates existence and two statuses, not clock expiry/verification/photo step. | Consume the same authorized draft context before issuing a photo grant; category 8 owns upload details. |
| `A/VerificationService.swift:309–343, 440–473` | Verify/resend already check specific status and clock expiry; only check selected channel has a destination. | Keep these good checks, additionally bind possession, `signupMethod` and channel; serialize with draft/back mutations. |
| `A/SignupDraftService.swift:257–281, 317–355` | Back has completed/cancelled/clock checks, but is UUID-only and unprotected against competing continuation writes. | Require possession and serialize on the same draft as continuation, verification and finalization. Keep its stricter lifecycle checks. |

Primary references: [username 37–101](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupUsernameService.swift#L37-L101), [password 34–59](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupPasswordService.swift#L34-L59), [finalization 15–44](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift#L15-L44).

Implementation sequence:

1. Define a small server-owned draft mutation contract beside existing `SignupStep`/`AuthPolicy`: explicit permitted statuses, required method-specific verification flag, allowed current step, hard expiry, and an operation-specific transition. Accept a supplied clock for tests; take one timestamp after acquiring the draft lock for the decision.
2. Load/lock the draft inside the transaction that commits its mutation. A guard run before a later unlocked save is insufficient when another request can move back, finalize or cancel meanwhile. Keep one consistent lock order for draft, reservation and challenge rows.
3. Permit identifier verify/resend only while awaiting verification. Permit post-verification writes only with the selected method's verified flag true and coherent status. Finalization repeats these invariants independently.
4. Stop treating status `expired` as a substitute for clock expiry. A cleanup job need not have run before the API rejects the request. Rejection need not persist an expired marker; if it must, commit an outcome before returning HTTP Gone, as described in 7.2.
5. Apply the helper to every row above. Do not add separate variations of expiry or status policy in each feature service. Preserve operation-specific value validation in each focused service.
6. Add table-driven API/service cases for every operation × status × expiry boundary × method verification × current step. Assert no mutation on rejected requests. Include `expiresAt == now`, cancelled drafts whose step happens to look valid, and “start→username→password→remaining steps without OTP”; the latter must fail at the first forbidden continuation and again at finalization if a corrupt fixture bypasses it.

### 6.2 Authorize draft possession rather than using UUID knowledge

**Confirmed:** `draftToken` is generated/stored/returned, but continuation DTOs carry `draftId` alone and services use `find(draftId)`. Possession of another draft's UUID is not currently checked against a capability. This is a boundary-design gap, not a claim that random UUIDs are easily guessed.

Edit register:

- `A/SignupDraftService.swift:99–128, 174–181`: generate a high-entropy capability, store only its verifier/hash with an explicit expiry, and return the capability once over the existing secure response. Plan an additive migration rather than editing an already-deployed create migration. Existing `Models/SignupDraft.swift:43–47` and `Migrations/CreateSignupDraft.swift:28–29, 53` are the current token storage/unique shape to replace or transition.
- `server/Sources/MusesServer/Modules/Auth/Controllers/AuthController.swift:22–37, 106–227`: keep signup routes public at the app-session level, but require the draft capability for all draft-bound requests. Verify it once into a typed authorized-draft context and pass that context to services. Avoid putting raw capabilities in URLs, telemetry, logs or user-visible errors.
- `A/AuthService.swift:78–208`: retain the facade's focused delegation; carry the authorized context through username, password, display name, back, role, interests, photo, guidelines and location. Verify/resend currently bypass this facade and must enforce the same contract in their controller/service path.
- Server request DTO field blocks: `SignupUsernameCheckRequestDTO.swift:10–18`; `SignupPasswordRequestDTO.swift:7–14`; `SignupDisplayNameRequestDTO.swift:10–18`; `SignupLocationRequestDTO.swift:5–20`; `SignupRoleRequestDTO.swift:5–11`; `SignupInterestsRequestDTO.swift:4–6`; `SignupProfilePhotoRequestDTO.swift:9–24`; `SignupGuidelinesAcceptRequestDTO.swift:5–20`; `SignupBackRequestDTO.swift:5–6`; `SignupVerifyCodeDTO.swift:10–28`; `SignupResendCodeRequestDTO.swift:5–8`. Prefer one header/context contract to duplicating secret fields in all DTOs; whichever wire shape is chosen, update all these consumers coherently.
- `ios-app/Muses3/Features/Authentication/Signup/Core/SignupFlowState.swift:43–49, 128–146` and `SignupPresenter/SignupIdentifierPresenterLogic.swift:165–166`: retain the capability with its draft, clear it on abandonment/replacement, and prevent late responses from attaching a capability to a different draft.
- All client continuation methods under `SignupInteractor/` and all `Infrastructure/Networking/Auth/VaporAPIClient+Signup*.swift` requests must carry the authorized draft context through the common transport. Include back, verification, resend, presign and photo attachment, not just the normal Continue buttons. The root protocol remains slim; do not expose the capability as a global app bearer token.

Close when a request with draft A's UUID and draft B's/missing/expired capability cannot read timers, resend messages, alter a step, presign/attach media or finalize A. Existing verified users and signup drafts need an explicit deployment/restart compatibility decision; never silently accept UUID-only legacy writes indefinitely.

### 6.3 Make step progression and backward edits deterministic

[SignupStep.swift:55–72](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Domain/SignupStep.swift#L55-L72) deliberately allows “reached or passed.” The defect is not that `hasReached` exists: callers then unconditionally overwrite `currentStep` with their immediate next step and can race newer writes.

1. Choose the current simple flow's rule: normal Continue mutates only its expected step; explicit Back first changes the authoritative server step. A repeated submission of the same accepted value may return the already-current state as an idempotent replay. If later-step editing remains allowed, define downstream field invalidation and return the real authoritative next step instead of accidentally rewinding it.
2. Replace the progression decisions at `SignupDisplayNameService.swift:58–72`, `SignupLocationService.swift:29–58`, `SignupRoleService.swift:27–50`, `SignupInterestsService.swift:27–51`, `SignupProfilePhotoService.swift:29–62`, `SignupGuidelinesService.swift:34–35`; add missing decisions at `SignupUsernameService.swift:50–101` and `SignupPasswordService.swift:41–63`.
3. Update `SignupDraftService.swift:283–355`: define precisely which data is invalidated when moving back. In particular, backing from username clears verification at 320–323 although the previous challenge is already verified; decide whether going back genuinely requires a new OTP and create/enable its resend path, or retain verification until the identifier changes. Do not leave a UI expecting a consumed old code to work again.
4. Clear downstream acceptance/derived state when an upstream identity, credential, role or upload changes. The existing back switch clears individual fields but is not a general invariant-restoration rule. Finalization must reject inconsistent downstream state.
5. Add a draft revision or operation identity only where needed to reject stale concurrent requests; compare under the lock. Client request cancellation/debouncing does not cancel a server write already in progress.

Verification: duplicate Continue, Continue vs Back, two username checks arriving out of order, Back vs finalization, and identifier change after verification. Each result must correspond to one committed server step with coherent data.

### 6.4 Validate account types and interests against canonical values

- [SignupRoleService.swift:31–49, 54–71](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupRoleService.swift#L31-L71): normalize only the documented wire format, then require one of `no_role`, `brand`, `designer`, `stylist`, `model`, `illustrator`, `writer`. Reject arbitrary nonempty sanitized values; never reinterpret them as Security/RBAC roles. Encode one canonical account-type value.
- `SignupGuidelinesService.swift:99, 204–220`: remove the permissive fallback that returns arbitrary malformed JSON text as the account type. Decode the accepted storage representation strictly and validate membership again before promotion. Handle historical string/array representation with an explicit compatibility reader and an invalid-data recovery outcome, not silent acceptance.
- `ios-app/Muses3/Features/Authentication/Signup/Core/SignupRoleOption.swift:3–31`, `SignupInteractor/SignupInteractor+Role.swift:7–24, 39–55`, and `Domain/Common/CreatorRole.swift:25–54`: share/test canonical wire values. Keep `no_role` as a legitimate non-creator state; six creator badges and seven signup choices are not automatically contradictory.
- [SignupInterestsService.swift:31–46, 55–79](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupInterestsService.swift#L31-L79): require 1–10 unique canonical taxonomy IDs after deterministic normalization. Reject unknown values and over-limit input; define whether duplicate IDs are rejected or collapse before counting. Do not truncate arbitrary strings into different accepted tags.
- `AuthPolicy.swift:33–52`: put minimum, maximum and canonical taxonomy version/reference in the existing domain policy boundary. `ios-app/Muses3/Domain/Common/FashionTaxonomy.swift:1–30` is currently the client source; pick one versioned data definition or server-owned definition and test the client's offered values against it. Existing stored display strings require a migration/mapping decision before changing wire identifiers.
- `SignupInteractor/SignupInteractor+Interests.swift:7–16`: remove `prefix(10)` silent truncation; validate then send the selected canonical values. `SignupPresenter/SignupInterestsPresenterLogic.swift:5–8, 12–27` retains immediate feedback but is not enforcement.

Close with direct modified-client cases: arbitrary role, role that sanitizes to a different string, empty interests, unknown ID, case/duplicate variants, exactly 1/10 and 11 values. Verify storage and final DTOs preserve the accepted semantics.

### 6.5 Make the reservation actually reserve

[SignupUsernameService.swift:64–101](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupUsernameService.swift#L64-L101) only queries other drafts and saves its own username. The existing unique reservation table is never written by this service. Its conflict query also ignores other drafts' status/clock expiry. A transaction around this read alone would not establish uniqueness across different drafts.

1. Use the existing `UsernameReservation` authority: `Models/UsernameReservation.swift:17–27, 38–49`; `Migrations/CreateUsernameReservation.swift:7–17` already has unique normalized username and one reservation per draft. Keep these constraints. Do not introduce a second reservation system.
2. In the draft mutation transaction, release/replace the draft's previous reservation, expire/reclaim an old conflicting reservation safely, and insert/renew the requested normalized value. Map a database uniqueness race to a stable conflict. Lock order must be consistent across check, back and finalization.
3. Replace the recent-draft query at lines 74–83. A cancelled/completed/clock-expired draft should not reserve a name solely because it was recently touched. Return the actual reservation expiry at lines 95–101; draft hard expiry and reservation expiry are separate facts.
4. Store `usernameNormalized` consistently with username at lines 88–93; currently it is not updated here. Consume/delete the reservation inside successful finalization `SignupGuidelinesService.swift:114–130`. Back's deletion at `SignupDraftService.swift:325–331` must use the same authority.
5. `CreateUser.swift:14–34` already protects unique username. Keep it and translate insert conflicts at finalization into the stable conflict outcome. Email/phone availability reads in `SignupGuidelinesService.swift:61–78` are not backed by unique constraints in current Auth migrations; if identifiers must uniquely identify accounts (as current availability/login imply), add normalized nullable unique indexes after auditing/resolving existing duplicates. Add a forward migration and register it in `Bootstrap/configure.swift:99–106`; do not edit deployed migrations.
6. `SignupUsernameService.swift:108–147` filters invalid characters and truncates before validation. Decide the canonical product rule, then reject invalid/overlong requests rather than reserve an unexpected transformed name. Keep client and server normalization aligned; trimming/case folding can be intentional, silently dropping disallowed characters should not be accidental.

Tests: simultaneous two-draft reservation, simultaneous same-name account promotion, expired reservation reclaim, completed/cancelled draft no longer blocking, username replacement/release, and two different names with the same normalized email/phone. Read committed rows after both requests finish.

### 6.6 Complete the boundary validation already promised by signup

`SignupDraftService.swift:62–94, 231–245` only requires sanitized email/phone to be nonempty, despite the DTO promising shape/safety. Validate the canonical email/phone shape and bounded length using the same explicit supported format as login/verification; do not implement a new global phone product policy during this repair. Preserve method exclusivity. Test malformed email and a one-digit phone via direct API, not the client UI.

`VerificationService.swift:299–307` only rejects an empty signup code; normal verification at 209–215 checks length but not digit shape. Apply the existing fixed numeric OTP policy consistently before bcrypt work. Malformed payloads and wrong-but-well-formed codes have different outcomes; only the latter consumes the attempt budget according to policy.

`SignupGuidelinesService.swift:46–49, 193–201` accepts any nonempty sanitized version. Bind acceptance to a server-recognized published terms/privacy/guidelines version, retain the accepted version and timestamp, and reject unknown or stale versions with an actionable refresh/reaccept outcome. Do not silently truncate a legal version into another value.

## 7. Make finalization and refresh safe across commit, rejection and lost response

### 7.1 Establish transaction ownership before moving statements

Keep the stable family→session binding repair from categories 3–5 as the session identity authority. This section owns atomicity, lookup/replay, commit outcomes and external effects. Use the same DB connection for all writes intended to be atomic; `req.db` and a transaction-scoped `database` parameter are not interchangeable.

Create forward migrations only for the fields/constraints actually required: signup completion's durable draft→user result, draft revision if chosen, and stable family/session relationship handled in category 5. Reuse existing Auth models/services rather than adding a universal repository or workflow engine.

### 7.2 Commit security-rejection state before translating it to an HTTP error

**Confirmed source pattern:** these branches save required state then throw within a transaction. Fluent rolls that transaction back on a thrown failure; a separate post-request query is required to prove intended persistence.

| Exact block | State intended to survive rejection | Ordered repair |
|---|---|---|
| [VerificationService.swift:309–375](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/VerificationService.swift#L309-L375) | Failed OTP attempt count and draft activity at 359–363. | Lock draft/challenge; increment within the transaction; return a typed invalid-code outcome normally so it commits; emit the unauthorized response after transaction completion. Keep hard attempt ceiling and serialize parallel guesses. |
| `SignupDraftService.swift:257–276` | Expired marker/activity at 273–275. | Either reject based on clock without a write, or return an expired outcome and persist the marker before throwing Gone outside. |
| [SessionSecurityService.swift:383–418](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift#L383-L418) | Replay/lifetime family revocation at 392–397 and 413–418. | Return a rejection outcome after marking the right stable family revoked; throw the auth error outside the transaction. Distinguish compromise from ordinary expiry in persisted reason/telemetry. |
| `SessionSecurityService.swift:421–433, 496–550` | Session-policy revocations and refresh-family revocation. | Stop using a thrown helper failure to roll back needed invalidations. Produce a policy rejection result; commit session/family changes; translate afterward. Family/session scope is category 5's contract. |

Verification: wrong OTP N times must advance the persisted count after each failure and block N+1. Parallel invalid guesses cannot lose increments. Refresh rejection must persist the expected family/session revocation when read from a new connection. An HTTP 401 alone is insufficient evidence.

### 7.3 Find historical matching tokens before classifying reuse

`RefreshTokenFamilyStore.swift:49–86` filters revoked rows out of both SQL and Fluent lookup; `markRotated:89–98` marks the old token revoked. Therefore replay of a previously rotated token ordinarily becomes “no match,” before `SessionSecurityService.swift:392–397` can classify and revoke the family.

1. Preserve active-only lookup for consumers whose contract really is active-only. Add/rename a focused rotation lookup that finds the exact historical token by lookup hash, verifies its bcrypt hash, and retains lifecycle fields needed for classification. Do not simply broaden `findActiveMatch` globally; its existing tests explicitly expect revoked/expired rows to be excluded.
2. Under the category 5 stable session/family lock, classify unknown token, active token, previously rotated token, explicitly revoked token, expired token, and compromised family. Define which cases invoke family-wide compromise policy. An old well-matched token must not be treated as unrelated unknown input.
3. Serialize family revoke/rotate with a consistent lock order. Locking only the presented old row while a different active descendant is concurrently rotating can leave a newly inserted descendant outside a revoke-all scan.
4. `markRotated` currently receives the same stable family ID at `SessionSecurityService.swift:443–446`; `replaced_by_family_id` does not identify the successor token. Decide whether successor-row linkage is needed for the chosen replay/idempotency policy; add it explicitly if needed, or correct misleading lineage comments. Do not pretend same-family IDs distinguish successive token records.
5. After this classification repair, integrate 7.2's commit-before-error result so detected reuse actually persists revocation.

### 7.4 Make locks and time comparisons match the database being tested

[RefreshTokenFamilyStore.swift:61–77](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/RefreshTokenFamilyStore.swift#L61-L77) assumes every SQLDatabase understands PostgreSQL `NOW()`/`FOR UPDATE`. SQLite also conforms to SQLDatabase. It also compares DB wall time while the caller accepts a supplied `now`.

1. Use an explicit dialect-aware PostgreSQL row-lock path, with the selected clock/time policy passed consistently. Keep bound values; do not interpolate untrusted SQL.
2. For supported non-Postgres tests, use a meaningful transaction/serialization mechanism supported by that dialect. Do not silently drop concurrency guarantees merely to get tests green; keep production-lock cases on PostgreSQL.
3. Bring refresh route fixtures up to the required schema and binding: `AuthRefreshFamilyRouteTests.swift:111–118` currently migrates only User and CreateRefreshTokenFamily, although issued records use `token_lookup_hash` and refresh logic touches Session. Include `AddRefreshTokenLookupHashToFamily`, session metadata/security migrations and correct active session fixture, preferably via one minimal canonical fixture helper.
4. Run independent PostgreSQL connections for simultaneous refresh, refresh vs revoke, and duplicate signup finalization. SQLite unit tests remain useful for pure validation/mapping, but cannot establish PostgreSQL locking behavior.

### 7.5 Make account finalization repeatable without blindly reissuing secrets

[SignupGuidelinesService.swift:15–189](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift#L15-L189) commits User/draft and then issues credentials at 177. Completed drafts are immediately rejected at 26–27, and the draft has no durable completed-user relationship. A lost response or token-issuance failure can leave a created account with an unrecoverable continuation UI.

1. Lock the draft and recognize an authenticated retry of the same finalization operation before the generic completed-draft rejection. Persist the resulting user ID and accepted legal operation/version atomically with account creation and draft completion. Add a unique completion relation/idempotency identity appropriate to a single draft.
2. Validate the full invariant set from category 6 under that lock, then insert User, initial RBAC assignment and completion result on the transaction's DB handle. Preserve database uniqueness as the last authority; map constraint conflicts, do not trust only preflight reads at 53–78.
3. Choose the smallest secure recovery contract: a completed receipt plus explicit normal login/recovery is acceptable; seamless completion needs a bound, expiring idempotent credential-issuance operation. Never let a completed UUID alone retrieve fresh credentials, and never store plaintext refresh tokens casually for replay.
4. Restructure `SessionSecurityService.swift:22–111` so session creation, concurrent-session enforcement and refresh-family insertion are one transaction owned by the caller/service. JWT signing/configuration failure should be validated before irreversible changes or produce a safe recoverable issuance result. A session row followed by a failed family insert must not be reported as a full issued bundle.
5. Apply this issuance primitive to all actual consumers: `LoginService.swift`'s call to `issueAuthSessionBundle`, `VerificationService.swift:245–274`, and finalizer177–189. Avoid nested transactions and request-scoped DB writes inside a transaction intended to own them.
6. Update `SignupGuidelinesAcceptResponseDTO` and its iOS counterpart only if the recovery shape changes; `SignupPresenter/SignupProfilePhotoAndGuidelinesPresenterLogic.swift:106–155` must distinguish account-created/needs-login from not-created/retry, instead of sending every failure back through the same finalization request. Session adoption remains categories 3–4's bundle owner.

Tests: same-draft duplicate finalize, two different drafts competing for username/identifier, connection failure after DB commit before response, session/family insert failure, signing failure, retry after each failure, and capability mismatch. Assert exactly one user and an explicit next action rather than only the response code.

### 7.6 Keep required refresh writes and response preparation in the atomic result

`SessionSecurityService.swift:436–460` commits the new refresh token and spends the old one, then executes an uncaught activity upsert despite its “best effort” comment. The outer `rotateAuthTokenBundle` method at `SessionSecurityService.swift:294–324` which signs/validates the access JWT after rotation already committed.

1. With the stable session ID repair, decide which activity fields enforce idle/absolute lifetime. Required lifetime state belongs in the same transaction as rotation; cosmetic metadata can be best-effort outside and must not suppress an already-issued response.
2. Validate signing configuration and prepare the access-token result before the transaction is allowed to commit, or use the same explicit bounded recovery contract as an ambiguous issuance outcome. Avoid committing a spent token and then failing the entire request on routine response preparation.
3. Return a complete immutable response result from successful rotation. Do not generate a new session identity for each refresh token row; category 5 owns that correction.
4. Inject failure at session-activity write and access-token signing/validation boundaries and assert either no rotation committed or safe recovery with no untracked live token.

### 7.7 Define safe recovery for a lost refresh response

`ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift:61–71, 97–118` retries transport/5xx failures, but the server may have committed before the response was lost. A repeat request with the old token is then indistinguishable from malicious reuse under a strict one-use policy.

1. Write down the selected behavior before adjusting retry counts. Safe explicit reauthentication is an acceptable initial policy; seamless retry requires a bounded, authenticated operation identity/replay mechanism with clearly defined storage, TTL and attack constraints.
2. Do not add a broad grace period that accepts old refresh tokens for arbitrary callers. Preserve compromise detection and distinguish unknown/terminal auth from uncertain transport outcomes in the typed client recovery result.
3. Coordinate client operation identity and server rotation classification/transaction outcome if seamless idempotency is chosen. Single-flight protects concurrent calls on one client, not network response loss or another device.
4. Simulate server commit followed by dropped response. Verify replay behavior and the user's recovery path; do not claim the journey is idempotent because the DB statements were transactional.

### 7.8 Move external effects across commit boundaries deliberately

- `SignupDraftService.swift:128–148`: draft and challenge are separate writes. Make them atomic, then deliver. A challenge insert failure must not leave an apparently continuable incomplete draft.
- `SignupDraftService.swift:152–169`: delivery can fail after both rows exist. Return a recoverable resend state or explicit known failure with retained draft identity; prevent the client creating unlimited duplicate drafts because it never learned the committed result. Email jobs are currently enqueued in memory, not durable delivery proof.
- `VerificationService.swift:440–532`, especially511–524: signup resend sends/enqueues provider work while the DB transaction is still open. Persist a new challenge and delivery intent first; commit before sending. If guaranteed delivery across crash is necessary for the active journey, use a small durable delivery intent with bounded retry; do not introduce a general event bus. Concurrent resends must share the draft lock so cooldown and single-active-challenge semantics hold.
- `VerificationService.swift:47–107` normal-user request flow deletes/creates challenges without serialization; `201–262` normal verification does separate read/increment/consume/user/session writes. Apply the same serialized challenge ownership and outcome rules so parallel guesses do not lose counts and parallel correct submits cannot issue multiple sessions. Unlike signup's failure branch, the normal-user failed attempt currently saves outside a transaction; do not falsely claim it has the same rollback bug.
- `SignupGuidelinesService.swift:139–165` and `VerificationService.swift:364–404, 536–541` emit audit through `req.application.auditService`/`on:req`, whose writer is configured with app.db, not the local transaction handle. A success audit can precede rollback. Emit post-commit success or write a required audit descriptor through the same transaction, according to the existing audit guarantee. Best-effort audit must not change the outcome of an already-successful credential response; `VerificationService.swift:260–262` currently can fail after issuing credentials when audit throws.

### 7.9 Verification changes in existing suites

- `server/Tests/MusesServerTests/SOC2/RefreshTokenFamilyStoreTests.swift:29–86`: preserve the active-only helper contract and add separate historical rotation-lookup cases. Test malformed/unknown tokens without side effects.
- `SessionSecurityServiceRefreshFamilyTests.swift:99–134`: its replay assertion must specifically prove every live descendant is revoked and `reuseDetectedAt`/reason reflect the selected policy. A generic unauthorized response plus an already-revoked old row does not prove reuse handling. Add DB-fresh queries after each rejected operation.
- `AuthRefreshFamilyRouteTests.swift:39–79, 111–118`: strengthen replay route assertions and fix fixture migrations/session state, then run the mounted route/middleware configuration as well as the focused route collection.
- `AuthRefreshEndpointBehaviorTests.swift`, `RefreshRotationTests.swift`, `SessionAuthBundleTests.swift`, and `SessionSecurityServiceRefreshFamilyTests.swift`: update session/family fixtures for stable binding; include lost response and failure injection. Keep pure token-format/hash tests rather than replacing them with integration fixtures.
- Add focused signup continuation/finalization/OTP behavior cases to the existing MusesServerTests target; current suite search found no such signup-specific suites. Use table-driven validation for the full register in 6.1 and independent PostgreSQL connection tests only for the concurrency guarantees.

Scope limit: this is source-traced implementation guidance, not a runtime exploit demonstration or a completed concurrency proof. No production Swift code or tests were changed or executed in this planning pass.

### Category 6 caller-block appendix: capability and validation propagation

These are affected callers, not independent requests to rewrite each layer. If the authorized draft context travels in a header through the common client, keep DTO value shapes unchanged and update the method/context signatures at these blocks. If capability is an explicit request field, update paired client/server DTOs instead. Either approach must cover every row.

`C/` = `ios-app/Muses3/Features/Authentication/Signup/SignupInteractor/`; `N/` = `ios-app/Muses3/Infrastructure/Networking/Auth/`.

| Operation | Interactor implementation block | Network extension execution block |
|---|---|---|
| Username | `C/SignupInteractor+Username.swift:26–55` | `N/VaporAPIClient+SignupUsername.swift:26–48` |
| Password | `C/SignupInteractor+Password.swift:25–72` | `N/VaporAPIClient+SignupPassword.swift:25–47` |
| Display name | `C/SignupInteractor+DisplayName.swift:16–40` | `N/VaporAPIClient+SignupDisplayName.swift:21–45` |
| Location | `C/SignupInteractor+Location.swift:7–35` | `N/VaporAPIClient+SignupLocation.swift:7–28` |
| Back | `C/SignupInteractor+Location.swift:38–53` | `N/VaporAPIClient+SignupVerification.swift:82–94` |
| Account type | `C/SignupInteractor+Role.swift:7–35` | `N/VaporAPIClient+SignupRole.swift:7–30` |
| Interests | `C/SignupInteractor+Interests.swift:5–27` | `N/VaporAPIClient+SignupInterests.swift:5–23` |
| Photo attachment/skip | `C/SignupInteractor+ProfilePhoto.swift:6–39` | `N/VaporAPIClient+SignupProfilePhoto.swift:5–22` |
| Photo upload orchestration | `C/SignupInteractor+ProfilePhoto.swift:44–92` | `Infrastructure/Networking/Media/VaporAPIClient+Media.swift:35–52` for presign; category 8 owns grant/PUT/attachment details |
| Guidelines/finalization | `C/SignupInteractor+ProfilePhoto.swift:98–125` | `N/VaporAPIClient+SignupGuidelines.swift:5–25` |
| OTP verify | `C/SignupInteractor+Verification.swift:26–65` | `N/VaporAPIClient+SignupVerification.swift:26–54` |
| OTP resend | `C/SignupInteractor+Verification.swift:68–100` | `N/VaporAPIClient+SignupVerification.swift:57–79` |

Also update `C/SignupInteractor.swift:28–117` (protocol requirements) and `Infrastructure/Networking/Core/APIClient.swift`'s corresponding requirements if using explicit context parameters. Keep `SignupInteractor+Start.swift:25–73` / `VaporAPIClient+SignupStart.swift:25–74` unauthenticated: they establish the capability, rather than requiring a capability that does not exist yet.

Remove duplicated *policy* normalization from `N/VaporAPIClient+SignupRole.swift:33–44`, `+SignupDisplayName.swift:48–62`, `+SignupLocation.swift:31–53`, `+SignupProfilePhoto.swift:25–37`, `+SignupUsername.swift:30–39`, and `+SignupPassword.swift:29–38` where it changes a value after interactor validation. Transport should encode the approved value; canonical domain validation belongs in the focused interactor/server service. Retain only intentionally required wire encoding. This avoids adding the new canonical validation to one layer while another silently strips/truncates its result.


## 8. Strengthen media and storage guarantees

Scope: the active signup photo journey and owner-photo read at commit `4a569604a60fb397b98628df491a559f1354fd07`. The edit instructions below exclude empty-file cleanup and do not claim a production exploit or external bucket-policy audit. Current purpose and declared-MIME allowlists, random scoped keys, owner endpoint authorization, the global `10mb` request-body cap, and the storage lifecycle shutdown hook are useful existing controls to preserve.

### 8.1 Lock production provider selection before changing upload behavior

**Edit blocks:** [server Bootstrap/configure.swift L131–179](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Bootstrap/configure.swift#L131); [AppConfig+Storage.swift L9–26, L29–51, L64–71](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Core/Config/AppConfig%2BStorage.swift#L29); [Application+S3Storage.swift L10–12, L38–44](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Core/Extensions/Application%2BS3Storage.swift#L38).

Confirmed: missing either static AWS credential selects local disk even in production. Bucket silently defaults to `muses-dev`; endpoint/base URL strings are not validated as provider configuration. Comments promise an environment distinction that code does not enforce.

1. Add one explicit provider choice to the existing storage configuration: local for allowed development/test environments, object storage for production, and an explicit disabled mode only if the release deliberately offers no media. Reject unknown provider values.
2. Validate provider requirements once during startup, before routes are registered. Reject partial credential pairs. Require explicit production bucket/region or a documented provider-specific default. Validate endpoint scheme/host and permit plain HTTP only for explicitly approved local test endpoints.
3. Fail production startup if local storage is selected or object-storage configuration is incomplete. Log the provider/configuration status without secrets. A warning must not mean the server quietly selected another provider.
4. Preserve the existing single application-scoped storage instance and lifecycle hook. Do not instantiate a new AWS client per upload.
5. Align comments and deployment environment documentation with the actual provider rules. Static credentials are the current supported mechanism; adding IAM role providers is optional deployment work, not a prerequisite to making current behavior honest.

**Verify:** production with no/one credential, missing bucket, invalid endpoint, or local provider fails startup; explicitly configured dev local and valid object-store configurations succeed. Assert no secret values appear in startup output.

### 8.2 Make development route exposure an environment decision

**Edit blocks:** [MediaController.swift L27–32, L40–44, L72–87, L116–130](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Media/Controllers/MediaController.swift#L40); [Bootstrap/routes.swift L15–19](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Bootstrap/routes.swift#L15).

Confirmed: dev PUT/GET routes are always registered; the handlers only test the runtime provider class.

1. Register dev upload/read handlers only for an allowed dev/test environment with the local provider. Retain a defensive environment/provider check inside both handlers so accidental alternative registration also fails closed.
2. Keep `/media/presigned-upload` available to the intended signup capability; public route registration does not mean the caller may act on any draft UUID.
3. Replace comments claiming provider identity alone makes routes invisible in production.
4. Do not disable legitimate signup media by wrapping the entire controller in account-auth middleware: users do not yet have an account. Authenticate draft possession separately in 8.3.

**Verify:** runtime route inventory has no dev GET/PUT in production, including a deliberately injected local-provider test. Dev local routes remain usable with proper grants; wrong provider/environment returns 404.

### 8.3 Bind presigning and attachment to draft possession and lifecycle

**Edit blocks:** [MediaService.swift L49–106](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/SharedDomain/Services/MediaService.swift#L49); [SignupProfilePhotoService.swift L17–56](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupProfilePhotoService.swift#L17).

Confirmed: presigning and attachment carry a draft UUID without proving draft possession. Presigning rejects only status-expired/completed; attachment also checks `hasReached(.profile_photo)` but neither rejects wall-clock expiry/cancelled status consistently. An existing draft-scoped prefix is not an owner credential.

1. Reuse category 6's single draft-possession and lifecycle validation at both presign and attachment boundaries. Require proof tied to the draft, verify identifier status, reject `expiresAt <= now`, cancelled/completed/expired drafts, and reject illegal current steps. Decide explicitly whether photo replacement while still at guidelines is permitted; do not let a permissive numeric `hasReached` accidentally define the product rule.
2. Apply these checks before issuing an upload URL and again before committing an attachment; an earlier valid presign must not authorize a later write after expiry/cancellation.
3. Define a bounded upload-grant/receipt for the actual current profile-photo purpose. Record exact server-issued key, draft identity, accepted canonical type, byte/dimension policy, expiry, and pending/validated/attached state. A small durable record or equivalent draft-backed state is justified by this current journey; a universal asset-management subsystem is not required.
4. Update the upload request and attachment contract together so the server accepts the grant identity/proof, not an arbitrary client-constructed key. Do not trust a client-declared upload-success boolean as verification.
5. Preserve explicit skip. A skip cannot consume somebody else's grant; decide whether a contradictory `hasProfilePhoto=false` plus upload identifier is rejected or unambiguously ignored. Prefer rejecting contradictory payloads.
6. Bound presign grants per active draft/purpose and make repeat requests/retries reuse a known active upload operation where safe. Global request rate limiting already exists; add a named per-draft quota only if the grant bound needs protection beyond it.

**Verify:** valid UUID without possession proof; another draft's proof; expired-by-clock draft whose status was never cleaned; cancelled/completed/unverified/wrong-step drafts; expiry between presign and attachment; valid skip; contradictory skip payload. All rejected writes leave the draft/attachment unchanged.

### 8.4 Stop treating prefix validation as upload issuance/completion proof

**Edit blocks:** [Media.swift L100–125](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/SharedDomain/Models/Media.swift#L100); [SignupProfilePhotoService.swift L33–56 and L66–79](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupProfilePhotoService.swift#L33); [VaporAPIClient+SignupProfilePhoto.swift L9–12, L25–37](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BSignupProfilePhoto.swift#L9).

Confirmed: `isValidProfilePhotoKey` only checks `hasPrefix`. The server neither verifies that the exact key was issued nor checks object existence. Its security comment overstates its guarantee. Both server and client also mutate an allegedly opaque key by stripping/truncating characters.

1. Keep scoped server key generation. Retain prefix validation only as defense in depth.
2. Resolve the exact key through the server-issued grant. Compare exact key and draft/purpose association; reject fabricated same-prefix keys, unknown grants, expired grants, and another draft's grant.
3. Stop repairing opaque object identifiers on the way back: validate exact expected syntax/length and reject altered input. A malformed key must not become a different accepted key after truncation or character removal. If the wire becomes grant-ID-only, remove key sanitization entirely and derive the key server-side.
4. Change attachment to persist only a validated final media reference, with grant consumption/attachment update atomic under the draft write transaction. Make repeated attachment of the same validated operation return the same result without creating another file or unexpectedly moving a later step backward.
5. Correct comments in Media.swift L13–18/L106–122 and SignupProfilePhotoService.swift L40–43 to match the resulting guarantees.

**Verify:** fabricated correct-prefix key; valid grant with mismatched key; wrong extension; empty/traversal-like suffix; truncated/normalized identifier; nonexistent upload; repeat attach; two simultaneous attaches. These checks are API-level tests, not only key-helper tests.

### 8.5 Validate real bytes and freeze the accepted object

**Edit blocks:** [MediaService.swift L23–31, L59–65, L101–121](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/SharedDomain/Services/MediaService.swift#L59); [StorageService.swift L31–52](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Storage/StorageService.swift#L31); [S3StorageService.swift L121–145](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Storage/S3StorageService.swift#L121); [AppConfig+Storage.swift L54–62](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Core/Config/AppConfig%2BStorage.swift#L54).

Confirmed: MIME allowlisting checks the request string and signing locks a header, not bytes. `maxProfilePhotoBytes` is only a declaration; repository search finds no executable use enforcing it. External bucket policy is unavailable, so provider-side size rejection is unverified. URL expiry does not enforce object byte size. A signed PUT also remains usable to overwrite its key until expiration; validating a mutable object once is insufficient.

1. Parse the content type once into the enum and use its canonical value for signing and response. Keep rejecting unsupported purposes/types.
2. Decide the current server-supported accepted image formats based on the validator actually available. Existing iOS sends JPEG; the server must not advertise decoding/validation support for PNG/WebP/HEIC that the new validator does not implement. Either validate those formats properly or narrow the active purpose's policy with explicit compatibility handling.
3. Extend the existing storage abstraction with the minimal inspect/read/finalize operations the attachment service needs. An existence/size HEAD is an early rejection optimization, not proof that bytes decode as an allowed image.
4. On attachment, enforce configured byte limits, verify actual decoder format, reject invalid/truncated images and unreasonable dimensions/pixel count, and normalize image metadata according to a declared profile-photo policy. Enforce bounded reads/decode resource use.
5. Finalize the validated image into a server-controlled immutable destination that the temporary PUT grant cannot overwrite, or bind the reference and reads to an immutable provider object version. Choose and document one strategy; do not keep referring to a still-mutable source key after validation.
6. For the simplest current journey, a canonical final JPEG produced from validated pixels is a useful bounded choice. Coordinate final-object creation with DB attachment through an explicit pending/finalized state; retry must reconcile a precreated final object if the DB write fails.
7. Do not hold a database row lock across slow object-store downloads/decoding. Validate/materialize under the bounded operation, then recheck the draft/grant state and atomically attach the expected operation/version.
8. Correct comments claiming a `content-length-range` condition is currently part of these signed PUT URLs. Provider-specific upload size enforcement can be added where supported, but acceptance validation remains authoritative.

**Verify:** invalid bytes labeled JPEG; oversized declared/actual bytes; highly compressed huge-dimension image; absent object; mismatched type; expired grant; source rewritten after validation; upload completing after cancellation; object creation succeeds but DB attachment fails. No unvalidated/mutable source becomes the user photo.

### 8.6 Give local URLs the same capability and lifetime semantics

**Edit blocks:** [LocalStorageService.swift L71–106, L129–161, L175–188](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Storage/LocalStorageService.swift#L71); [MediaController.swift L78–106, L122–153](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Media/Controllers/MediaController.swift#L78); [configure.swift L50](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Bootstrap/configure.swift#L50).

Confirmed: local generated URLs contain only a base64-encoded key, no signature, grant identity, expiry or enforced content type. `MediaService` nevertheless returns an upload expiration as if the URL expires. Any allowed-prefix key is accepted; reads infer content type only from extension. Existing global `10mb` cap limits collected dev request bodies, so this is not an unlimited-body finding. `filePath` rewrites `..`; no traversal exploit is demonstrated.

1. Make local PUT URLs authorize one exact pending upload grant with a bounded lifetime and expected method/type/size. Either use a signed capability or validate an opaque server-stored grant; base64 remains only an encoding.
2. Enforce grant expiry and exact canonical key at PUT, prevent overwrite of accepted immutable media, apply the same byte-validation/finalization policy, and set a purpose-specific body limit from configuration instead of relying on the telemetry-oriented global default.
3. Generate time-limited local read capabilities that match the read-lifetime contract, or explicitly document the allowed dev-only alternative. Do not present a permanent key URL as a signed, expiring URL.
4. Derive response content type from validated stored metadata/canonical final format, not arbitrary suffix alone.
5. Reject malformed path segments instead of silently rewriting identifiers. Resolve/canonicalize paths under the configured uploads root and reject an escaped final path; define symlink behavior for the local storage directory. Keep this defense even though exact issued keys greatly reduce caller freedom.
6. Stop ignoring directory-creation failure in LocalStorageService init L76–81: startup must report unavailable local storage before claiming it is ready.

**Verify:** expired/replayed local grant; altered encoded key; prefix-only forged key; wrong content type; oversize payload relative to configured purpose limit; final-key overwrite; missing/unwritable uploads directory; containment and symlink cases. The normal dev signup→owner avatar journey must still work.

### 8.7 Make upload retries preserve progress and reject obsolete completion

**Edit blocks:** [SignupInteractor+ProfilePhoto.swift L44–95](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupInteractor/SignupInteractor%2BProfilePhoto.swift#L44); [SignupProfilePhotoAndGuidelinesPresenterLogic.swift L37–102](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupProfilePhotoAndGuidelinesPresenterLogic.swift#L37); [SignupFlowState.swift L85–98, L147–148](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/Core/SignupFlowState.swift#L85).

Confirmed: orchestration retains presign/key only on its local stack; presenter saves the key after attachment returns. Thus PUT success followed by attachment failure/lost response retries from a fresh presign and upload, contrary to a broad reading of the retry comments. A key is not retained at the PUT-complete boundary. The response expiry is not consulted.

1. Represent selected image revision, upload operation/grant, uploaded-but-unattached, attached and failed stage in existing signup state. Store only safe operation identifiers/metadata needed for recovery, not a durable signed URL.
2. Capture draft ID and photo revision before awaiting. On each completion verify the current draft, selected revision and flow generation still match before mutating UI/state or advancing. Cancellation/back/reset must prevent an old completion from affecting a new draft/photo.
3. Reuse uploaded-but-unattached operation for attachment retries; an ambiguous attachment response should query/replay the same idempotent operation, not create a new object.
4. Before PUT, check expiry and request a renewed grant when required. Differentiate network/5xx/429 retry from expired signature, invalid file and terminal draft rejection. An S3 403 must never invoke app authorization recovery or send the app bearer token.
5. Only discard the selected image after the server confirms its attachment/final media reference. Preserve recoverable progress on attachment failure. On skip/back, invalidate the old selection operation so it cannot attach later.
6. Inject URLSession/upload operation dependencies rather than constructing MediaUploadService and using URLSession.shared internally; preserve an actual direct object-store transport, with no app bearer header.
7. Check the upload URL's expected scheme/host and allowed provider origin before sending image bytes; use development exceptions only for explicit local configuration.

**Verify:** lose attachment response after PUT; repeated Continue; expiry before PUT; cancel/reset/back while PUT or attachment is in flight; choose photo B while A completes; invalid response URL; object-store 403 without session teardown; attachment retry creates no second final asset.

### 8.8 Invalidate old upload state when the user changes the crop

**Edit blocks:** [SignupProfilePhotoView.swift L244–270](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/Views/ProfilePhoto/SignupProfilePhotoView.swift#L244); [SignupProfilePhotoAndGuidelinesPresenterLogic.swift L50–86](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupProfilePhotoAndGuidelinesPresenterLogic.swift#L50); [SignupPresenter.swift L325–334](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupPresenter.swift#L325).

Confirmed: saving a crop replaces selectedProfilePhoto but does not clear an old profilePhotoUploadKey. If a user returns from guidelines to the photo step, the key can remain; Continue checks for that old key and resubmits it instead of uploading the newly selected crop.

1. On successful new crop preparation, advance a photo-selection revision and clear/invalidate the prior upload/attachment state for the current pending selection. Keep already committed final media server-side until replacement commits; do not delete the user's current photo optimistically.
2. Make Continue choose the operation matching the current revision, not merely any nonnil key. Repeated Continue with the identical revision can reuse a valid operation.
3. Define back-navigation semantics consistently between server and client. The current server clears photo key when leaving the profile-photo step for interests (SignupDraftService L283–286), but returning from guidelines to profile-photo does not clear it; explicit replacement must work in that latter case.
4. Confirm image render failure cannot look like a successful selection. Match the stated 512-pixel policy to actual renderer scale if a strict pixel size is adopted; UIKit renderer points/device scale are not automatically a server byte/dimension guarantee.

**Verify:** upload A→guidelines→back→select/crop B→Continue attaches B; repeat A without changes does not reupload; failed crop preserves coherent selection; late A completion cannot replace B.

### 8.9 Update every active wire contract/caller together

Exact dependent blocks, which should not receive independent implementations of the shared security rule:

| Existing file/block | Required coordinated update |
|---|---|
| `server/.../Modules/SharedDomain/DTOs/MediaDTO.swift` L30–42, L53–68 | Carry draft-possession proof/grant request metadata and upload-operation/expiry/limits response. Use declared DTO version compatibility policy; do not quietly break old clients. |
| `ios-app/Muses3/Infrastructure/Networking/Media/MediaNetworkDTOs.swift` L43–53, L60–76 | Mirror server request/response, decode canonical type, limits and operation identity. |
| `ios-app/Muses3/Infrastructure/Networking/Core/APIClient.swift` L175–193 | Extend the existing presign protocol with required proof/context; retain backend-only HTTP policy. |
| `ios-app/Muses3/Infrastructure/Networking/Media/VaporAPIClient+Media.swift` L34–51 | Encode proof/context and use the shared backend executor; public signup capability does not become account bearer auth. |
| `server/.../Modules/Auth/DTOs/SignupProfilePhotoRequestDTO.swift` L9–24 | Accept validated operation reference and draft possession; define skip contradictions. |
| `ios-app/Muses3/Infrastructure/Networking/Auth/DTOs/Signup/SignupProfilePhotoRequestDTO.swift` L4–7 | Mirror attachment contract. |
| Both server/iOS `SignupProfilePhotoResponseDTO.swift` (server L5–17; client L3–9) | Return authoritative attached media/operation identity and next step; do not claim raw PUT completion equals validated attachment. |
| `ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+SignupProfilePhoto.swift` L5–22, L25–37 | Pass the operation reference; stop mutating opaque keys; shared HTTP errors apply. |
| `ios-app/Muses3/Features/Authentication/Signup/SignupInteractor/SignupInteractor.swift` L86–102 | Update submit/upload protocol together with concrete implementation. |
| `SignupInteractor+ProfilePhoto.swift` L6–34 and L44–95 | Carry proof/current operation, preserve staged progress, submit idempotently. |
| `SignupProfilePhotoAndGuidelinesPresenterLogic.swift` L37–102 | Map staged operation success/failure into current flow and selection revision. |
| `server/.../Modules/Auth/Services/SignupGuidelinesService.swift` L98–130 | Promote only validated final media identity/reference. Do not blindly promote pending/unverified upload key. |

Wire fixtures should cover old/new compatibility where supported, missing/unknown grant, malformed expiry/URL/type and all skip/continue response states. Capability/URL secrets must not enter telemetry. Existing key-only telemetry at SignupInteractor+ProfilePhoto L81–85 is not a signed URL leak; decide whether even the key/draft correlation is necessary under the logging policy.

### 8.10 Bound the lifetime of abandoned and superseded media

**Edit blocks:** [SignupDraftService.swift L283–292](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupDraftService.swift#L283); [SignupProfilePhotoService.swift L48–56](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupProfilePhotoService.swift#L48); [S3StorageService.swift L187–195](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Storage/S3StorageService.swift#L187); [LocalStorageService.swift L110–119](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Storage/LocalStorageService.swift#L110); [StorageService.swift L51–52](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Storage/StorageService.swift#L51).

Confirmed source gap: no production caller of `deleteObject` outside its protocol/implementations was found. Skip/back clears linkage but never deletes the object. VerificationCleanupJob L18–37 only removes VerificationCode rows; it is not photo/draft cleanup. No uploaded-object lifecycle evidence is present in repository deployment config.

1. Use the small upload-grant lifecycle from 8.3 to identify expired pending sources, replaced/abandoned operations and final objects created before a failed DB attachment.
2. Retain a deterministic cleanup/reconciliation record until deletion succeeds. Existing deleteObject swallows errors, so change the cleanup-facing contract to return a classified result or throw; bounded retry must observe failure. It is fine for a user action to succeed while deletion is deferred, but not fine to lose the cleanup obligation.
3. Never delete a final object still referenced by a committed user/draft. Recheck reference/operation identity before cleanup; delayed cleanup for A must not delete a newly attached B.
4. Define retention and provider lifecycle settings for temporary uploads. Retention must outlast permitted retry windows but remain bounded. Verify equivalent local test behavior.
5. Couple this work to current signup upload correctness and later Phase 7 replacement; do not start an unrelated media-processing platform or variants pipeline.

**Verify:** skip after PUT; back/reset/expired draft; replacement; failed DB attachment; deletion outage/retry; process restart; cleanup racing finalization. Confirm abandoned source bytes eventually disappear and referenced final media survives.

### 8.11 Coordinate signed-photo reads with category 10

**Edit blocks:** [S3StorageService.swift L148–175](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Storage/S3StorageService.swift#L148); [ProfileOwnerService.swift L72–95 and L117–133](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Profiles/Services/ProfileOwnerService.swift#L72); server `OwnerProfileController.swift` L68–95; iOS `Infrastructure/Networking/Profile/DTOs/ProfileOwnerResponseDTO.swift` L41–43/L64 onward and `Features/Profiles/Core/ProfileOwnerSnapshot.swift` L62.

1. Return the URL's actual expiration or a stable authorized media reference plus explicit acquisition lifecycle; use one timestamp when signing/calculating expiration.
2. Distinguish no photo from temporary URL-signing/storage failure when the UI needs that distinction; default avatar fallback may remain, but preserve retryable failure/freshness information instead of erasing it into nil.
3. Keep authorization before signing. Signing a GET does not prove existence; existence/completion is established at attachment. Do not make the bucket public as a casual workaround for expiration.
4. Renew URLs before expiry and when photo/visibility changes; cache stable final references or cap cache life below URL lifetime with a safety margin. Existing owner cache is not wired, so this is an activation constraint rather than a demonstrated current cross-viewer leak.
5. Document that an already issued direct signed URL can remain usable until expiry; if future privacy promises require immediate revocation, shorten TTL/use revocable delivery or another explicitly tested design.

**Verify:** profile stays visible beyond URL lifetime; photo replaced during refresh; signing outage; missing/deleted finalized object; old signed URL after a restriction change follows the declared lifetime guarantee. Owner authorization remains enforced.

### Recommended order inside existing work

1. Provider validation and environment gates (8.1–8.2).
2. Category 6 draft possession/lifecycle contract plus minimal upload grant and DTO changes (8.3–8.4/8.9).
3. Byte validation and immutable finalization in both providers (8.5–8.6).
4. iOS staged retry/revision corrections (8.7–8.8).
5. Bounded cleanup/reconciliation and current owner-read lifetime contract (8.10–8.11).

Closure evidence is the existing signup→photo upload/skip→guidelines→owner-photo journey, plus the failure cases above. There were no media behavior test files found by repository search; add a focused suite to existing server/iOS test targets. No build, provider integration or live bucket inspection was run for this plan.


## 9. Correct profile semantics

Source: `4a569604a60fb397b98628df491a559f1354fd07`. The active path is shell profile destination → `ProfileAssembly` → owner view/presenter/interactor → `ProfileAPIClient` → owner controller → `ProfileOwnerService` → `User` and `ProfileMetrics`. `profileRoutes.swift:5–7` registers only the owner controller. Preserve its authenticated-owner check. This section does not prescribe implementing public profile, relationships, score computation, or empty files simply to remove scaffolding.

### Exact block register

| ID | Existing block | Current issue and required edit |
|---|---|---|
| 9.1 | `server/Sources/MusesServer/Modules/Profiles/Services/ProfileOwnerService.swift:66–81, 90–94, 136–140` [source][owner-service] | Missing metrics become a zero-filled transient model; visible `userScore` and tier progress are calculated from moderation `trustScore`. Remove that semantic substitution. Read an explicitly meaningful score only if an authoritative writer exists; otherwise project not-computed/unavailable. Interpret metric computation status before projecting counts. |
| 9.2 | `server/Sources/MusesServer/Modules/Profiles/Models/ProfileMetrics.swift:17–45, 55–78` [source][metrics-model] | Counts, trust and completion share a record; `lastComputedAt` exists but is ignored. Give each exposed metric a documented meaning/owner and use computation metadata to distinguish uncomputed from zero. A shared row is not itself a defect; do not split every field into a service. |
| 9.3 | `server/Sources/MusesServer/Modules/Profiles/Migrations/CreateProfileMetrics.swift:9–25` [source][metrics-migration] | DB defaults zero do not prove computation. Preserve the unique user constraint. If a real creative score is introduced later, add a forward migration with explicit availability/version metadata; do not reinterpret or rename existing trust data, and do not edit an already-deployed migration to retrofit new meaning. |
| 9.4 | `server/Sources/MusesServer/Modules/Profiles/Services/ProfileOwnerService.swift:83–96` [source][owner-result] | Random fallback UUID and current-time fallback joined date fabricate facts. Require the found user's actual ID and decide whether missing historic creation dates are a data repair or explicit unavailable value. `displayName ?? "Unnamed User"` and `accountType ?? "no_role"` can be legitimate product defaults, but must not hide invalid required state; distinguish null legacy account type from unknown non-null type. |
| 9.5 | `server/Sources/MusesServer/Modules/Profiles/Controllers/OwnerProfileController.swift:68–96` [source][owner-dto] | Mandatory numeric fields cannot carry not-computed/private/unavailable states; photo URL has no validity metadata. Change the existing wire contract in tandem with the client. Do not add private state to public DTOs: the present response is owner-only. |
| 9.6 | `ios-app/Muses3/Infrastructure/Networking/Profile/DTOs/ProfileOwnerResponseDTO.swift:10–15, 23–76` [source][client-dto] | Mirrors mandatory score/count fields and claims graph joins/computation that the service does not currently perform. Update availability/date/media fields and CodingKeys together; correct comments to describe the actual projection source. |
| 9.7 | `ios-app/Muses3/Features/Profiles/Core/ProfileOwnerSnapshot.swift:24–54, 59–71` [source][snapshot] | Invalid response user ID becomes a newly generated identity; malformed metric values are silently clamped; unknown account type and real no-role both become nil. Make DTO-to-domain construction validated/failable. Retain legitimate optional bio/photo and no-role presentation, while preserving unknown enum provenance. Validate finite progress and valid counts before displaying them. |
| 9.8 | `ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerInteractor.swift:58–73, 75–100` [source][interactor] | DTO's user ID is never compared to the requested owner ID; mapping cannot currently fail. Require identity equality before accepting a snapshot, classify mapping failures as contract failures, and keep cancellation out of user-visible dependency-error telemetry. |
| 9.9 | `ios-app/Muses3/Domain/Common/CreatorRole.swift:44–48`; `Features/Profiles/Core/ProfileTab.swift:42–49` [source][roles] [tabs][tabs] | Unknown values degrade into the exact same no-role presentation and four-tab policy. Preserve safe forward compatibility explicitly: unknown should not grant creator capabilities, but should remain distinguishable in the domain/diagnostics. Keep no_role valid and keep account type distinct from security RBAC roles. |
| 9.10 | `ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerViewState.swift:13–23, 35–45, 49–68` [source][viewstate] | Loaded state claims data is current; no stale/refresh-failed/captured-at metadata exists. Extend the existing state with freshness and nonblocking refresh error, while keeping previously loaded data only when access remains allowed. No wholesale new state machine is required. |
| 9.11 | `ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerPresenter.swift:41–75, 79–113, 117–126` [source][presenter] | Initial-load and refresh success perform different normalization: only initial load repairs an invalid selected tab. Both refresh catches erase the refresh error by returning loaded(old), even for terminal access loss. Add one result-application path, preserve stale state on transient failures, clear private state on terminal denial, and make cancellation a neutral lifecycle outcome. |
| 9.12 | `ProfileOwnerPresenter.swift:41–75, 79–113, 117–126`; `ProfileOwnerView.swift:81, 126–128, 156–159`; `Application/DependencyInjection/Assembly/Profiles/ProfileAssembly.swift:64–90`; `Application/MainTabs/MainTabShellView.swift:150–155` [source][profile-view] [assembly][assembly] [shell][shell] | There is no request-generation guard; repeated retry can launch overlapping loads. The interactor and StateObjects retain the initial user ID. Retain one current request/generation and ignore obsolete completions; tie profile graph identity to owner/session identity. Test account/root replacement before declaring actual cross-account rendering; this is a race risk, not a demonstrated leak. |
| 9.13 | `ios-app/Muses3/Features/Profiles/Components/ProfileHeaderView.swift:80–110, 128–132`; `Components/ProfileScoreRing.swift:19–22, 29–59, 62–64`; `Components/ProfileStatButton.swift:14–16, 20–34` count/accessibility API [source][header] [ring][ring] | Score/count components require real numbers and advertise them to accessibility as measured facts. Render no-score/not-computed independently of zero; retain display-only numeric clamping only after domain validation. Relationship buttons should be enabled only when that relationship capability exists, as covered by category 11. |
| 9.14 | `ProfileOwnerView.swift:67–89, 95–128, 147–174` [source][profile-view] | The view cannot show stale refresh status and still opens data-specific sheets after access loss unless state/navigation reset occurs. Add the nonblocking freshness/error rendering and dismiss owner sheets/expanded avatar when authorization or owner identity is invalidated. |

### Ordered implementation instructions

1. **Freeze metric meaning before changing persistence.** Search results show no production writer/computation of `ProfileMetrics`: the only active construction outside its model is the read fallback in `ProfileOwnerService`. Define the immediate endpoint truth as identity fields plus explicitly unavailable/uncomputed derived metrics. Do not build a creative-scoring engine to fix a misleading display. Define whether an initialized zero-count row means a known empty graph or merely uncomputed; `lastComputedAt == nil` alone must not be silently called a measurement. Keep trust/completion private to their declared owners.
2. **Set the smallest shared contract.** In 9.5/9.6, choose a concrete availability representation for the derived metric group or individual metrics as actually needed, plus computation timestamp/version if used. Define computed zero, notComputed and unavailable distinctly; only add private/redacted for viewer modes that actually exist. Specify joined-date availability for legacy records and photo resolution metadata. Add compatibility/version handling so old clients do not interpret missing required fields as zeros or clear sessions on decode failure.
3. **Change the server projection at its source.** In 9.1/9.4, unwrap/preserve the fetched user's real ID, preserve stable account creation data, and omit/label unavailable metrics. Remove `Int(trustScore)` and `computeScoreProgress(trustScore:)` from this visible-score projection. A future finite creative-score progress computation belongs to the actual score's domain contract; do not just rename the trust argument. Use stable storage keys and explicit media results described in category 10. Correct service comments at lines 18–26 and 28–40: the current path reads `User`/`ProfileMetrics`, not the `Profile` row, and dev local storage exists.
4. **Validate at the client boundary.** Make 9.7 fail for malformed identity, response/request owner mismatch, nonfinite/out-of-range progress and invalid counts; distinguish contract violations from legitimate absent values. Preserve safe defaults only for optional presentation. URL validation should reject unusable values without inventing a replacement identity or URL. Do not globally ban HTTP because the supported development provider intentionally serves HTTP; use the environment/media policy.
5. **Preserve typed errors and cancellation.** Implement 9.8 after shared transport/error categories 1/2: mapping failures must retain a contract-error classification; `CancellationError` must not become unknown/retryable failure. The feature-facing error contract at `Core/ProfileOwnerError.swift:13–25, 44–64` needs forbidden/not-found/retry policy as described in category 2; account-wide session loss belongs to category 3. This avoids showing a retry button for permanent data corruption or calling a permission denial an expired session.
6. **Use one success/failure application path.** In 9.11, normalize the selected tab on initial load, manual refresh and retry. Keep a captured last-success snapshot/time separately from the active request. A transient failure yields stale data plus the failure indication. A terminal auth/permission/target-unavailable outcome clears owner data rather than silently restoring it. Avoid doing new view-state writes after cancellation/session replacement. Presenters already mutate the separately observed `ProfileOwnerViewState`; there is no proved nested-observation bug to repair by adding subscriptions.
7. **Control lifetime without unnecessary infrastructure.** In 9.12, serialize/coalesce a logical fetch or supersede it with a generation; cancel obsolete work at the feature/session lifecycle boundary and compare generation before each terminal UI mutation. Ensure the StateObject graph is recreated when the owner/session generation changes. Do not recreate on every token rotation, which would erase a valid screen. Keep `.task` cancellation distinct from user-initiated retry; prevent repeated taps from launching duplicate work. Coordinate with category 4's session generation.
8. **Update the consumers together.** Change 9.13 numeric component APIs, owner header, accessibility labels and joined-date rendering along with the DTO/snapshot. Use a meaningful unavailable state, not an empty ring reading “0 points.” Keep avatar fallback usable when no photo exists. At 9.14, show stale freshness without removing useful authorized identity, and reset modal presentation if the owner/session becomes invalid. Existing Profile Phases 2/3/4 own contract/display/wiring; stale and media refresh behavior continues in Phase 9.
9. **Prove the contract in the existing test targets.** Add server fixtures for missing metrics, persisted computed zero, valid nonzero, unrecognized account type, missing creation date and trust changes unrelated to visible score. Add client fixtures for invalid/mismatched UUID, invalid/nonfinite progress, unavailable metrics and a real no-role account. Presenter tests must cover refresh changing creator→no-role while a creator tab is selected, transient refresh preserving stale data, permanent denial clearing data, cancellation, overlapping retry and an old response after owner replacement. Verify accessibility describes availability accurately. No runtime failure is claimed until these execute.

## 10. Safe cache, privacy and media lifetime

**Activation correction:** controller `OwnerProfileController.swift:49–54` omits `cachePort`. Repository-wide search finds no other production `CacheKey` callers; only `ProfileOwnerService` reads/writes the owner key. Neither cache adapter has production construction outside its declaration. Therefore the existing optional cache is not a demonstrated current privacy leak. Keep it disabled while correcting contracts. No server-cache rollout or broad event system is needed to finish the active owner read.

### Exact block register

| ID | Existing block | Current issue and required edit |
|---|---|---|
| 10.1 | `OwnerProfileController.swift:31–54`; `ProfileOwnerService.swift:45–60, 98–102` [controller][owner-controller] [cache hook][owner-cache] | Owner equality is checked before service entry; preserve that. Make cache enablement explicit in composition, not an optional hook assumed active. On later activation, authorization/account availability checks must precede private cache read and data must be scoped to the authorized projection. |
| 10.2 | `server/Sources/MusesServer/Infrastructure/Cache/CachePort.swift:10–20` [source][cache-keys] | Profile key lacks projection/version, feed key lacks cursor/filter context, search key has viewer/filter absence and space/underscore aliasing, membership key does not represent caller-specific decisions. These are future-use limitations, not current leaks. Define the exact value semantics before enabling each key family. |
| 10.3 | `ProfileOwnerService.swift:54–60, 98–102`; `CachePort.swift:17`; `profile_system_build_plan.md:382–409, 995–998` [source][owner-cache] [plan][cache-plan] | Complete owner DTO including signed URL would be cached for 3600s. The plan's 900s ceiling is not enforced, and TTL must also fit the actual URL remaining lifetime. Prefer caching stable facts/key and signing at delivery; otherwise cap the complete-response TTL by URL expiry minus margin and the agreed 900s identity ceiling. |
| 10.4 | `server/Sources/MusesServer/Infrastructure/Storage/StorageService.swift:43–49`; `S3StorageService.swift:161–175`; `LocalStorageService.swift:102–108`; `Core/Config/AppConfig+Storage.swift:56–59` [storage contract][storage-port] [S3][signed-read] [local][local-read] | Storage abstraction returns a string only; URL expiry cannot be reliably carried through. Return/propagate the actual resolution's expiry/status, with provider-appropriate semantics. Use one captured issuance time. Local development URLs do not have S3 signature expiry; do not manufacture a misleading S3 expiration for them. |
| 10.5 | `ProfileOwnerService.swift:74–78, 89, 117–133`; server owner DTO `:75, 89`; client DTO `:41–43, 70`; `ProfileOwnerSnapshot.swift:33–34, 64` [source][owner-media] | No-photo, missing provider and signing failure collapse to nil; URL has no validity metadata. Preserve the avatar fallback but distinguish “no media” from “temporarily unresolved” for recovery/diagnostics. Carry expiry/stable media revision through both DTOs and the snapshot. |
| 10.6 | `ProfileOwnerView.swift:29–32, 46–59, 98–102`; `ProfileAvatarView.swift:16–39`; `ExpandedProfileAvatarView.swift:5, 53–67` [view][profile-view] [avatar][avatar] [expanded][expanded] | Expanded modal copies a URL, so refreshing the profile does not refresh an already presented item's URL. Both AsyncImage paths hide all load failure behind a fallback and never reacquire an expired authorization. Bind modal media to a stable reference/current resolution; use a bounded authorized refresh on known expiry or a relevant failure. Never use an object-store 403 to clear app credentials. |
| 10.7 | `Profiles/Models/Profile.swift:16–26, 36–47`; `Migrations/CreateProfile.swift:10–17`; owner service `:62–70` [model][profile-model] [migration][profile-migration] | Visibility/searchability/projectionVersion/invalidation timestamp exist but the owner read never loads the Profile row or consumes the version. Do not claim privacy or invalidation is active. Before non-owner reads, establish a server-owned viewer/target/content decision; before cache activation, define how authoritative mutation increments version and a read obtains it. |
| 10.8 | `InMemoryCacheService.swift:4–7, 12–21, 28–37`; `RedisCacheService.swift:14–40` [memory][memory-cache] [Redis][redis-cache] | Generic adapter lifetime behavior differs: memory uses strict `>` expiry; Redis rounds TTL and clamps to ≥1s. Nonfinite/out-of-range TTL conversion can fail; rounding/clamping can exceed a security validity ceiling. Validate finite positive bounded TTL once, treat zero remaining validity as a miss/no-cache, use non-extending expiry conversion, and make expiration equality consistent. Keep outage-as-miss, with bounded existing diagnostics when actually enabled. |
| 10.9 | `ios-app/Muses3/PlatformCore/LoggingTracking/PersistentTelemetryStores.swift:60–79, 97–102`; `Infrastructure/Storage/ClientLocalPersistenceStores.swift:179–207, 443–450` [record][snapshot-record] [store][snapshot-store] | Snapshot record lacks owner/scope; save replaces solely by featureKey. Reads do not enforce expiry/retention; prune happens only on save. Add scope only for private feature use; perform fresh/expired decision on read. Scope removal must be explicit and testable before storing private profile snapshots. |
| 10.10 | `PlatformCore/Errors/PersistentErrorStores.swift:3–31, 65–70`; `PlatformCore/Storage/OfflineQueue.swift:10–42`; `ClientLocalPersistenceStores.swift:219–279, 294–334`; `Infrastructure/OfflineQueue/OfflineQueueCoordinator.swift:26–59` [retry record][retry-record] [queue contract][queue-contract] [queue adapter][queue-adapter] [coordinator][queue-coordinator] | Future private operations lack owner/session scope. Adapter writes featureArea into a field named idempotencyKey and reconstructs featureArea from it, so the field does not provide operation idempotency. Separate durable idempotency token from feature classification; carry operation owner and reject replay under the wrong account. No production enqueue/replay caller currently exists; this is an activation blocker, not evidence of current cross-account execution. |
| 10.11 | `ClientLocalPersistenceStores.swift:283–288, 304–339, 342–352`; `OfflineQueueCoordinator.swift:37–59` [source][queue-adapter] | “Session-scoped” memory fallback has no session identifier/purge. Remove/mark failures are swallowed; replay success may be reported although deletion failed. No in-flight replay guard prevents two concurrent replay passes from handling the same item across awaits. Add explicit scope/claim lifecycle, error-aware acknowledgments, terminal/transient retry classification and real dead-letter disposition rather than merely deleting on max attempts. |
| 10.12 | `LocalDatabaseEngine.swift:37–49`; `ClientLocalPersistenceStores.swift` RMW blocks enumerated below [engine][local-engine] [stores][all-stores] | Actor isolation serializes individual reads/writes, not the read→modify→write operation split by awaits. Concurrent enqueues/prunes/acknowledgments can overwrite each other's collection state. Add a no-suspension collection mutation boundary in the existing engine, then migrate every RMW caller and perform retention within that mutation. Atomic file rename alone does not prevent lost updates. |

### Ordered implementation instructions

1. **Keep inactive caching inactive.** Record explicit disabled state at the controller/composition root. Preserve `viewerID == userID` before the service/cache. Do not add viewer keys to an owner-only cache merely to satisfy a future-mode concern; target ID plus a clearly owner-only projection namespace is sufficient when authorization is rechecked. Add viewer/scope/policy revision where the value genuinely varies by viewer. Bump schema/version namespaces if DTO shape changes; old numeric-default snapshots must not decode as newly meaningful projections.
2. **Define each key's stored value and context before its first consumer.** For owner profile, distinguish identity facts from fast-changing derived metrics and unsigned media reference. For feed, include viewer, pagination/cursor/filter and relevant content/permission version. For search, use canonical structured query context with viewer/visibility scope and filters; underscore replacement must not be a canonical encoding because “a b” and “a_b” collide. For group membership, distinguish group-wide membership facts from “this viewer can access/join” decisions; only the latter requires viewer scope. Do not implement these currently unused caches now.
3. **Choose one media/cache approach and update all 10.4–10.6 blocks.** Recommended immediate contract: preserve stable media reference/revision, sign on authorized response delivery, and include actual URL expiry. If caching complete DTOs remains necessary, bound cache TTL by identity policy, URL remaining lifetime minus margin and any stricter policy validity. Never reset URL expiry relative to cache-read time. Keep source metadata sufficient to invalidate a replaced photo. Refresh an expired URL once through the app API after authorization; preserve harmless no-photo fallback and avoid infinite refresh on missing/deleted objects. An already issued S3 URL remains usable until expiry unless object/provider access is revoked; client cache deletion cannot revoke it. If immediate privacy revocation is required, document the provider/proxy strategy when that feature is built.
4. **Connect authoritative writes to invalidation as those writes activate.** Existing owner identity comes from Auth `User`; a Profile model mutation alone cannot refresh changed `User.displayName`, `bio`, `accountType` or `profilePhotoKey`. In the existing identity-edit/signup continuation work, after a successful committed mutation increment the chosen projection revision/invalidate the exact profile key; trigger owner refresh after confirmed save. For block/private/account deletion/restriction, enforce current permissions on every relevant read/action and invalidate policy-scoped projections. Do not rely on an hour or fifteen minutes of TTL for a revocation promise. Retain owner-only access; implement shared server policy only when adding the first non-owner/content journey. Feed/search/messages/notifications currently lack an active demonstrated consumer to retrofit.
5. **Respect local storage's actual activation.** `ObservabilityCenter.swift:37–53` creates the local feature snapshot store, but the only active snapshot writer is `DiagnosticsCenter.swift:34–40`; its callers are `ObservabilityDeliveryDiagnostics.swift:60–69, 83–91, 114–123, 137–145` and use telemetry/crash delivery keys with redacted counts/reasons. There are no production snapshot read consumers and no `OfflineQueueCoordinator` construction/replay calls. Therefore do not assert stored profile data currently crosses accounts. Keep diagnostic retention separate from user-private caches; do not purge pending revocations or required security evidence indiscriminately on logout.
6. **Before private snapshot/queue activation, make ownership explicit end to end.** Introduce owner/scope in 10.9–10.10 records/protocols, use owner+feature identity for replacement/read/removal, and scope due-operations queries. Legacy records with unknown ownership must never be replayed under a newly signed-in user; expire/quarantine them under a documented migration. Enqueue immutable operation intent plus its originating identity and stable idempotency key, not bearer tokens. Acknowledgment, retry metadata reconstruction and persisted→in-memory mapping must preserve all scope/idempotency fields. Validate scope immediately before and after awaited replay handling; coordinate category 4's generation cancellation. On logout/account replacement, clear/quarantine only the old user's private snapshot and in-memory fallback state before enabling the next user's reads/replays.
7. **Make reads enforce lifetime and make queue outcomes durable.** At 10.9 reject records whose explicit expiry is at/before the injected current time or exceed max age, even if no write triggered prune. At 10.10 filter expired queued intent before execution. At 10.11 report enqueue fallback as non-durable, not safely persisted; propagate failed acknowledgments and retain server idempotency across replay. Coalesce replay passes or claim each item so async actor reentrancy cannot double-run it. Do not retry permanent permission/validation failures as if every error were transient. A true dead-letter state retains the bounded failure/intent metadata required by product recovery; `markSucceeded` plus dead-letter telemetry alone is not a durable dead-letter queue. These edits belong to existing D11/D12 only when queue activation is actually in scope.
8. **Repair every affected collection mutation at the existing engine boundary.** In `ClientLocalPersistenceStores.swift`, migrate telemetry outbox `86–91, 111–139`; breadcrumbs `151–167`; feature snapshots `179–184, 195–207`; retry records `219–224, 237–271`; crash reports `364–369, 380–410`. Each currently loads a collection, modifies locally, then awaits a separate write, with prune often adding another competing RMW cycle. Do one serialized read/transform/prune/write per mutation in `LocalDatabaseEngine`, preserving read errors rather than overwriting malformed collections with empty arrays. This is a confirmed concurrency design gap; lost data requires interleaving to demonstrate. Avoid adding a new database or generic repository framework just for the repair.
9. **Verify before activation.** Tests: owner requests against another user return 403 even with a seeded cache; unknown/deleted user cannot be restored from stale data; schema-version change misses old cache; query-key collision examples differ; owner/public/policy-specific projections cannot alias; zero/negative/nonfinite TTL never caches and Redis/memory agree on expiration boundary; photo URL near expiry is not returned as fresh, refresh updates an already-open expanded avatar, replacement/deletion does not keep the old URL; transient cache failure still returns DB truth. Local tests: expired snapshot read without intervening save is a miss; A→logout→B cannot read/replay A-owned data; unknown-owner legacy items never execute; canceled late write cannot recreate a purged private snapshot; concurrent enqueues and enqueue-vs-ack/prune preserve all unrelated records; two replay triggers execute each claimed idempotent operation once; failed removal is not reported as durable success. Existing diagnostics continue to work without indiscriminate account purges.

### Source links

[owner-service]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Profiles/Services/ProfileOwnerService.swift#L66-L81
[owner-result]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Profiles/Services/ProfileOwnerService.swift#L83-L96
[owner-dto]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Profiles/Controllers/OwnerProfileController.swift#L68-L96
[owner-controller]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Profiles/Controllers/OwnerProfileController.swift#L31-L54
[metrics-model]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Profiles/Models/ProfileMetrics.swift#L17-L78
[metrics-migration]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Profiles/Migrations/CreateProfileMetrics.swift#L9-L25
[client-dto]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Profile/DTOs/ProfileOwnerResponseDTO.swift#L23-L76
[snapshot]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Core/ProfileOwnerSnapshot.swift#L59-L71
[interactor]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerInteractor.swift#L58-L100
[roles]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Domain/Common/CreatorRole.swift#L44-L48
[tabs]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Core/ProfileTab.swift#L42-L49
[viewstate]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerViewState.swift#L13-L68
[presenter]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerPresenter.swift#L41-L126
[profile-view]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerView.swift#L67-L174
[assembly]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/DependencyInjection/Assembly/Profiles/ProfileAssembly.swift#L64-L98
[shell]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/MainTabs/MainTabShellView.swift#L150-L155
[header]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Components/ProfileHeaderView.swift#L80-L132
[ring]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Components/ProfileScoreRing.swift#L19-L64
[owner-cache]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Profiles/Services/ProfileOwnerService.swift#L45-L60
[cache-keys]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Cache/CachePort.swift#L10-L20
[cache-plan]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/profile_system_build_plan.md#L382-L409
[storage-port]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Storage/StorageService.swift#L43-L49
[signed-read]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Storage/S3StorageService.swift#L161-L175
[local-read]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Storage/LocalStorageService.swift#L102-L108
[owner-media]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Profiles/Services/ProfileOwnerService.swift#L117-L133
[avatar]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Components/ProfileAvatarView.swift#L16-L39
[expanded]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Components/ExpandedProfileAvatarView.swift#L53-L67
[profile-model]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Profiles/Models/Profile.swift#L16-L47
[profile-migration]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Profiles/Migrations/CreateProfile.swift#L10-L17
[memory-cache]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Cache/InMemoryCacheService.swift#L4-L37
[redis-cache]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Cache/RedisCacheService.swift#L14-L40
[snapshot-record]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/LoggingTracking/PersistentTelemetryStores.swift#L60-L102
[snapshot-store]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift#L179-L207
[retry-record]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/Errors/PersistentErrorStores.swift#L3-L31
[queue-contract]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/Storage/OfflineQueue.swift#L10-L42
[queue-adapter]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift#L283-L352
[queue-coordinator]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/OfflineQueue/OfflineQueueCoordinator.swift#L26-L59
[local-engine]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Storage/LocalDatabaseEngine.swift#L37-L49
[all-stores]: https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift#L78-L450


## 11. Make offered behavior honest

Scope: nonempty implementations at commit `4a569604a60fb397b98628df491a559f1354fd07`. “Before activation” below means there is a concrete misleading implementation, but it is not currently the shell destination. Do not create a new slice merely to activate it. No replacement code is proposed here.

### 11.1 Gate currently enabled actions that have no delivered operation

**Change blocks:** [ios-app/Muses3/Application/MainTabs/MainTabShellView.swift:90–94](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/MainTabs/MainTabShellView.swift#L90-L94), [ios-app/Muses3/Application/MainTabs/BottomNavBarView.swift:42–55](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/MainTabs/BottomNavBarView.swift#L42-L55), [ios-app/Muses3/Application/MainTabs/MainTabShellView.swift:145–165](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/MainTabs/MainTabShellView.swift#L145-L165), [ios-app/Muses3/Application/AppRoot/FeatureSurfacePlaceholderViews.swift:7–46](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/AppRoot/FeatureSurfacePlaceholderViews.swift#L7-L46).

1. The plus button invokes an empty closure. Make availability an explicit input from the shell: until publishing is in scope, disable it or show a clear unavailable result. Preserve its accessibility label and disabled state; do not emit “publish completed” telemetry.
2. Classify the actual tab/sidebar routes in the existing activation map. The four tabs are placeholders; profile is the live assembly; the nine remaining sidebar destinations are placeholders. The remedy is truthful capability presentation, not implementing all of them now.
3. When a destination activates, replace that particular switch case with its existing assembly. Verify its interactor/service is reached from the actual shell, rather than testing a disconnected standalone view.
4. Verify every enabled CTA has an observable outcome; unavailable destinations remain visibly unavailable. Owner/profile Phase 1 owns shell wiring; the publish/feed slice owns the plus operation.

**Related routes that must use public-profile behavior before they can be offered for arbitrary creators:** [ios-app/Muses3/Application/AppRoot/AppRootView.swift:78–86](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/AppRoot/AppRootView.swift#L78-L86), [ios-app/Muses3/Features/Explore/ExploreRouter.swift:23–25](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Explore/ExploreRouter.swift#L23-L25), [ios-app/Muses3/Features/Feed/FeedRouter.swift:29–31](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Feed/FeedRouter.swift#L29-L31). All currently lead to the owner assembly. Keep owner routing restricted to the signed-in identity; when general profile navigation activates, dispatch by server-authorized projection rather than treating another creator as the owner. The current server IDOR rejection is a safeguard to retain, not a reason to refresh credentials.

### 11.2 Settings must report persisted state or unsupported capability

**All concrete blocks:** [ios-app/Muses3/Features/Settings/SettingsInteractor.swift:10–15](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Settings/SettingsInteractor.swift#L10-L15), `SettingsInteractor.swift:28-42` (default read and all three successful no-op writes), [ios-app/Muses3/Features/Settings/SettingsPresenter.swift:25–26](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Settings/SettingsPresenter.swift#L25-L26), `SettingsPresenter.swift:39-51`, `69-90`, [ios-app/Muses3/Features/Settings/SettingsEntity.swift:12–23](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Settings/SettingsEntity.swift#L12-L23). The shell currently selects a placeholder at `MainTabShellView.swift:162`; source search finds no construction of SettingsPresenter/Interactor in production DI. These are preactivation defects, not proof a current settings screen saves false preferences.

1. Define availability separately from the loaded settings value. `.defaultState` may seed previews/UI, but must not represent a successful server read.
2. Until a write exists, each of `updateNotifications`, `updateAnalyticsOptOut`, and `updatePrivacyMode` must return an explicit unsupported failure. Specify that contract in `SettingsInteracting`; do not pretend a Void success is persisted.
3. When Settings is actually selected for delivery, add the narrow settings API/read/write path in that owning slice. Derive the user from validated auth, validate permission/settings values on the server, persist, then return the authoritative saved value. No broad settings framework is needed beforehand.
4. Update presenter handlers to reflect the saved returned value and retain/revert the previous value on failure. The current handlers await writes but never update `settings`; concurrent load/write responses also need a request/version rule so a stale load cannot replace a newer saved value.
5. Exercise write→fresh read→relaunch; unsupported, failed and pending writes must remain distinguishable from a saved preference. Logout at `SettingsInteractor.swift:44-46` must delegate to category 5’s single logout operation.

**Opt-out integration blocks:** [ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/PrivacyAwareEventFilter.swift:11–33](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/PrivacyAwareEventFilter.swift#L11-L33), [ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/AnalyticsEngine.swift:41–55](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/AnalyticsEngine.swift#L41-L55), [ios-app/Muses3/PlatformCore/LoggingTracking/ObservabilityCenter.swift:54–62](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/LoggingTracking/ObservabilityCenter.swift#L54-L62). The current privacy filter redacts/classifies; it does not read a user opt-out. On activation, inject persisted user consent into the existing analytics acceptance/delivery policy, define which essential diagnostics remain allowed, and decide what happens to already queued optional analytics. Verify an acknowledged opt-out affects both subsequent enqueue and pending delivery according to that declared policy. Do not equate classification filtering with consent enforcement.

### 11.3 Discovery must distinguish unsupported from actual zero results

**Blocks:** [ios-app/Muses3/Features/Explore/ExploreInteractor.swift:10–18](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Explore/ExploreInteractor.swift#L10-L18), `32-43`; [ios-app/Muses3/Features/Explore/ExploreEntity.swift:12–19](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Explore/ExploreEntity.swift#L12-L19), `47-50`; [ios-app/Muses3/Features/Explore/ExplorePresenter.swift:48–64](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Explore/ExplorePresenter.swift#L48-L64), `76-109`.

1. Replace both unconditional empty-result successes (`search` and `loadFeaturedCreators`) with unsupported outcomes until the endpoint is implemented. Do not treat the valid empty array as an error once a real endpoint exists.
2. Add explicit unavailable/empty/loaded/failed state to the existing feature contract when activated. Keep trimmed/canonical query validation consistent with the server; use `SearchQuery.text`, not the unnormalized input, for the eventual request.
3. Fix the presenter’s response ordering before real requests activate: cancel and/or generation-tag both featured and search loads. An older search can currently assign results after a newer query; featured loads are untracked Tasks and can overwrite search results. Suppress stale/cancelled assignments and ensure the loading flag belongs to the latest request.
4. For short queries, explicitly clear/restore the appropriate featured state rather than silently retaining unrelated prior results through the current invalid-query catch.
5. Verify query A completing after B, clear query while a search is in flight, featured response arriving during search, cancellation, unavailable capability, and genuine zero-result success. This belongs in existing Explore/Search delivery, not an additional architecture slice.

### 11.4 Empty method bodies in nonempty routers: classify by real caller

| Blocks | Ordered remedy |
|---|---|
| [ios-app/Muses3/Features/Explore/ExploreRouter.swift:27–29](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Explore/ExploreRouter.swift#L27-L29) | Gate dedicated search navigation until the corresponding AppRoute/destination exists; then wire this method and its test in the existing Search work. |
| [ios-app/Muses3/Features/Feed/FeedRouter.swift:25–27](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Feed/FeedRouter.swift#L25-L27), `33-35` | Gate post-detail/comments actions until their existing feature routes work. When activated, add typed route identifiers, destination DI and invalid-target handling together. |
| [ios-app/Muses3/Features/Settings/SettingsRouter.swift:27–41](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Settings/SettingsRouter.swift#L27-L41) | All four methods—notifications, privacy, analytics, account center—need explicit unsupported capability or actual destination wiring when Settings activates. Do not silently return from an enabled navigation action. |
| [ios-app/Muses3/Application/Sidebar/SidebarRouter.swift:13–23](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Sidebar/SidebarRouter.swift#L13-L23) | Current sidebar navigation uses MainTabShellPresenter, not this optional full-screen hook. Keep explicitly unused or retire after a reference check; do not create a second sidebar routing authority. |
| [ios-app/Muses3/Features/Authentication/Login/LoginRouter.swift:44–52](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Login/LoginRouter.swift#L44-L52) | These two legacy methods are not the active button paths: [ios-app/Muses3/Features/Authentication/Login/LoginPresenter.swift:258–265](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Login/LoginPresenter.swift#L258-L265) pushes signup and forgot-password placeholder directly. Mark unused/retire after checking references; preserve the working signup route. |
| [ios-app/Muses3/Features/Authentication/PhoneVerification/PhoneVerificationRouter.swift:28–30](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/PhoneVerification/PhoneVerificationRouter.swift#L28-L30) | Intentional session-driven hook; no behavioral implementation is required merely because the method is empty. Preserve single root-routing ownership. |

The enabled forgot-password button currently ends at [ios-app/Muses3/Application/AppRoot/AppRootView.swift:122–128](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/AppRoot/AppRootView.swift#L122-L128). Keep its unsupported status explicit and avoid claiming password-reset delivery. Implement the existing recovery journey only when selected; do not build a second auth coordinator.

### 11.5 Reachable owner-profile actions must match delivered capability

**Blocks:** [ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerView.swift:46–59](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerView.swift#L46-L59), `82-89`, `186-217`; [ios-app/Muses3/Features/Profiles/Views/EditProfileView/EditProfileView.swift:23–57](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Views/EditProfileView/EditProfileView.swift#L23-L57); [ios-app/Muses3/Features/Profiles/Views/UserRelationshipsView/UserRelationshipsView.swift:32–47](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Views/UserRelationshipsView/UserRelationshipsView.swift#L32-L47); [ios-app/Muses3/Features/Profiles/Components/ProfileHeaderView.swift:53–73](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Components/ProfileHeaderView.swift#L53-L73), `138-143`.

1. Editing and relationships currently open explicit “coming soon” sheets; content tabs show promised future content. Gate only unsupported actions or label them clearly. These are nonempty reachable placeholders, not evidence of existing persistence.
2. In profile Phase 7, wire identity editing independently of future moodboard/shop functionality. “Done” currently dismisses; when a save is offered, keep it pending until the authoritative write succeeds, preserve the sheet on failure, then refetch/update the owner projection and invalidate its cache.
3. In Phase 5, replace relationships text with an authorized paginated read and tested action flow; in Phase 6 replace only the content types actually delivered. Do not require all seven tabs before the first content journey is usable.
4. Share currently generates `https://musesapp.com/@username`; no source establishes the destination/AASA deployment. Gate sharing until the URL actually resolves to the correct public profile and cannot expose owner-only projection data. Build URL path components safely; remove the unrelated homepage fallback as a false-success destination. Test the shared URL from another user and from a browser without an app session.

### 11.6 Audit helpers are not business operations

**Blocks:** [server/Sources/MusesServer/Modules/Settings/Services/SettingsService.swift:4–25](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Settings/Services/SettingsService.swift#L4-L25), [server/Sources/MusesServer/Modules/Moderation/Services/ModerationService.swift:4–32](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Moderation/Services/ModerationService.swift#L4-L32), [server/Sources/MusesServer/Modules/Commerce/Purchases/Services/PurchaseService.swift:4–31](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Commerce/Purchases/Services/PurchaseService.swift#L4-L31). They record audit descriptors; source search finds no active production call sites. Retain as explicitly named audit helpers or clarify their comments. When a business mutation is activated, derive actor identity from auth, validate and commit the actual change first, and record an outcome consistent with that commit. For moderation, a nil actor currently becomes `staff` at line 24: require explicit trusted actor kind rather than inferring staff privilege from missing identity. Verify failed/rolled-back business writes cannot emit misleading success records. Do not implement purchases merely because this helper exists.

### 11.7 Update gate must have an actionable update destination

**Blocks:** [ios-app/Muses3/Application/Lifecycle/AppVersionGateService.swift:49–57](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Lifecycle/AppVersionGateService.swift#L49-L57), `61-87`; [server/Sources/MusesServer/Core/Config/AppConfig+System.swift:5–14](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Core/Config/AppConfig%2BSystem.swift#L5-L14), [server/Sources/MusesServer/Modules/System/Controllers/SystemController.swift:9–14](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/System/Controllers/SystemController.swift#L9-L14).

1. Replace placeholder App Store ID `0000000000` with a validated release-configured destination before enabling force-update. Handle inability to open it visibly without making the app unusable.
2. Strictly validate version components; the existing `compactMap` silently drops invalid pieces. Treat malformed server versions as a bad manifest and retain the documented fail-open policy.
3. Validate server minimum/latest relationship and release update configuration together. Verify valid numeric version comparisons, malformed/empty/prerelease values according to the chosen format, missing store URL, offline startup and unsupported installed version. No new versioning infrastructure is required.

## 12. Clarify ownership, fix evidence checks, and enforce completion

### 12.1 Repair the active telemetry operations authorization boundary first

**Confirmed source-level defect:** [server/Sources/MusesServer/Bootstrap/routes.swift:15–19](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Bootstrap/routes.swift#L15-L19) mounts the entire TelemetryController under public routes. [server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryController.swift:118–152](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryController.swift#L118-L152) registers operations reads and mutations on the same unguarded group. [server/Sources/MusesServer/Middleware/JWTMiddleware.swift:145–152](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Middleware/JWTMiddleware.swift#L145-L152) passes requests with no bearer token onward. [server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryOperationsRouteSupport.swift:79–92](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryOperationsRouteSupport.swift#L79-L92), `121-270` delegate to a database reporter without an authorization guard. This is stronger evidence than the previous scorecard’s generic route-drift concern; production network reachability/exploitation was not tested.

1. Split registration within the existing controller into intentionally public catalog/ingestion routes and guarded operations routes; reuse AuthGuardMiddleware plus existing PermissionMiddleware in enforce mode. Define read vs mutation permissions in the existing RBAC seed/migration policy; do not use display/account roles as permissions.
2. Apply a read permission to every GET suffix below and an appropriate mutation permission to every POST suffix. The full current `/telemetry/operations/` surface is:

| GET suffixes (all currently registered at controller lines 120–146) | POST suffixes |
|---|---|
| `summary`, `release-health`, `dashboard`, `alerts/triggers`, `error-fingerprints`, `security-incidents`, `user-error-cases`, `catalog/events`, `catalog/error-codes`, `abuse-signals`, `audit-logs`, `request-traces`, `client-crash-reports`, `security-incidents/:incidentID/timeline`, `client-diagnostic-snapshots`, `performance-metrics`, `analytics-event-facts`, `analytics-session-facts`, `analytics-funnel-steps`, `experiment-assignments`, `request-spans`, `release-error-budgets` | `alerts/triggers/:triggerID/acknowledge` (124), `error-fingerprints/:fingerprintID/status` (126), `security-incidents/:incidentID/resolve` (128), `user-error-cases/:caseID/resolve` (130), `abuse-signals/:signalID/action` (134), `alerts/evaluate` (147) |

3. Preserve public `GET /telemetry/catalog`; preserve intentionally public POST `/telemetry/events`, `/events/batch`, `/errors`, `/errors/batch`, `/performance` under their ingestion validation/rate policy. Do not blanket-authenticate all telemetry and break launch-time anonymous diagnostics.
4. Remove client-authored operator identity as authority: DTOs at [server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryController.swift:93–104](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryController.swift#L93-L104) accept `acknowledgedBy`, `changedBy`, `resolvedBy`; support methods at `TelemetryOperationsRouteSupport.swift:142-178` pass them to writes. Derive these values from the authenticated actor; either remove legacy request fields or treat them as non-authoritative compatibility input. Ensure user-case resolution, abuse actions and evaluate-alert writes also have server-authored audit identity.
5. Bound query workloads at `TelemetryOperationsRouteSupport.swift:94-104`: `limit` has only a minimum and `windowHours` has no maximum/overflow validation. Set explicit bounded defaults/ceilings or reject excessive values; all list support methods at `138-265` share this fix.
6. Extend existing [server/Tests/MusesServerTests/TelemetryOperationsRouteTests.swift:1–923](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Tests/MusesServerTests/TelemetryOperationsRouteTests.swift#L1-L923) and production-composition route tests: anonymous→401, authenticated without permission→403, read-only operator→GET allowed/POST denied, permitted operator→success, forged body identity ignored, bounded query limits, public catalog/ingestion still usable. Current tests register the controller directly and expect anonymous success; update fixtures rather than only adding an isolated guard test.

### 12.2 Declare the actual active route/middleware map

**Source blocks:** [server/Sources/MusesServer/Bootstrap/routes.swift:4–27](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Bootstrap/routes.swift#L4-L27), [server/Sources/MusesServer/Modules/Auth/Controllers/AuthController.swift:19–44](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Controllers/AuthController.swift#L19-L44), [server/Sources/MusesServer/Modules/Operations/Routes/operationsRoutes.swift:3–8](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Operations/Routes/operationsRoutes.swift#L3-L8), [server/Sources/MusesServer/Modules/Compliance/Routes/complianceRoutes.swift:3–5](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Compliance/Routes/complianceRoutes.swift#L3-L5), [server/Sources/MusesServer/Modules/Profiles/Routes/profileRoutes.swift:3–6](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Profiles/Routes/profileRoutes.swift#L3-L6), [server/Sources/MusesServer/Modules/Health/Controllers/HealthController.swift:5–7](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Health/Controllers/HealthController.swift#L5-L7).

Maintain a short executable expectation list, not another roadmap: public root/hello; public `/system/version-gate`, `/health`, `/readiness`; public auth login/verify/resend/refresh plus twelve signup operations; protected auth GET sessions and POST sessions/revoke/revoke-others/revoke-all/logout/device-token; media’s presign and dev routes with category 8’s environment/capability controls; telemetry split above; authenticated owner GET `/profiles/:userID/owner` with explicit viewer==target check; authenticated incidents routes plus `incident.manage`; deployments routes plus `deployment.manage`; compliance status/evidence/retention run/dry-run plus `compliance.view`. Record actual path prefixes from controllers: incident/deployment controllers expose `/incidents` and `/deployments`, not `/operations/...`.

**Readiness semantics:** [server/Sources/MusesServer/Modules/Health/Controllers/HealthController.swift:15–35](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Health/Controllers/HealthController.swift#L15-L35) couples readiness to user/role/permission counts and returns raw database errors on a public endpoint. Replace counts with the minimal dependencies readiness truly promises, keep public failure responses stable/redacted, and retain detailed errors in server logs. Verify DB failure returns safe 503 without raw SQL/provider text; do not move a universal repository into health merely to hide the query.

Check global middleware ordering in [server/Sources/MusesServer/Bootstrap/configure.swift:25–43](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Bootstrap/configure.swift#L25-L43) while adding full-composition tests: comments prescribe request ID/error wrapper placement but registration starts with CORS/rate/auth. Verify actual Vapor wrapping order with a rate/auth failure test before changing it. Ensure those errors receive stable JSON and correlation; do not claim middleware ordering defects solely from comment order.

### 12.3 Fix contract checks to measure runtime facts

**Blocks:** [ios-app/Muses3/Domain/Contracts/BackendSchemaSpec.swift:17–43](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Domain/Contracts/BackendSchemaSpec.swift#L17-L43), [tools/phase_a/check_auth_endpoint_parity.py:24–58](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/phase_a/check_auth_endpoint_parity.py#L24-L58), `65-89`, [tools/phase_a/check_route_group_parity.py:26–36](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/phase_a/check_route_group_parity.py#L26-L36), `43-67`, [tools/phase_a/check_contract_authority.py:1–45](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/phase_a/check_contract_authority.py#L1-L45).

1. Keep `requiredAuthEndpoints` explicitly a minimum-set contract if that is its intended meaning. The current checker treats it as an exhaustive equality set. Add separate full-runtime inventory/auth expectations rather than falsely requiring every server endpoint for onboarding.
2. Replace the auth regex `auth.post` with runtime method/path assertions. Current registration uses `publicAuth.post` and `protectedAuth.*`; the script reports zero server endpoints even though the methods exist.
3. Replace route-group inference from directly registered controller names with the actual mounted routes, including helper-mounted health, profiles, incidents, deployments and compliance. Controller name is not a reliable URL prefix.
4. Check DTO behavior with encoded fixtures and actual routes, not just string presence. Preserve the passing contract-authority check as declaration-presence evidence only.
5. Keep small parser fixtures only if a transitional source check remains; cover aliases/helper registration/comments and fail with an explicit unsupported-parse diagnostic rather than a false runtime claim.

### 12.4 Repair stale governance source paths instead of creating more ledgers

**All detected executable path blocks:** [tools/phase_a/phase_a_policy.py:43–82](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/phase_a/phase_a_policy.py#L43-L82); [tools/phase_a/phase_a_status_dashboard.py:19–19](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/phase_a/phase_a_status_dashboard.py#L19-L19), `43-46`; [tools/phase_a/generate_convergence_report.py:20–22](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/phase_a/generate_convergence_report.py#L20-L22); [tools/phase_a/run_phase_a_session.py:26–28](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/phase_a/run_phase_a_session.py#L26-L28), `55-94`; [tools/phase_a/check_auth_checklist_integrity.py:395–400](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/phase_a/check_auth_checklist_integrity.py#L395-L400); [tools/observability/phase_closure_contract.py:9–9](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/observability/phase_closure_contract.py#L9-L9); [tools/observability/check_phase_manifest_reconciliation.py:41–41](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/observability/check_phase_manifest_reconciliation.py#L41-L41); [tools/observability/check_phase_evidence_expectations.py:28–28](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/observability/check_phase_evidence_expectations.py#L28-L28), `91`, `125`; [tools/observability/render_phase_closure_report.py:18–18](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/observability/render_phase_closure_report.py#L18-L18); [tools/observability/phase_closure_rules.py:73–73](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/observability/phase_closure_rules.py#L73-L73); [.github/workflows/ci.yml:73–76](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/.github/workflows/ci.yml#L73-L76).

1. Change moved-doc references to their actual current `docs/architecture`, `docs/telemetry`, and `docs/auth` paths. Preflight currently requires five missing paths; dashboard requires missing `docs/phase-a-progress.md`. Three historical Phase A ledgers are absent altogether: do not fabricate completion history. Retire those historical requirements or point the tools to the selected current execution ledger with a compatible contract.
2. Reconcile runner/report outputs with that same ledger choice. Update its generated instructions at runner lines 55–94, README lines 27–28/60/153/218, and roadmap references at [docs/architecture/structural-architecture-roadmap.md:136–141](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/docs/architecture/structural-architecture-roadmap.md#L136-L141), `184-189`; avoid regenerating an obsolete stop line every CI run.
3. Use `docs/telemetry/telemetry-phase-closure-report.md` consistently in renderer/default command, workflow regeneration and diff. Update fixtures in `tools/observability/tests/test_phase_closure_tools.py:15` and `test_phase_closure_assessment.py:15` only where they purport to represent actual repository paths; synthetic path-independent test data need not change cosmetically.
4. Run each existing checker after correction. No application-code work is authorized by these old Markdown instructions; they are evidence/configuration being repaired under the user’s request.

### 12.5 Make migration evidence declaration-aware

**Blocks:** [tools/phase_a/check_migration_parity.py:52–60](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/phase_a/check_migration_parity.py#L52-L60), `80-85`; [tools/phase_a/migration_policy_allowlist.txt:15–17](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/phase_a/migration_policy_allowlist.txt#L15-L17); [server/Sources/MusesServer/Bootstrap/configure.swift:93–127](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Bootstrap/configure.swift#L93-L127).

The current check counts file stems, not executable Migration declarations. It reports five inert unclassified files and stale `CreateProfileLink`; this does not justify activating their tables. Count concrete migrations/declarations or explicitly classify non-implementations separately; retain fail-on-unregistered-real-migration. Remove the nonexistent deferral and report registered/deferred overlap (`CreateProfile`, `CreateProfileTabPreference` are both registered and allowlisted). Verify every active migration has one ordered registration, no missing schema, and no retired name treated as future work. This is checker bookkeeping, not empty-file cleanup.

### 12.6 Establish an actual iOS test target and CI evidence

**Project blocks:** [ios-app/Muses3.xcodeproj/project.pbxproj:191–199](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3.xcodeproj/project.pbxproj#L191-L199), `232-255`, `287-289`, `435-465`, `469-499`. There is only the `Muses3` application target; no XCTest target is declared. The tracked scheme-management plist is not a tracked shared `.xcscheme`. Existing tests are at `ios-app/Muses3Tests/PlatformCore/LoggingTracking/{AnalyticsEngineTests,TelemetryCatalogParityTests}.swift` and `ios-app/Muses3/Tests/Unit/TelemetryDeliveryConfigurationTests.swift:1-38`. The last file sits inside the app’s synchronized source tree and uses `@testable import Muses3`; it needs explicit test-only membership, not accidental app compilation.

1. Add a proper unit-test target with app-host/test dependency and source membership; include the existing tests there. Exclude test-only files from the application target. This changes project wiring, not test implementation.
2. Commit a shared app/test scheme and verify the resulting targets/schemes with Xcode’s listing on a Mac. Select a runner/Xcode supporting the actual iOS 26.0 deployment target, project objectVersion 77 and current SDK. Do not guess an old simulator destination.
3. Add macOS simulator build/test to [.github/workflows/ci.yml:78–98](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/.github/workflows/ci.yml#L78-L98), alongside the current Linux server job. Run the auth/session/profile behavior tests added by the other categories, capture result bundles, and fail CI on compilation or test failure.
4. Fix default-branch push filters in [.github/workflows/ci.yml:5–8](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/.github/workflows/ci.yml#L5-L8) and [.github/workflows/phase-a-guardrails.yml:14–26](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/.github/workflows/phase-a-guardrails.yml#L14-L26): current default is `Main/11-13-26`. Keep appropriate PR coverage. Path-filter choices at guardrails lines 5–13/18–26 should include files that actually configure those checks after moved-doc repairs.
5. Keep existing fast SQLite server tests; add PostgreSQL-backed transactional cases required by category 7 in the current server test job. Production uses Postgres (`configure.swift:52-87`); an in-memory SQLite result does not prove Postgres row locking.

### 12.7 Resolve ownership/documentation contradictions in existing files

**Blocks to reconcile:** [docs/architecture/module-dependency-graph.md:6–37](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/docs/architecture/module-dependency-graph.md#L6-L37), `43-70`; [profile_system_build_plan.md:359–377](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/profile_system_build_plan.md#L359-L377), `438-457`, `780-1217`, `1297-1307`, `1362-1414`, `1504-1512`; [ios-app/Muses3/Domain/Base/BaseInteractor.swift:3–10](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Domain/Base/BaseInteractor.swift#L3-L10); [server/Sources/MusesServer/Modules/SharedDomain/Repositories/UserRepository.swift:5–15](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/SharedDomain/Repositories/UserRepository.swift#L5-L15), [server/Sources/MusesServer/Modules/SharedDomain/Repositories/FluentUserRepository.swift:4–35](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/SharedDomain/Repositories/FluentUserRepository.swift#L4-L35); [docs/auth/AUTH_IMPLEMENTATION_CHECKLIST.md:5–11](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/docs/auth/AUTH_IMPLEMENTATION_CHECKLIST.md#L5-L11), `60-74`, `87-92`; [docs/ai/ai-feature-delivery-framework.md:165–176](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/docs/ai/ai-feature-delivery-framework.md#L165-L176).

1. Replace Auth↔Profiles plus “no cycles” and direct feature arrows plus “no direct feature imports” with a directed allowed-dependency table. Separate compile dependencies, runtime contracts, migrations and reporting reads. SharedDomain is an allowed contract seam, not permission for arbitrary table access.
2. Make direct Fluent service reads an explicit pragmatic policy for current implementation. Introduce a narrow read port only for a demonstrated cross-domain dependency. The unused repository’s record lacks owner-profile fields and lives in SharedDomain, not Auth. Do not mandate a generic repository around every query.
3. Correct the BaseInteractor comment claiming utilities; the class only initializes. Replace mandatory inheritance statements in the plan with actual lifecycle/behavior contracts. Preserve useful BasePresenter behavior. Superclass uniformity is not a correctness gate.
4. Label root profile-plan checkmarked completion bullets as acceptance targets unless linked evidence proves delivery. Bring the relevant Phase 10 test criteria into Phases 1–9 as each is implemented. Keep Phase 10 for final integrated verification.
5. Pick one active execution ledger. Preserve auth D1–D16 historical completion while linking these concrete regression follow-ups; fix current dashboard’s “active D13 / next None / move to D12” contradiction. Do not reopen every completed auth deliverable or create a slice per finding.
6. Mark the three historical profile plans under `docs/plans/` as superseded and point to the current plan. Their naming blocks `profile_system_build_plan_detailed.txt:185-321,515-567` and `_detailed_v2.txt:185-321,515-567` use singular Profile paths; canonical active locations are `Features/Profiles`, `Modules/Profiles`. Add aliases for Messages/Messaging, SearchDiscovery/Explore/Search, and Commerce/CreatorShop rather than mass-renaming working code.
7. Freeze unrelated Redis/telemetry expansion unless a specific user journey, demonstrated security need or measured operational problem requires it. `RedisRuntimeClient.swift:1-1054` is a responsibility-review signal, not 1054 lines that all require modification.

**Acceptance:** one slice’s UI→protocol→route/auth guard→service→transaction/persistence path can be traced, its failure outcomes are tested, and the ledger links to executed evidence. This fulfills the scorecard concern without another governance framework.

**Review limits and verification performed:** source-level route and DI tracing, all nonempty feature routers/settings/explore implementations, both workflows, Xcode project/scheme files, existing contract/migration tools and their current references were inspected. Existing preflight-doc and status-dashboard commands were executed and failed on the missing historical paths exactly as described; prior route/auth/migration check results were rechecked from saved evidence. No Swift/Xcode runtime builds were available and no production exploit is asserted. Empty/comment-only implementation files were excluded from repair scope.
