# Muses architecture remediation: dependency and breakage impact map

Repository: **KojoIdun/Muses3**. Audited source: **4a569604a60fb397b98628df491a559f1354fd07**. The remote default-branch head was checked through GitHub and still matched this commit when the review began. All source coordinates below point to that immutable snapshot, not the older local `work` checkout.

Companion: [preserved implementation plan](Muses-Architecture-Implementation-Plan.md).

## How to use this map

Start with the change block in the implementation plan. Find it in the coverage appendix, follow its impact ID, then update the complete named chain as one compiling/compatible change. An origin is a proposed edit site. A dependency edge identifies a current consumer, serializer, storage authority, composition root, fixture or operational configuration that can be affected. It does not mean every consumer must duplicate the fix. The symbols shown are current names unless explicitly called proposed.

Each impact record supplies: **origin → named contract → direct/transitive consumers → failure if edited alone → coordinated edits/order → verification**. Compile-time, wire, stored-data, runtime behavior and asynchronous ordering failures are separated in the explanations. Correct behavior after repair is defined by the coordinated contract and verification; a compile pass alone is insufficient.

This is a static dependency review. It does not promise that all possible runtime callers, deployed operator tools, private bucket policies, installed app versions or production data have been observed. No production source was changed, no Swift/Xcode build was available, and no race or exploit is claimed reproduced. Test and rollout checks below are the proof required before calling an implementation safe. Empty files are excluded; inactive features are labeled and must not be activated just to satisfy an audit.

## Corrections and qualifications discovered by tracing dependencies

1. **Username strict-step enforcement needs a coordinated change.** The server's username/check currently advances to password during a debounced availability check, while the client stays on username. An exact username guard alone rejects later normal keystrokes. See A003 for the nonadvancing reservation/check plus explicit commit contract, or its bounded compatibility alternative.
2. **Server and client SignupStep strings intentionally differ.** `moveToStep(named:)` adapts them. Mass-renaming raw values breaks persisted drafts and old clients; see A004.
3. **There is no configured iOS XCTest target.** Existing test source files are not an executable test setup. Historical instructions to use an existing iOS test target require G013's project/scheme/membership repair first.
4. **PermissionMiddleware has a global audit mode.** `.audit` allows unauthenticated/missing-permission work through, and there is no current per-instance enforce argument. Adding the middleware is insufficient without an explicit enforcement policy/configuration. Existing RBAC seeds do not yet create proposed telemetry read/mutate keys. See G009.
5. **Profile has two active assembly callers.** Both shell and full-screen/deep-link paths need new dependency parameters and identity lifecycle. See P005/G002.
6. **Signup completion token fields differ across DTOs.** Server currently requires tokens; client already makes them optional. A receipt-only response need not fail decoding, but the presenter lacks an explicit account-created-needs-login outcome and hardcodes legal version `v1`. See A008/A012/S007.
7. **Storage fail-closed configuration affects compose.** The repository compose starts the server as production but does not supply object-storage configuration. Enforcing the new startup rule without deployment changes can stop the app; see M001.
8. **Media validation cannot assume image tooling exists.** The plan proposes a validation boundary, not an already available server decoder or complete bucket-policy guarantee. Validate supported formats/resources and immutable finalization before accepting media. Local body cap already exists. See M007–M009.
9. **Owner cache and private business replay are inactive.** Their scope rules are activation constraints, not proof of a current cross-account leak. The collection mutation issue does affect active telemetry/crash persistence. See P006/P009–P011.
10. **Actor isolation is part of the syntax dependency.** The app target defaults to MainActor. Newly extracted helpers/DTO conformances and @Sendable closures need an explicit isolation plan, not blanket unchecked Sendable. See G013.
11. **Ordinary login DB errors already propagate.** Only the bounded string-based legacy schema compatibility classifier needs review; see S017.
12. **Historical line ends may include trailing/nonexistent lines.** The preserved plan remains unchanged. Every origin/dependency coordinate in this companion has been checked to exist within the source file; shorter exact blocks here supersede any oversized historical range.

## Coordinated implementation and release units

These are dependency groups within existing slices, not a new product backlog. They identify edits that must be coordinated even if introduced with temporary compatible adapters.

| Unit | Must move together | Safe sequencing / rollback limit |
|---|---|---|
| Error and transport contract | T001–T010, affected feature switches, error catalog, direct-response limiters | Add tolerant decoding and additive fields before requiring new wire values. Keep refresh/logout/external media outside recursive recovery. Rollback must not reinterpret stored error values. |
| Stable session authority | S010–S012, A009–A014, session/family/JWT models and fixtures | Expand schema, deploy associated writes, backfill only provable relationships, deliberately reauthenticate unresolved legacy families, enforce constraints last. Do not roll back revocation enforcement to accept unknown sid. |
| Client credential lifecycle | S001–S008, S013–S016, all adoption callbacks and navigation | Add coherent bundle migration and typed outcomes before removing old storage/readers. Test termination at every migration/write boundary. Never restore stale tokens during rollback. |
| Draft capability and progression | A001–A008, all draft API methods, media presign, Back, legal UI | Deploy context/compatibility deliberately; keep current UUID-only legacy writes from remaining indefinitely. Resolve debounce advancement before exact step enforcement. |
| Account/rotation commit outcome | A009–A014, S007/S010, response DTOs and audit/delivery writers | Required state commits before expected rejection; unexpected failures still roll back. Receipts and ambiguous-success recovery must be understood by clients before response changes. |
| Media operation | M001–M017, A002, P001/P002/P006–P008 | Provision provider first; introduce grants/immutable references with compatible DTOs, then enforce. Keep old referenced objects readable until verified migration; rollback cannot delete committed media. |
| Owner projection | P001–P005, T001/T008, M016/M017 | Update server wire, client DTO, failable domain, view state, header/accessibility and both DI entry paths together. Version cache/persisted projections before reuse. |
| Persistence/replay | P009–P011, T006, S009/S014 | Fix engine mutation across all five stores while preserving collection names/encoding. Scope private records before activation; retain unacknowledged events and revocation intent. |
| Operations boundary | G009/G010 and actual RBAC seed/config/operator clients | Protect all28 operations routes without protecting public ingestion/catalog accidentally. Provision operator permissions first and test audit/enforce configuration. |
| Delivery evidence | G011–G015 and every unit's tests | Repair real target/scheme/default paths; run behavior against actual composition and database dialect. Do not fabricate old ledger history or mark text checks as integration proof. |

```mermaid
flowchart TD
  RBAC[Operations authorization and seeded permissions] --> ROUTE[Runtime route and composed middleware tests]
  ERR[Server errors, headers and domain codes] --> DTO[Compatible client DTO and error decoding]
  DTO --> HTTP[Shared HTTP execution and feature error consumers]
  SID[Stable server Session and family binding] --> TX[Rotation, issuance and revocation transactions]
  TX --> BUNDLE[Authoritative response and coherent client bundle]
  BUNDLE --> REC[Typed recovery, generation and navigation]
  HTTP --> REC
  DRAFT[Draft capability and progression contract] --> UPLOAD[Issued upload and immutable final media]
  UPLOAD --> PROFILE[Owner projection and media lifetime]
  HTTP --> PROFILE
  REC --> PROFILE
  PROFILE --> CACHE[Scoped projections and cache activation gates]
  STORE[Atomic local collection mutations] --> ACK[Durable positive acknowledgement and replay]
  REC --> ACK
  ACK --> CACHE
  CI[Actual XCTest target and Postgres fixtures] --> ROUTE
  CI --> TX
  CI --> PROFILE
```

Arrows show implementation dependencies; tightly coupled producer/consumer changes can need one coordinated commit or an additive compatibility stage. They are not a complete runtime call graph.

## Navigation

- [Category 1 — Shared request execution](#category-1)
- [Category 2 — Error meaning and consumers](#category-2)
- [Category 3 — Session recovery ownership](#category-3)
- [Category 4 — Credential persistence and generation](#category-4)
- [Category 5 — Logout and server revocation](#category-5)
- [Category 6 — Signup validation and progression](#category-6)
- [Category 7 — Transactions, issuance and lost responses](#category-7)
- [Category 8 — Upload and storage lifecycle](#category-8)
- [Category 9 — Profile semantics and presentation](#category-9)
- [Category 10 — Cache, local persistence and replay](#category-10)
- [Category 11 — Offered behavior and navigation](#category-11)
- [Category 12 — Authorization, tooling and completion evidence](#category-12)
- [Coverage appendix — prior response source blocks](#coverage-appendix)
- [Validation and limits](#validation-and-limits)

## Names that must not be treated as interchangeable

| Existing spelling / location | Dependency warning |
|---|---|
| `UsernameReservation.usernameNormalized`, `SignupDraft.usernameNormalized`; DB `username_normalized` | `SignupUsernameCheckResponseDTO.normalizedUsername` is a different property spelling. Do not rename storage to match the response without model/migration/CodingKeys work. A003/A007 cover producer and client assignment. |
| Profile DTO `userID` → JSON `user_id` | Auth/signup DTO `userId` and `draftId` use their actual synthesized or explicit wire contract. Global snake-case/camel-case conversion is not a safe cleanup. Preserve exact CodingKeys and fixture behavior. |
| `ProfileMetrics.followerCount`, `followingCount`, `friendCount` | Owner DTO/snapshot expose `followersCount`, `followingCount`, `friendsCount`. Correct the producer mapping and availability contract; do not assume model and DTO members share names. |
| API error envelope `requestId`/`traceId` | The internal server error envelope uses `requestID`/`traceID`; client CorrelationContext uses its own fields. Decode the actual external envelope, not an internal model inferred from similar names. |
| `selectedRoleJSON` / `accountType` / `CreatorRole` | These are account presentation/type facts. Security `Role`, `UserRole`, permission keys and operator authorization are separate authorities. |
| `draftToken`, `accessToken`, `refreshToken`, pending revocation proof | Four different credential purposes. A draft context must not overwrite account bearer state; logout must not refresh a terminated session. |
| `SignupDraft.profilePhotoUploadKey` / `User.profilePhotoKey` | Pending upload reference and committed user media are different lifecycle stages. A new grant/final-media contract must migrate all promotion/read/cleanup consumers. |
| `profile_photo_url` CodingKey / snapshot `profilePhotoURL` / ExpandedAvatarItem `url` | Adding expiry to only one layer cannot renew an already-copied modal URL. Update the full media-reference path. |
| JWT `sid`, Session row ID, refresh-token row ID, refresh `familyID`, local `AuthSession.sessionID`, local generation | Identity, lineage and asynchronous freshness are different dimensions. Stable server sid must survive rotation; local generation must change on logout/account replacement. |
| Retry `idempotencyKey` versus `featureArea` | Current persisted adapter uses one for the other. Correct both write and reconstruction, plus legacy record migration; do not silently interpret old feature strings as operation idempotency. |
| `ProfileOwnerPhase` and derived `snapshot` / `isRefreshing` / `error` | New cases must update all switches/helpers and the View together; optional stale data alone does not encode authorization. |
| `RBAC_ENFORCEMENT_MODE` and PermissionMiddleware `.audit` / `.enforce` | Existing global audit mode is permissive. Naming a new permission does not create or assign it; enforce behavior and additive RBAC data must be deployed together. |


<a id="category-1"></a>
## Category 1 — Shared request execution

<a id="t001"></a>
### T001 — Bodyless transport changes generic inference and both active API response paths

**Origin blocks:**

- [ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+PrivatePipeline.swift:9–83](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BPrivatePipeline.swift#L9-L83)
- [ios-app/Muses3/Infrastructure/Networking/Core/AuthenticatedAPIClient.swift:14–48](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Core/AuthenticatedAPIClient.swift#L14-L48)

**Current named contracts:** `sendJSONRequest<RequestBody: Encodable, ResponseBody: Decodable>`; `sendEmptySuccessRequest`; `makeRequest`; `requiresAuthorization`; `responseType`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Infrastructure/Networking/VaporAPIClient+Profile.swift:23–164](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/VaporAPIClient%2BProfile.swift#L23-L164) | fetchOwnerProfile(userID:) is the live bodyless consumer and currently bypasses common headers/decoder. |
| [ios-app/Muses3/Infrastructure/Networking/Core/APIClient.swift:20–216](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Core/APIClient.swift#L20-L216) | APIC lient endpoint protocols must stay source-compatible or all concrete conformers/callers must change. |
| [ios-app/Muses3/Infrastructure/Networking/VaporAPIClient.swift:42–80](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/VaporAPIClient.swift#L42-L80) | Injected session/baseURL/tokenStore/JSON coders remain shared dependencies. |

**If changed alone:**

1. Making generic body optional with a bare nil can leave RequestBody uninferable at GET call sites; use an explicit bodyless overload or concrete request-body representation.
2. Moving profile to AuthenticatedAPIClient alone does nothing: no active code constructs that wrapper.
3. Returning only Data prevents consistent header/cooldown handling; decoding 204 as JSON breaks valid empty-success operations.

**Coordinated edits, correct resulting behavior, and order:**

1. Preserve existing endpoint protocols; add bodyless execution at the concrete root and route the actual profile extension through it.
2. Change request construction and expected-response handling as one compiling unit; keep endpoint DTO parsing and safe decoding failure context.
3. Additive over loads permit incremental migration, but remove the duplicated live profile executor after parity is proved.

**Verification required:**

1. Compile all 17 helper calls listed in T002; verify GET nil body, JSON POST encoding, authorized/no-content response, correlation headers and malformed response behavior.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="t002"></a>
### T002 — All17 shared-helper callers must adopt the same explicit request policy

**Origin blocks:**

- [ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+PrivatePipeline.swift:9–42](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BPrivatePipeline.swift#L9-L42)
- [ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+PrivatePipeline.swift:59–64](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BPrivatePipeline.swift#L59-L64)
- [ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+PrivatePipeline.swift:109–130](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BPrivatePipeline.swift#L109-L130)

**Current named contracts:** `requiresAuthorization`; `pathComponents`; `method`; `body`; `responseType`; `featureArea`; `retryCount`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+DeviceToken.swift:6–12](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BDeviceToken.swift#L6-L12) | Actual helper call: preserve argument labels, request/response generic types and endpoint authorization; DeviceToken uses current session, others use public or proposed explicit draft capability. |
| [ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+Login.swift:46–53](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BLogin.swift#L46-L53) | Actual helper call: preserve argument labels, request/response generic types and endpoint authorization; DeviceToken uses current session, others use public or proposed explicit draft capability. |
| [ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+SignupStart.swift:67–74](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BSignupStart.swift#L67-L74) | Actual helper call: preserve argument labels, request/response generic types and endpoint authorization; DeviceToken uses current session, others use public or proposed explicit draft capability. |
| [ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+SignupUsername.swift:41–48](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BSignupUsername.swift#L41-L48) | Actual helper call: preserve argument labels, request/response generic types and endpoint authorization; DeviceToken uses current session, others use public or proposed explicit draft capability. |
| [ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+SignupPassword.swift:40–47](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BSignupPassword.swift#L40-L47) | Actual helper call: preserve argument labels, request/response generic types and endpoint authorization; DeviceToken uses current session, others use public or proposed explicit draft capability. |
| [ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+SignupDisplayName.swift:36–43](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BSignupDisplayName.swift#L36-L43) | Actual helper call: preserve argument labels, request/response generic types and endpoint authorization; DeviceToken uses current session, others use public or proposed explicit draft capability. |
| [ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+SignupLocation.swift:19–26](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BSignupLocation.swift#L19-L26) | Actual helper call: preserve argument labels, request/response generic types and endpoint authorization; DeviceToken uses current session, others use public or proposed explicit draft capability. |
| [ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+SignupRole.swift:21–28](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BSignupRole.swift#L21-L28) | Actual helper call: preserve argument labels, request/response generic types and endpoint authorization; DeviceToken uses current session, others use public or proposed explicit draft capability. |
| [ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+SignupInterests.swift:16–23](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BSignupInterests.swift#L16-L23) | Actual helper call: preserve argument labels, request/response generic types and endpoint authorization; DeviceToken uses current session, others use public or proposed explicit draft capability. |
| [ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+SignupProfilePhoto.swift:15–22](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BSignupProfilePhoto.swift#L15-L22) | Actual helper call: preserve argument labels, request/response generic types and endpoint authorization; DeviceToken uses current session, others use public or proposed explicit draft capability. |
| [ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+SignupGuidelines.swift:18–25](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BSignupGuidelines.swift#L18-L25) | Actual helper call: preserve argument labels, request/response generic types and endpoint authorization; DeviceToken uses current session, others use public or proposed explicit draft capability. |
| [ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+SignupVerification.swift:47–54](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BSignupVerification.swift#L47-L54) | Actual helper call: preserve argument labels, request/response generic types and endpoint authorization; DeviceToken uses current session, others use public or proposed explicit draft capability. |
| [ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+SignupVerification.swift:72–79](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BSignupVerification.swift#L72-L79) | Actual helper call: preserve argument labels, request/response generic types and endpoint authorization; DeviceToken uses current session, others use public or proposed explicit draft capability. |
| [ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+SignupVerification.swift:86–93](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BSignupVerification.swift#L86-L93) | Actual helper call: preserve argument labels, request/response generic types and endpoint authorization; DeviceToken uses current session, others use public or proposed explicit draft capability. |
| [ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+Verification.swift:48–55](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BVerification.swift#L48-L55) | Actual helper call: preserve argument labels, request/response generic types and endpoint authorization; DeviceToken uses current session, others use public or proposed explicit draft capability. |
| [ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+Verification.swift:74–81](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BVerification.swift#L74-L81) | Actual helper call: preserve argument labels, request/response generic types and endpoint authorization; DeviceToken uses current session, others use public or proposed explicit draft capability. |
| [ios-app/Muses3/Infrastructure/Networking/Media/VaporAPIClient+Media.swift:34–52](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Media/VaporAPIClient%2BMedia.swift#L34-L52) | Seventeenth helper call; presign is draft-authorized, not a current-session bearer operation. |

**If changed alone:**

1. Renaming an argument label or replacing Bool authorization without migrating these call expressions fails compilation.
2. Defaulting new policy to current-session injects credentials/recovery into public login/OTP/signup; defaulting to public drops DeviceToken protection.

**Coordinated edits, correct resulting behavior, and order:**

1. Migrate every listed call in the same change or provide an explicit temporary adapter preserving each original policy.
2. Draft authorization added by A002 must be scoped to a draft request context rather than stored as a global app bearer.

**Verification required:**

1. Capture requests for all 17 call sites; assert actual methods/paths/body schemas and authorization. Test a public 401 while an existing account is signed in.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="t003"></a>
### T003 — One logical completion changes attempt accounting and diagnostics consumers

**Origin blocks:**

- [ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+PrivatePipeline.swift:19–27](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BPrivatePipeline.swift#L19-L27)
- [ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+PrivatePipeline.swift:88–145](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BPrivatePipeline.swift#L88-L145)
- [ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+PrivatePipeline.swift:243–275](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BPrivatePipeline.swift#L243-L275)
- [ios-app/Muses3/Infrastructure/Networking/VaporAPIClient+Profile.swift:38–145](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/VaporAPIClient%2BProfile.swift#L38-L145)

**Current named contracts:** `RequestTelemetryContext`; `requestStarted`; `requestCompleted`; `captureRequestAudit`; `retry_count`; `duration_ms`; `result_status`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Infrastructure/Networking/VaporAPIClient.swift:45–47](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/VaporAPIClient.swift#L45-L47) | Shared telemetry and recovery boundaries surround retries. |
| [ios-app/Muses3/Infrastructure/Networking/VaporAPIClient.swift:83–87](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/VaporAPIClient.swift#L83-L87) | Shared telemetry and recovery boundaries surround retries. |
| [ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerInteractor.swift:49–100](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerInteractor.swift#L49-L100) | Feature load events are distinct from network logical completion; do not remove them as duplicates. |
| [observability/catalog/telemetry-catalog.schema.json:1–181](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/observability/catalog/telemetry-catalog.schema.json#L1-L181) | Catalog/schema governs accepted event/error names; preserve generator authority. |

**If changed alone:**

1. Moving only success emission leaves decode failure reporting twice or no terminal event for empty-success operations.
2. Keeping recursive catch telemetry emits duplicate failed completion; renaming metadata can silently break operational grouping even though Swift compiles.
3. Instrumenting telemetry delivery through this same emitter can recursively generate its own delivery work.

**Coordinated edits, correct resulting behavior, and order:**

1. Define logical versus attempt event ownership; retain one logical start/end across auth recovery and decode, accurate attempt count/status and a distinct cancelled outcome.
2. Keep existing event names unless a catalog-backed versioned change is needed; update dashboard expectations and fixtures if semantic counts change.

**Verification required:**

1. Assert emitted sequences/counts for valid 200, invalid 200, 204, 401 retry success/failure, cancellation and transport error; distinguish feature and network events.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="t004"></a>
### T004 — Independent HTTP implementations have different credentials and recursion rules

**Origin blocks:**

- [ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift:8–32](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift#L8-L32)
- [ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift:82–119](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift#L82-L119)
- [ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+Logout.swift:17–44](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BLogout.swift#L17-L44)
- [ios-app/Muses3/Infrastructure/Networking/Media/MediaUploadService.swift:69–119](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Media/MediaUploadService.swift#L69-L119)

**Current named contracts:** `URLSession`; `session`; `baseURL`; `logout(bearerToken:)`; `MediaUploadService.upload`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Application/Lifecycle/AppVersionGateService.swift:22–58](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Lifecycle/AppVersionGateService.swift#L22-L58) | Fail-open launch check uses a public GET and must not force auth recovery. |
| [ios-app/Muses3/PlatformCore/LoggingTracking/TelemetryCatalogVerifying.swift:29–52](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/LoggingTracking/TelemetryCatalogVerifying.swift#L29-L52) | Catalog verifier returns matching/mismatch/failed before authenticated use. |
| [ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/HTTPTelemetryBatchDeliverer.swift:23–51](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/HTTPTelemetryBatchDeliverer.swift#L23-L51) | Telemetry delivers with batch semantics and no recursive instrument at i on. |
| [ios-app/Muses3/PlatformCore/Errors/CrashReportDelivering.swift:27–50](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/Errors/CrashReportDelivering.swift#L27-L50) | Crash delivery has positive/partial acknowledgement implications in T006. |

**If changed alone:**

1. A single global bearer/retry default leaks app credentials to external upload URLs or tries to recover refresh/logout recursively.
2. Throwing ordinary version-check errors into startup changes the intentionally fail-open product behavior.
3. Changing initializers to require injected session/baseURL breaks all construction sites if defaults/DI are not updated.

**Coordinated edits, correct resulting behavior, and order:**

1. Share safe low-level mechanics only; preserve explicit exception policies for all nine direct HTTP implementation files including pipeline/profile.
2. Thread injected transport/config through AppRootState, Muses 3 App and current constructors together; keep public diagnostics independent from their own reporting.

**Verification required:**

1. Verify signed PUT has no app bearer; refresh/logout never recurse; offline version/catalog checks preserve declared launch behavior; delayed old-account work cannot use new credentials.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="t005"></a>
### T005 — Push retry policy depends on typed errors and session generation

**Origin blocks:**

- [ios-app/Muses3/Application/Lifecycle/PushNotificationService.swift:34–55](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Lifecycle/PushNotificationService.swift#L34-L55)
- [ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+DeviceToken.swift:4–12](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BDeviceToken.swift#L4-L12)

**Current named contracts:** `registerDeviceToken`; `registerDevicePushToken(token:platform:)`; `apnsDeviceTokenReceived`; `tokenObserver`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Application/Lifecycle/AppLifecycleManager.swift:37–48](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Lifecycle/AppLifecycleManager.swift#L37-L48) | Launch requests push authorization/register only after bootstrap authentication. |
| [ios-app/Muses3/Application/AppRoot/AppRootState.swift:100–130](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/AppRoot/AppRootState.swift#L100-L130) | Root constructs shared client and PushNotificationService; use same generation authority. |
| [server/Sources/MusesServer/Modules/Auth/Controllers/AuthController.swift:38–44](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Controllers/AuthController.swift#L38-L44) | Protected device-token route is server boundary; keep its ownership contract. |

**If changed alone:**

1. Replacing retry classification before T007/T008 exists can still treat 403 as recoverable or suppress all useful 503 retry.
2. Cancellation swallowed by try? permits later sends; observer task can outlive initiating account.

**Coordinated edits, correct resulting behavior, and order:**

1. Apply typed retry eligibility/deadline from category 2 and generation fencing from S008.
2. Coalesce superseded registration and define intentional account ownership transfer/logout behavior before reusing the same APNs token across accounts.

**Verification required:**

1. 403 no retry, 503 bounded retry, 429 deadline, cancel during sleep, APNs callback after logout and A-to-B login.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="t006"></a>
### T006 — Batch acknowledgement shape must move with outbox deletion contracts

**Origin blocks:**

- [ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/HTTPTelemetryBatchDeliverer.swift:39–50](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/HTTPTelemetryBatchDeliverer.swift#L39-L50)
- [ios-app/Muses3/PlatformCore/Errors/CrashReportDelivering.swift:41–60](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/Errors/CrashReportDelivering.swift#L41-L60)

**Current named contracts:** `TelemetryBatchDeliveryResult.deliveredIDs`; `failedIDsByReason`; `CrashReportDelivering.deliver`; `deliveredIDs`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/AnalyticsEngine.swift:85–109](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/AnalyticsEngine.swift#L85-L109) | Deletes only recorded acknowledgements and schedules failures. |
| [ios-app/Muses3/PlatformCore/Errors/AppError.swift:169–188](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/Errors/AppError.swift#L169-L188) | Crash coordinator infers uploaded IDs from absence in failure map; must receive positive acknowledgements. |
| [server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryController.swift:78–81](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryController.swift#L78-L81) | Server batch contract produces positive delivered and failed sets. |
| [server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryController.swift:287–315](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryController.swift#L287-L315) | Server batch contract produces positive delivered and failed sets. |
| [server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryController.swift:333–349](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryController.swift#L333-L349) | Server batch contract produces positive delivered and failed sets. |
| [ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift:111–139](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift#L111-L139) | Durable delete/failure metadata mutations need P010 atomicity. |
| [ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift:380–410](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift#L380-L410) | Durable delete/failure metadata mutations need P010 atomicity. |

**If changed alone:**

1. Changing crash return type without protocol/conformer/coordinator updates fails compile.
2. Accepting empty 207 or incomplete IDs as total success deletes unacknowledged work; rejecting all empty 200 without compatibility policy may repeat already accepted events.

**Coordinated edits, correct resulting behavior, and order:**

1. Define explicit success/failure/unacknowledged IDs; validate requested-set membership, disjointness and completeness.
2. Update protocols and consumers together, retain unacknowledged records, and document any supported empty 200/202 legacy semantics. Keep event IDs stable on retry.

**Verification required:**

1. 207 partial, empty 207, missing/unknown/duplicate/overlap IDs, malformed response and dropped response; fresh store read confirms only acknowledged records removed.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="category-2"></a>
## Category 2 — Error meaning and consumers

<a id="t007"></a>
### T007 — Server envelope and error headers are an existing wire contract

**Origin blocks:**

- [server/Sources/MusesServer/Core/Errors/ErrorMapper.swift:33–40](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Core/Errors/ErrorMapper.swift#L33-L40)
- [server/Sources/MusesServer/Core/Errors/ErrorMapper.swift:69–79](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Core/Errors/ErrorMapper.swift#L69-L79)
- [server/Sources/MusesServer/Core/Errors/ErrorMapper.swift:91–101](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Core/Errors/ErrorMapper.swift#L91-L101)
- [server/Sources/MusesServer/Core/Errors/AppError.swift:4–13](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Core/Errors/AppError.swift#L4-L13)
- [server/Sources/MusesServer/Core/Errors/AppError.swift:38–53](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Core/Errors/AppError.swift#L38-L53)
- [server/Sources/MusesServer/Core/Errors/AppError.swift:82–92](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Core/Errors/AppError.swift#L82-L92)
- [server/Sources/MusesServer/Core/Errors/AppError.swift:112–137](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Core/Errors/AppError.swift#L112-L137)
- [server/Sources/MusesServer/Core/Errors/AppError.swift:240–274](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Core/Errors/AppError.swift#L240-L274)
- [server/Sources/MusesServer/Middleware/ErrorMiddleware.swift:64–73](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Middleware/ErrorMiddleware.swift#L64-L73)

**Current named contracts:** `APIErrorResponseEnvelope`; `ServerErrorClassification`; `errorCode`; `errorCategory`; `retryable`; `validationErrors`; `requestId`; `traceId`; `Retry-After`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+PrivatePipeline.swift:4–7](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BPrivatePipeline.swift#L4-L7) | Current tiny decoder drops typed fields; compatibility reader must tolerate both versions. |
| [ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+PrivatePipeline.swift:149–236](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BPrivatePipeline.swift#L149-L236) | Current tiny decoder drops typed fields; compatibility reader must tolerate both versions. |
| [ios-app/Muses3/Infrastructure/Networking/Core/APIClientError.swift:3–24](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Core/APIClientError.swift#L3-L24) | Client semantic conversion follows status/envelope. |
| [server/Sources/MusesServer/Core/Security/RateLimitResponseComposer.swift:12–20](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Core/Security/RateLimitResponseComposer.swift#L12-L20) | Direct limiter responses bypass ErrorMiddleware and already carry retry headers. |
| [server/Sources/MusesServer/Core/Security/RateLimitResponseComposer.swift:44–69](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Core/Security/RateLimitResponseComposer.swift#L44-L69) | Direct limiter responses bypass ErrorMiddleware and already carry retry headers. |
| [server/Sources/MusesServer/Core/Security/RateLimitResponseComposer.swift:151–167](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Core/Security/RateLimitResponseComposer.swift#L151-L167) | Direct limiter responses bypass ErrorMiddleware and already carry retry headers. |
| [server/Sources/MusesServer/Middleware/AuthRateLimitMiddleware.swift:277–293](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Middleware/AuthRateLimitMiddleware.swift#L277-L293) | Auth limiter direct-response shape must be coordinated. |
| [server/Sources/MusesServer/Middleware/GlobalRateLimitMiddleware.swift:172–206](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Middleware/GlobalRateLimitMiddleware.swift#L172-L206) | Global limiter direct-response shape must be coordinated. |

**If changed alone:**

1. Renaming Swift property without correct CodingKeys can silently rename JSON; unknown new enum raw strings can fail client decoding.
2. Changing only Abort mapping cannot fix direct limiter responses; copying all headers indiscriminately introduces unreviewed response behavior.
3. 410/422 fixed on server still appear generic invalidInput in old clients.

**Coordinated edits, correct resulting behavior, and order:**

1. Add explicit 410/422 semantics and stable active-domain codes while keeping old fields readable.
2. Carry allowed retry/correlation headers; deploy additive server fields and tolerant client decoding before requiring new values.
3. Preserve HTTP status/auth context as authority for recovery rather than trusting body retryability to authorize writes.

**Verification required:**

1. Actual route envelopes for 400, 401, 403, 404, 409, 410, 422, 429, 503 plus both limiters; old/new fixture compatibility and preserved Retry-After.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="t008"></a>
### T008 — Adding semantic error cases changes every exhaustive switch and UI recovery action

**Origin blocks:**

- [ios-app/Muses3/Infrastructure/Networking/Core/APIClientError.swift:3–24](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Core/APIClientError.swift#L3-L24)
- [ios-app/Muses3/PlatformCore/Errors/AppError.swift:3–99](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/Errors/AppError.swift#L3-L99)

**Current named contracts:** `APIClientError`; `AppErrorCode`; `ErrorCategory`; `AppErrorClassifier`; `retryPolicy`; `userVisibility`; `metadata`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Infrastructure/Networking/Core/APIErrorMapper.swift:15–69](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Core/APIErrorMapper.swift#L15-L69) | map and user-message paths consume APIC lient Error/AppError. |
| [ios-app/Muses3/Features/Profiles/Core/ProfileOwnerError.swift:13–64](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Core/ProfileOwnerError.swift#L13-L64) | from(_:) collapses authn/authz and isRetryable changes profile retry CTA. |
| [ios-app/Muses3/Features/Authentication/Login/LoginPresenter.swift:289–318](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Login/LoginPresenter.swift#L289-L318) | Login error switches must stay exhaustive and operation-correct. |
| [ios-app/Muses3/Features/Authentication/Shared/AuthInputPolicy.swift:94–167](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Shared/AuthInputPolicy.swift#L94-L167) | Verification failure classification consumes errors in email/phone/signup. |
| [ios-app/Muses3/Features/Authentication/Shared/AuthInputPolicy.swift:186–197](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Shared/AuthInputPolicy.swift#L186-L197) | Verification failure classification consumes errors in email/phone/signup. |
| [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupPresenter.swift:569–663](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupPresenter.swift#L569-L663) | map(error:) and contextual fallbacks invent field facts from generic errors. |
| [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupUsernamePresenterLogic.swift:114–185](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupUsernamePresenterLogic.swift#L114-L185) | isUsernameTakenConflict and generic fallback must consume specific conflict code. |
| [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupIdentifierPresenterLogic.swift:187–228](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupIdentifierPresenterLogic.swift#L187-L228) | Duplicate-identifier fallback must not interpret lifecycle/service errors as registered account. |
| [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupPasswordPresenterLogic.swift:96–119](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupPasswordPresenterLogic.swift#L96-L119) | Password exhaustive switch needs non validation paths. |
| [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupVerificationPresenterLogic.swift:31–45](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupVerificationPresenterLogic.swift#L31-L45) | Unauthorized is not necessarily wrong verification code. |

**If changed alone:**

1. New enum cases cause non exhaustive switch compile failures; a default branch can compile yet misclassify permission or throttle failures.
2. Optional new stored fields can still break custom initializers/Codable persisted reports; required fields break old crash/retry snapshots.
3. Global EncodingError/DecodingError fallback changes persistence diagnostics unless store boundaries wrap errors explicitly.

**Coordinated edits, correct resulting behavior, and order:**

1. Introduce semantics in the central model/decoder and update every listed switch in the same compiling change.
2. Carry safe server code/field/cooldown information and preserve unknown raw codes; reserve local invalidInput for actual local validation.
3. Migrate persisted Codable error data tolerantly and keep explicit persistence wrapping. Remove message heuristics only when stable-code coverage exists.

**Verification required:**

1. All consumer builds; old persisted error fixture decode; 403 no login prompt, 429 retains input, 410 draft vsOTP distinction, 500 never claims taken username.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="t009"></a>
### T009 — Cooldown and lifecycle errors must reach the correct screen timers

**Origin blocks:**

- [server/Sources/MusesServer/Modules/Auth/Services/VerificationService.swift:47–107](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/VerificationService.swift#L47-L107)
- [server/Sources/MusesServer/Modules/Auth/Services/VerificationService.swift:201–262](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/VerificationService.swift#L201-L262)
- [server/Sources/MusesServer/Modules/Auth/Services/VerificationService.swift:309–375](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/VerificationService.swift#L309-L375)
- [server/Sources/MusesServer/Modules/Auth/Services/VerificationService.swift:440–532](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/VerificationService.swift#L440-L532)
- [server/Sources/MusesServer/Core/Security/RateLimitResponseComposer.swift:12–20](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Core/Security/RateLimitResponseComposer.swift#L12-L20)
- [server/Sources/MusesServer/Core/Security/RateLimitResponseComposer.swift:44–69](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Core/Security/RateLimitResponseComposer.swift#L44-L69)

**Current named contracts:** `resendAvailableAt`; `resendAfter`; `expiresAt`; `attemptCount`; `maxAttempts`; `RetryWindow`; `Retry-After`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupVerificationPresenterLogic.swift:31–45](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupVerificationPresenterLogic.swift#L31-L45) | Signup countdown derives from explicit response timestamps; distinguish expired draft from code. |
| [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupVerificationPresenterLogic.swift:155–207](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupVerificationPresenterLogic.swift#L155-L207) | Signup countdown derives from explicit response timestamps; distinguish expired draft from code. |
| [ios-app/Muses3/Features/Authentication/Shared/AuthInputPolicy.swift:94–197](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Shared/AuthInputPolicy.swift#L94-L197) | Shared code/cooldown classification controls normal verification UX. |
| [ios-app/Muses3/Features/Authentication/EmailVerification/EmailVerificationInteractor.swift:130–170](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/EmailVerification/EmailVerificationInteractor.swift#L130-L170) | Resend caller interprets service cooldown metadata. |
| [ios-app/Muses3/Features/Authentication/PhoneVerification/PhoneVerificationInteractor.swift:170–206](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/PhoneVerification/PhoneVerificationInteractor.swift#L170-L206) | Phone equivalent must retain consistent retry action. |

**If changed alone:**

1. Treating attempt exhaustion as a wait deadline enables an unusable old challenge; treating draft 410 as code expiry traps user in resend.
2. HTTP-date rounding down can enable resend before server accepts it; client local countdown is never enforcement.

**Coordinated edits, correct resulting behavior, and order:**

1. Use endpoint/domain code plus known reset/expiry timestamp; maintain client timer fields and stopped/cancelled timer lifecycle.
2. Keep limiter algorithm unchanged; response semantics and legal next action are the change.

**Verification required:**

1. Expired code, expired draft, resend wait, exhausted attempts, new challenge, invalid retry header and clock boundary.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="t010"></a>
### T010 — Error catalog changes are coupled to generated code and historical observability data

**Origin blocks:**

- [observability/catalog/telemetry-catalog.schema.json:151–181](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/observability/catalog/telemetry-catalog.schema.json#L151-L181)
- [server/Sources/MusesServer/Modules/SharedDomain/Errors/SharedErrorCodes.swift:3–27](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/SharedDomain/Errors/SharedErrorCodes.swift#L3-L27)

**Current named contracts:** `AUTH_DENIED`; `AUTH_POLICY_BLOCKED`; `AppErrorCode`; `GeneratedObservabilityCatalog`; `retryable`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/PlatformCore/Errors/AppError.swift:3–20](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/Errors/AppError.swift#L3-L20) | Client handwritten enum must understand chosen codes. |
| [server/Sources/MusesServer/Core/Errors/AppError.swift:38–53](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Core/Errors/AppError.swift#L38-L53) | Server handwritten enum must agree. |
| [tools/observability/generate_telemetry_catalogs.py:1–35](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/observability/generate_telemetry_catalogs.py#L1-L35) | Existing generator consumes canonical schema; run actual CLI rather than hand-edit outputs. |
| [tools/observability/check_catalog_parity.py:1–35](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/observability/check_catalog_parity.py#L1-L35) | Parity and related tests detect declaration drift, not runtime behavior. |

**If changed alone:**

1. Renaming/removing raw codes breaks old stored facts, clients and dashboards even if generated Swift compiles.
2. Unused SharedErrorCodes defaults can later override concrete retry information if retained as a second authority.

**Coordinated edits, correct resulting behavior, and order:**

1. Prefer additive stable codes with documented semantics; regenerate outputs and update both handwritten enums/fixtures.
2. Do not reuse moderation-specific code for every 403; retain unknown-code compatibility and historical aliases if renaming is unavoidable.

**Verification required:**

1. Generator clean diff, parity tests, unknown-code decode and historical stored error fixtures plus real status/action tests.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="category-3"></a>
## Category 3 — Session recovery ownership

<a id="s001"></a>
### S001 — Typed recovery must cross both single-flight gates and all callers

**Origin blocks:**

- [ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift:17–20](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift#L17-L20)
- [ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift:41–119](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift#L41-L119)

**Current named contracts:** `TokenRefreshService.refreshTask: Task<Bool,Never>?`; `attemptRefresh(fallbackUserID:) async -> Bool`; `RefreshAttemptResult`; `VaporAPIClient.AuthorizationRecoveryGate.currentTask`; `AuthorizationRecoveryGate.run`; `onAuthorizationFailure: @Sendable (String) async -> Bool`; `handleAuthorizationFailure(reason:) async -> Bool`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Infrastructure/Networking/VaporAPIClient.swift:21–37](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/VaporAPIClient.swift#L21-L37) | Second single-flight gate stores and returns Bool; coalesced callers must receive the full recovery result |
| [ios-app/Muses3/Infrastructure/Networking/VaporAPIClient.swift:42–87](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/VaporAPIClient.swift#L42-L87) | Stored callback, initializer default and handleAuthorizationFailure expose Bool |
| [ios-app/Muses3/Application/AppRoot/AppRootState.swift:100–117](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/AppRoot/AppRootState.swift#L100-L117) | Constructs refresh service, supplies callback, and force-signs-out on every false |
| [ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+PrivatePipeline.swift:109–130](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BPrivatePipeline.swift#L109-L130) | Tests recovered Boolean and replays with whichever token is currently stored |
| [ios-app/Muses3/Infrastructure/Networking/VaporAPIClient+Profile.swift:88–130](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/VaporAPIClient%2BProfile.swift#L88-L130) | Independent profile branches await same Boolean callback |
| [ios-app/Muses3/Application/Session/Services/SessionBootstrapService.swift:55–83](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Session/Services/SessionBootstrapService.swift#L55-L83) | Both bootstrap refresh call sites branch on Bool |
| [ios-app/Muses3/Application/Lifecycle/AppLifecycleManager.swift:75–86](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Lifecycle/AppLifecycleManager.swift#L75-L86) | Expired foreground flow branches on Bool; near-expiry flow ignores it |
| [ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift:122–144](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift#L122-L144) | Timer discards refresh outcome |

**If changed alone:**

1. Changing attemptRefresh alone breaks Bool conditions, task generic arguments and callback return types at compile time.
2. Keeping a Bool adapter that converts temporary failure to false retains the destructive sign-out bug; converting retryLater to true can replay using stale credentials.
3. Mapping every 4xx to terminal still deletes credentials on 408/429. Malformed success is not proof of revocation.

**Coordinated edits, correct resulting behavior, and order:**

1. First define one application recovery result and a narrowly explicit replay authorization result; include terminal, retry-later, cancellation/supersession and protocol failure.
2. Update refresh task, gate task, gate operation, callback property/default/initializer and handleAuthorizationFailure signature in one compiling change, then all listed call sites.
3. Only replay when the recovered bundle belongs to the captured request generation; keep refresh itself exempt from automatic recovery.
4. Preserve existing coalescing. Share the typed result among waiters; do not create a second refresh implementation.
5. Coordinate transient retries with category7 lost-response behavior before enabling replay of a possibly spent refresh token. No wire/schema migration is required merely to replace a client Bool.

**Verification required:**

1. Build iOS target after signature migration; exercise every original caller.
2. Concurrent failures produce one refresh; network/503/429 retain credentials, revoked family terminates, cancellation does neither, and retry uses only a matching new bundle.

**Evidence qualification:** Confirmed source dependency; failure scenarios require execution


<a id="s002"></a>
### S002 — Bootstrap restoration must not erase its own saved snapshot

**Origin blocks:**

- [ios-app/Muses3/Application/Session/Services/SessionBootstrapService.swift:36–92](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Session/Services/SessionBootstrapService.swift#L36-L92)
- [ios-app/Muses3/Application/Session/Services/SessionBootstrapService.swift:95–128](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Session/Services/SessionBootstrapService.swift#L95-L128)

**Current named contracts:** `PersistedSessionSnapshot(sessionID,userID,issuedAt,expiresAt)`; `snapshotKey=com.muses.auth.session_snapshot`; `observeSessionSnapshots`; `bootstrapSessionState`; `sessionPublisher`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Application/Session/Services/SessionBootstrapService.swift:21–33](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Session/Services/SessionBootstrapService.swift#L21-L33) | Constructor starts observation before bootstrap |
| [ios-app/Muses3/Application/Session/Services/SessionManager.swift:49–77](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Session/Services/SessionManager.swift#L49-L77) | Initial nil Published session is the publisher initial value |
| [ios-app/Muses3/Muses3App.swift:40–64](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Muses3App.swift#L40-L64) | Builds initial nil manager then bootstrap service |
| [ios-app/Muses3/Application/Lifecycle/AppLifecycleManager.swift:37–48](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Lifecycle/AppLifecycleManager.swift#L37-L48) | Version check awaits before bootstrap, allowing initial nil delivery |
| [ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift:104–114](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift#L104-L114) | Missing snapshot calls refresh without user fallback, but success adoption needs current/fallback user |
| [server/Sources/MusesServer/Modules/Auth/DTOs/SessionManagementDTOs.swift:44–63](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/DTOs/SessionManagementDTOs.swift#L44-L63) | Refresh DTO currently returns no authoritative user/session identity |
| [ios-app/Muses3/Infrastructure/Networking/Auth/DTOs/RefreshSessionResponseDTO.swift:3–9](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/DTOs/RefreshSessionResponseDTO.swift#L3-L9) | Client DTO mirrors missing identity |

**If changed alone:**

1. Changing subscription ordering alone leaves missing-snapshot recovery unable to adopt a valid refresh response.
2. Making new identity fields required on the client before server rollout causes refresh decoding failures and may trigger present destructive false handling.
3. Renaming the UserDefaults key without migration makes every restored snapshot appear absent.

**Coordinated edits, correct resulting behavior, and order:**

1. Read coherent secure credentials before deciding absence. Differentiate Keychain unavailable vs missing.
2. Suspend snapshot persistence until initial restoration resolves; avoid initial nil erasing saved state. Persist only committed later transitions.
3. Add authoritative userId and stable sessionID to server refresh result, deploy additive server fields first, then decode/use them client-side; choose actual wire spelling once.
4. Keep snapshot metadata optional/disposable once secure bundle owns identity. Version snapshot decoding and preserve or explicitly retire the existing key.
5. Rollback must keep new server identity fields and bundle readers compatible; never revert a client to destructive missing-snapshot behavior as a database recovery strategy.

**Verification required:**

1. Controlled scheduler delivers initial nil before/after version check; original saved snapshot remains readable.
2. Refresh-only and snapshot-missing cold starts restore the verified account; offline/locked-Keychain starts retain credentials.
3. Old-server/new-client and new-server/old-client fixture matrix proves chosen optional/version negotiation policy.

**Evidence qualification:** Confirmed subscription/order dependency and missing-identity branch; cold-start race ordering is a targeted-test risk, not a reproduced failure


<a id="s003"></a>
### S003 — Access expiry, terminal logout and navigation need different transitions

**Origin blocks:**

- [ios-app/Muses3/Application/Session/Services/SessionManager.swift:107–129](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Session/Services/SessionManager.swift#L107-L129)
- [ios-app/Muses3/Application/Session/Services/SessionManager.swift:229–275](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Session/Services/SessionManager.swift#L229-L275)
- [ios-app/Muses3/Application/Session/Protocols/SessionManaging.swift:107–132](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Session/Protocols/SessionManaging.swift#L107-L132)

**Current named contracts:** `clearExpiredSessionIfNeeded`; `forceSignOutAfterAuthFailure(reason:)`; `endSession(clearPersistedToken:)`; `SessionManaging extension default`; `isAuthenticated`; `sessionPublisher`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Application/Navigation/Services/AppCoordinator.swift:55–86](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Navigation/Services/AppCoordinator.swift#L55-L86) | Constructor immediately routes, then observes published session changes |
| [ios-app/Muses3/Application/Navigation/Services/AppCoordinator.swift:93–117](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Navigation/Services/AppCoordinator.swift#L93-L117) | Route evaluation currently invokes destructive expiry clear |
| [ios-app/Muses3/Application/Lifecycle/AppLifecycleManager.swift:63–90](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Lifecycle/AppLifecycleManager.swift#L63-L90) | Long/short foreground branches currently apply different destructive/fallback paths |
| [ios-app/Muses3/Application/Session/Services/SessionBootstrapService.swift:36–92](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Session/Services/SessionBootstrapService.swift#L36-L92) | Initial restoration calls endSession/clearAll or refresh then clearAll |
| [ios-app/Muses3/Application/AppRoot/AppRootState.swift:109–117](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/AppRoot/AppRootState.swift#L109-L117) | Recovery callback invokes force-signout |
| [ios-app/Muses3/Application/AppRoot/AppRootView.swift:50–86](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/AppRoot/AppRootView.swift#L50-L86) | Published coordinator root selects login/home/profile graph |

**If changed alone:**

1. Changing concrete SessionManager but leaving protocol extension default at130–132 retains destructive behavior for alternative conformers/test doubles.
2. Leaving isAuthenticated defined solely as unexpired access while making route handling non-destructive can still route a recovering account to landing; a retained token alone must not imply authorized UI.
3. Removing coordinator same-user/root safeguards can reset deep navigation or interrupt signup.

**Coordinated edits, correct resulting behavior, and order:**

1. Define explicit locally authenticated, recovery-pending and terminal states inside existing session boundary; do not implement empty state-machine files merely for symmetry.
2. Update protocol requirements and default extension together with concrete implementation, all callers and test doubles.
3. Coordinator consumes state without storage mutations; retain drop-first/current-root and unauthenticated-flow protections.
4. Only terminal failure for expected generation clears bundle; expired access rejects protected requests pending recovery while retaining refresh credentials.
5. No backend deployment is required for the local state distinction; coordinate server statuses and typed outcomes with S001.

**Verification required:**

1. Expired access plus valid refresh survives routing; revoked state clears once.
2. Foreground, cold-start and request401 reach identical decisions.
3. Alternative SessionManaging conformer uses same terminal contract; signup/deep-link routes remain stable.

**Evidence qualification:** Confirmed source dependency; failure scenarios require execution


<a id="s004"></a>
### S004 — Timer cancellation and root composition must remain one service graph

**Origin blocks:**

- [ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift:22–33](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift#L22-L33)
- [ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift:122–144](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift#L122-L144)
- [ios-app/Muses3/Application/Lifecycle/AppLifecycleManager.swift:14–17](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Lifecycle/AppLifecycleManager.swift#L14-L17)

**Current named contracts:** `scheduledRefreshTask`; `scheduledRefreshBuffer`; `proactiveRefreshThreshold`; `hasCompletedLaunch`; `TokenRefreshService.init`; `AppLifecycleManager.init`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Application/AppRoot/AppRootState.swift:100–121](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/AppRoot/AppRootState.swift#L100-L121) | Owns one shared refresh/API client and its authorization callback |
| [ios-app/Muses3/Muses3App.swift:59–80](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Muses3App.swift#L59-L80) | Reuses root refresh/API when constructing bootstrap/pending logout/lifecycle |
| [ios-app/Muses3/Muses3App.swift:93–108](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Muses3App.swift#L93-L108) | Root task and scene changes can enqueue lifecycle operations |
| [ios-app/Muses3/Shared/Extensions/Environment+GlobalServices.swift:9–14](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Shared/Extensions/Environment%2BGlobalServices.swift#L9-L14) | Environment fallback constructs a separate manager using same Keychain namespace; no active reader found in rg scan |

**If changed alone:**

1. Introducing another refresh instance in lifecycle/feature assembly defeats single-flight and may spend the same token twice.
2. Cancelling only the scheduled timer leaves in-flight network work/backoff able to publish late.
3. Immediate near-expiry scheduling after every publication can create a refresh loop; repeated launch task must not overlap restoration.

**Coordinated edits, correct resulting behavior, and order:**

1. Inject clock, sleeper, randomness and HTTP session through existing service initializer for deterministic behavior checks.
2. Within-buffer expiry coalesces an immediate recovery; ordinary refresh sets next timer once. Cancellation invalidates both timer and network generation.
3. Retain root shared object graph; update Muses3App and AppRootState constructors together if new owner dependencies are introduced.
4. Keep environment fallback as preview/unused fallback or require explicit injection before future use; do not report it as a currently active second owner.
5. Retain launch/foreground guard and add idempotent launch coordination if repeated .task can re-enter.

**Verification required:**

1. Clock test for before/inside/after refresh window, cancellation during timer/network/backoff, repeated root task and concurrent foreground401.
2. Assert object identity/single refresh across lifecycle, bootstrap and request callbacks.

**Evidence qualification:** Confirmed timer/composition dependencies; duplicate environment owner is a pre-activation risk with no current consumer found


<a id="s017"></a>
### S017 — Login DB failures already propagate; compatibility classifier is the bounded seam

**Origin blocks:**

- [server/Sources/MusesServer/Modules/Auth/Services/LoginService.swift:369–421](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/LoginService.swift#L369-L421)

**Current named contracts:** `bestEffortEmailLookup`; `bestEffortUsernameLookup`; `bestEffortPhoneLookup`; `isSchemaCompatibilityError`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [server/Sources/MusesServer/Modules/Auth/Services/LoginService.swift:60–99](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/LoginService.swift#L60-L99) | Fallback lookups reach explicit no-account404/wrong-password401 only after successful nil lookup/verification |
| [server/Sources/MusesServer/Modules/Auth/Services/AuthService.swift:27–36](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/AuthService.swift#L27-L36) | Delegates login to LoginService |
| [server/Sources/MusesServer/Modules/Auth/Services/AuthService.swift:211–225](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/AuthService.swift#L211-L225) | Telemetry wrapper rethrows error unchanged |
| [server/Sources/MusesServer/Modules/Auth/Services/AuthService.swift:229–254](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/AuthService.swift#L229-L254) | Availability helpers query directly and propagate failures |

**If changed alone:**

1. There is no present blanket timeout→invalid-credentials swallow defect: each catch rethrows non-schema errors.
2. Removing allowed compatibility fallback without completing migrations can break supported older deployments.
3. String matching broad descriptions can mistake an unexpected required-schema fault for a permitted legacy-column absence.

**Coordinated edits, correct resulting behavior, and order:**

1. Preserve propagation safeguard. If compatibility remains, classify driver error code+specific permitted legacy column; distinguish required-schema deployment error.
2. Retire fallback only after explicit schema minimum and completed rollout; do not change credential-enumeration UX as an incidental DB fix.
3. Dependency503/500 remains recoverable to client; no session teardown from login database outage.

**Verification required:**

1. Inject allowed legacy missing column, required column failure, connection timeout/pool exhaustion, genuine missing account and wrong password; verify only allowed compatibility case falls through.

**Evidence qualification:** Existing propagation safeguard confirmed against pinned Git object; description-based compatibility matching is a hardening risk


<a id="category-4"></a>
## Category 4 — Credential persistence and generation

<a id="s005"></a>
### S005 — Keychain result handling changes every credential caller and the persisted format

**Origin blocks:**

- [ios-app/Muses3/Infrastructure/Networking/AuthTokenStore.swift:33–36](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/AuthTokenStore.swift#L33-L36)
- [ios-app/Muses3/Infrastructure/Networking/AuthTokenStore.swift:55–97](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/AuthTokenStore.swift#L55-L97)
- [ios-app/Muses3/Infrastructure/Networking/AuthTokenStore.swift:111–177](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/AuthTokenStore.swift#L111-L177)
- [ios-app/Muses3/Infrastructure/Networking/AuthTokenStore.swift:182–266](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/AuthTokenStore.swift#L182-L266)

**Current named contracts:** `service=com.muses.auth.token`; `account=authToken`; `refreshTokenAccount=refreshToken`; `pendingRevocationAccount=pendingRevocationToken`; `save/read/clear/clearAll`; `save/read/clearRefreshToken`; `save/read/clearPendingRevocationToken`; `SecItemAdd/SecItemCopyMatching/SecItemDelete OSStatus`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Application/Session/Services/SessionManager.swift:107–175](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Session/Services/SessionManager.swift#L107-L175) | Currently assumes save succeeded before publishing |
| [ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift:82–114](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift#L82-L114) | Reads refresh, saves both tokens, then saves access again through manager |
| [ios-app/Muses3/Application/Session/Services/SessionBootstrapService.swift:36–86](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Session/Services/SessionBootstrapService.swift#L36-L86) | Interprets nil read as absent and clears persisted credentials |
| [ios-app/Muses3/Application/Sidebar/SidebarPresenter.swift:51–70](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Sidebar/SidebarPresenter.swift#L51-L70) | Captures active token and persists failed revocation |
| [ios-app/Muses3/Application/Session/Services/PendingLogoutService.swift:41–55](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Session/Services/PendingLogoutService.swift#L41-L55) | Reads and deletes shared pending slot |
| [ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+PrivatePipeline.swift:59–64](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BPrivatePipeline.swift#L59-L64) | Request builder reads access token |
| [ios-app/Muses3/Infrastructure/Networking/VaporAPIClient+Profile.swift:33–38](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/VaporAPIClient%2BProfile.swift#L33-L38) | Independent profile builder reads token |

**If changed alone:**

1. Making Keychain methods throwing breaks all nonthrowing callers; wrapping each with try? recreates silent failure and may log out a merely locked device.
2. Deleting legacy items before writing/verifying a new bundle loses recoverable credentials on failed storage update or termination.
3. Changing service/account/accessibility without compatibility lookup strands installed users; silently ignoring removal failure falsely promises logout erasure.

**Coordinated edits, correct resulting behavior, and order:**

1. Introduce a testable Security adapter and typed missing/unavailable/corrupt/failure result; decide explicit accessibility/device-backup policy.
2. Add a versioned single credential item containing authoritative identity/session and both token lifetimes. Prefer update of existing good item; status-check every read/write/delete.
3. Read new format first, migrate legacy authToken/refreshToken only after coherent validation, persist+verify replacement, then retire legacy items. Do not mix legacy halves from different accounts.
4. Update manager/adoption/network/bootstrap callers to handle storage failures explicitly in one compiling client change.
5. Pending revocations keep a separate format/lifetime; migrate legacy pending slot independently (S014).
6. Rollback client must read the new bundle or maintain a bounded explicit dual-read window. Do not casually dual-write separate legacy token halves and call that atomic.

**Verification required:**

1. Inject errSecItemNotFound, interaction-not-allowed/locked, corrupt bytes, add/update/delete errors for every method.
2. Terminate between migration stages; old or new complete bundle remains recoverable.
3. Failed replacement preserves old bundle, failed deletion does not report credentials erased, and logs contain no tokens.

**Evidence qualification:** Confirmed source dependency; failure scenarios require execution


<a id="s006"></a>
### S006 — Bundle adoption and removal of invented expiry must change every establishment path

**Origin blocks:**

- [ios-app/Muses3/Application/Session/Protocols/SessionManaging.swift:76–105](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Session/Protocols/SessionManaging.swift#L76-L105)
- [ios-app/Muses3/Application/Session/Services/SessionManager.swift:103–198](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Session/Services/SessionManager.swift#L103-L198)
- [ios-app/Muses3/Application/Session/Models/AuthSession.swift:12–25](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Session/Models/AuthSession.swift#L12-L25)

**Current named contracts:** `three startSession overloads`; `AuthSession.sessionID/userID/issuedAt/expiresAt`; `sessionManager.tokenStore exposed protocol property`; `24-hour convenience expiry`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Features/Authentication/Login/LoginInteractor.swift:68–127](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Login/LoginInteractor.swift#L68-L127) | Login authenticates then starts session and separately conditionally stores refresh token |
| [ios-app/Muses3/Features/Authentication/EmailVerification/EmailVerificationInteractor.swift:65–123](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/EmailVerification/EmailVerificationInteractor.swift#L65-L123) | Email verification adopts token/expiry and separately saves optional refresh then signals success |
| [ios-app/Muses3/Features/Authentication/PhoneVerification/PhoneVerificationInteractor.swift:100–158](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/PhoneVerification/PhoneVerificationInteractor.swift#L100-L158) | Phone verification performs parallel adoption and analytics/presenter success |
| [ios-app/Muses3/Application/DependencyInjection/Assembly/Auth/SignupAssembly.swift:45–52](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/DependencyInjection/Assembly/Auth/SignupAssembly.swift#L45-L52) | Signup closure publishes access session before separately saving optional refresh |
| [ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift:104–114](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift#L104-L114) | Refresh adopts response after HTTP await |
| [ios-app/Muses3/Application/Session/Services/SessionBootstrapService.swift:68–92](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Session/Services/SessionBootstrapService.swift#L68-L92) | Bootstrap reconstructs AuthSession from UserDefaults then adopts |
| [ios-app/Muses3/Infrastructure/Networking/Auth/DTOs/AuthDTO.swift:36–69](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/DTOs/AuthDTO.swift#L36-L69) | Optional authenticated fields also represent verification-required response |
| [server/Sources/MusesServer/Modules/Auth/DTOs/LoginResponseDTO.swift:14–88](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/DTOs/LoginResponseDTO.swift#L14-L88) | Server initializer and properties establish camelCase wire contract |
| [ios-app/Muses3/Application/DependencyInjection/Assembly/Auth/LoginAssembly.swift:23–44](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/DependencyInjection/Assembly/Auth/LoginAssembly.swift#L23-L44) | Injects SessionManaging existential into login |
| [ios-app/Muses3/Application/DependencyInjection/Assembly/Auth/EmailVerificationAssembly.swift:20–47](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/DependencyInjection/Assembly/Auth/EmailVerificationAssembly.swift#L20-L47) | Injects same protocol into email verification |
| [ios-app/Muses3/Application/DependencyInjection/Assembly/Auth/PhoneVerificationAssembly.swift:16–43](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/DependencyInjection/Assembly/Auth/PhoneVerificationAssembly.swift#L16-L43) | Injects same protocol into phone verification |

**If changed alone:**

1. Changing only manager signature breaks every existential caller; leaving old overloads active permits continued24-hour fallback and partial writes.
2. Authenticated success fields cannot simply become universally required in LoginResponseDTO because verificationRequired=true intentionally has no token bundle.
3. New-account response with absent refresh can retain previous account refresh: current startSession changes access only and callers overwrite refresh conditionally.
4. A new random local sessionID at every refresh cannot serve as stable backend revocation identity.

**Coordinated edits, correct resulting behavior, and order:**

1. Define validated authenticated bundle separately from pending-verification result, including stable server session ID and trusted lifetimes.
2. Server first adds stable identity/session fields to login, verification, signup and refresh issuers; old clients tolerate additive keys. Keep pending-verification response valid.
3. Client protocol+manager+all listed callers adopt once and receive success/failure. Reject empty/expired incoming bundle without deleting a different live account.
4. Remove guessed24-hour fallback only after compatibility decision; if supporting an old server, use explicit versioned adapter rather than silently inventing lifetime.
5. Persist before publication; emit caller success only after adoption succeeds. Keep local operation generation distinct from server session ID.
6. Rollback retains additive fields and secure bundle decoding; clients with required new fields need a server minimum-version or compatible fallback, never a blind server downgrade.

**Verification required:**

1. Compile all assemblies/existential calls and fixtures; login/email/phone/signup/bootstrap/refresh all use same adoption contract.
2. Pending verification never adopts; missing required authenticated fields fail visibly.
3. A→B login with B missing refresh cannot reuse A refresh; storage failure never emits loginSucceeded.

**Evidence qualification:** Confirmed source dependency; failure scenarios require execution


<a id="s007"></a>
### S007 — Signup completion acknowledgement controls reset and account-recovery UX

**Origin blocks:**

- [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupPresenter.swift:95–98](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupPresenter.swift#L95-L98)
- [ios-app/Muses3/Application/DependencyInjection/Assembly/Auth/SignupAssembly.swift:45–52](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/DependencyInjection/Assembly/Auth/SignupAssembly.swift#L45-L52)
- [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupProfilePhotoAndGuidelinesPresenterLogic.swift:132–153](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupProfilePhotoAndGuidelinesPresenterLogic.swift#L132-L153)

**Current named contracts:** `onSignupCompleted: ((UserID,String,Date,String?,Date?) -> Void)?`; `resetForFreshSignupStart`; `telemetry.signupCompleted`; `flow draftId`; `accessTokenExpiresAt/refreshTokenExpiresAt`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupProfilePhotoAndGuidelinesPresenterLogic.swift:123–153](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupProfilePhotoAndGuidelinesPresenterLogic.swift#L123-L153) | Server finalization result is received, completed telemetry emitted, flow reset at140, callback invoked afterward |
| [ios-app/Muses3/Application/DependencyInjection/Assembly/Auth/SignupAssembly.swift:47–51](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/DependencyInjection/Assembly/Auth/SignupAssembly.swift#L47-L51) | Callback ignores refresh expiry via underscore and has no error result |
| [server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift:167–190](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift#L167-L190) | Account has already committed; separate auth issuance/response may fail |
| [ios-app/Muses3/Application/Navigation/Services/AppCoordinator.swift:79–117](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Navigation/Services/AppCoordinator.swift#L79-L117) | Session publication transitions root to home |

**If changed alone:**

1. Making callback async/throwing without changing declaration, assignment and invocation fails compilation.
2. Resetting before persistence acknowledgement destroys client draft/completion recovery context; retrying account creation after local storage failure can create conflict/duplicate attempts.
3. Removing signupCompleted indiscriminately loses legitimate account-created evidence even if session adoption fails.

**Coordinated edits, correct resulting behavior, and order:**

1. Define completion acknowledgement contract and update presenter property, assembly closure and invoking method together.
2. Separate account-finalized outcome from session-adopted outcome; retain immutable receipt/context until adoption or explicit recovery action.
3. Preserve refresh expiry rather than discarding it. Await adoption before reset/navigation/session-success telemetry.
4. Coordinate with category7 idempotent finalization receipt/login recovery; a completed account is not rolled back because Keychain fails.
5. No source compatibility wrapper should turn failed adoption into success. Rollback must preserve completed-account recovery rather than re-running signup.

**Verification required:**

1. Finalize account then inject Keychain failure: account-created evidence remains, session is not published, context offers safe recovery.
2. Missing callback/deallocated owner fails explicitly rather than dropping completion.
3. Repeated recovery produces one user and one adopted valid bundle.

**Evidence qualification:** Confirmed source dependency; failure scenarios require execution


<a id="s008"></a>
### S008 — Generation fencing must protect success, terminal failure and cleanup

**Origin blocks:**

- [ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift:48–70](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift#L48-L70)
- [ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift:82–114](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift#L82-L114)
- [ios-app/Muses3/Application/Session/Services/SessionManager.swift:205–275](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Session/Services/SessionManager.swift#L205-L275)

**Current named contracts:** `refreshTask`; `currentSession?.userID ?? fallbackUserID`; `session generation`; `credential revision`; `Task cancellation`; `forceSignOutAfterAuthFailure`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Features/Authentication/Login/LoginInteractor.swift:68–127](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Login/LoginInteractor.swift#L68-L127) | Login authenticates then starts session and separately conditionally stores refresh token |
| [ios-app/Muses3/Features/Authentication/EmailVerification/EmailVerificationInteractor.swift:65–123](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/EmailVerification/EmailVerificationInteractor.swift#L65-L123) | Email verification adopts token/expiry and separately saves optional refresh then signals success |
| [ios-app/Muses3/Features/Authentication/PhoneVerification/PhoneVerificationInteractor.swift:100–158](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/PhoneVerification/PhoneVerificationInteractor.swift#L100-L158) | Phone verification performs parallel adoption and analytics/presenter success |
| [ios-app/Muses3/Application/DependencyInjection/Assembly/Auth/SignupAssembly.swift:45–52](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/DependencyInjection/Assembly/Auth/SignupAssembly.swift#L45-L52) | Signup closure publishes access session before separately saving optional refresh |
| [ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift:104–114](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift#L104-L114) | Refresh adopts response after HTTP await |
| [ios-app/Muses3/Application/Session/Services/SessionBootstrapService.swift:68–92](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Session/Services/SessionBootstrapService.swift#L68-L92) | Bootstrap reconstructs AuthSession from UserDefaults then adopts |
| [ios-app/Muses3/Application/AppRoot/AppRootState.swift:109–117](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/AppRoot/AppRootState.swift#L109-L117) | Late failed refresh can clear whichever user is now current |
| [ios-app/Muses3/Infrastructure/Networking/VaporAPIClient.swift:21–36](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/VaporAPIClient.swift#L21-L36) | Gate task slot is shared across identities |
| [ios-app/Muses3/Application/Session/Services/SessionManager.swift:162–175](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Session/Services/SessionManager.swift#L162-L175) | Every adoption currently constructs a fresh local SessionID |

**If changed alone:**

1. MainActor serializes execution between awaits, not the whole network operation; it does not stop A response being adopted into B state.
2. Cancelling a timer/network task alone cannot prevent a response already committed by server; ignored sleep cancellation restarts retries.
3. A late old task setting refreshTask=nil can erase newer task tracking if task ownership is not checked.
4. Guarding only refresh success leaves late401 and login/verification/signup completions able to alter a newer account.

**Coordinated edits, correct resulting behavior, and order:**

1. Introduce an opaque local generation plus credential revision; capture before network work, advance on logout/account replacement/terminal teardown.
2. Bind both coalescing gates and task cleanup to matching context; old tasks cannot join or remove new tasks.
3. Validate generation/identity before any credential save, terminal clear or caller success publication; use original authoritative identity, not post-await current user.
4. Propagate cancellation distinctly and check it after network and backoff. Keep generation check as final correctness barrier.
5. Apply to every adoption caller in S006 and pending logout mutation in S014. This is client-local state, no persistent schema required unless a durable job stores owner revision.

**Verification required:**

1. Hold response A→logout, A→B login, old failure→new login, logout during backoff, old completion after new task created.
2. Assert no stale writes, clears, success telemetry or gate-slot cleanup; server cancellation side effects handled by category7.

**Evidence qualification:** Confirmed source dependency; failure scenarios require execution


<a id="s009"></a>
### S009 — Session-scoped purge requires record ownership before activation

**Origin blocks:**

- [ios-app/Muses3/Application/Session/Services/SessionManager.swift:205–226](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Session/Services/SessionManager.swift#L205-L226)
- [ios-app/Muses3/PlatformCore/Storage/OfflineQueue.swift:10–43](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/Storage/OfflineQueue.swift#L10-L43)
- [ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift:179–198](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift#L179-L198)
- [ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift:219–259](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift#L219-L259)

**Current named contracts:** `FeatureStateSnapshotRecord.featureKey`; `RetryOperationRecord.operationID`; `OfflineQueueItem.id/operation/payload`; `OfflineQueueCoordinator.replayDueItems`; `pending revocation scope`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Infrastructure/OfflineQueue/OfflineQueueCoordinator.swift:26–58](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/OfflineQueue/OfflineQueueCoordinator.swift#L26-L58) | Coordinator currently enqueues/replays unscoped records; no live constructor/replay caller found |
| [ios-app/Muses3/PlatformCore/LoggingTracking/ObservabilityCenter.swift:48–52](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/LoggingTracking/ObservabilityCenter.swift#L48-L52) | Actual snapshot store consumer is diagnostics |
| [ios-app/Muses3/Application/MainTabs/MainTabShellView.swift:145–155](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/MainTabs/MainTabShellView.swift#L145-L155) | Current profile StateObject graph is built for a userID |
| [ios-app/Muses3/Application/Navigation/Services/AppCoordinator.swift:102–117](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Navigation/Services/AppCoordinator.swift#L102-L117) | Logout/account switch replaces authenticated root |

**If changed alone:**

1. Adding account fields to Codable records without migration can discard or fail decoding installed collections.
2. Purging all local data can erase undelivered revocation intent or required diagnostic evidence.
3. Scoping reads but leaving replay unscoped allows A writes to execute with B credentials once a business replay caller activates.

**Coordinated edits, correct resulting behavior, and order:**

1. Invalidate generation/cancel private work before clearing private memory; give retained profile graphs identity keyed by user/session generation.
2. Before private snapshots/business queues activate, version records with owner and idempotency scope and apply it in read/write/replay/removal, not only at enqueue.
3. Treat existing diagnostics snapshots under their actual policy. No current cross-account profile-cache/replay exploit is established.
4. Migrate or quarantine unowned legacy user-private records; do not guess owner from current login. Keep revocation queue independent.
5. Coordinate category10 store APIs; no need to build a new cache subsystem.

**Verification required:**

1. Future A→logout→B cannot read or execute A private records; unowned legacy records do not become B records.
2. Current diagnostics retention and pending revocations remain intact.

**Evidence qualification:** Confirmed unscoped record shapes; business replay and private-profile snapshot activation not found, so security consequence is pre-activation risk


<a id="s016"></a>
### S016 — Transition telemetry must describe committed cause without changing required retention

**Origin blocks:**

- [ios-app/Muses3/Application/Session/Services/SessionManager.swift:57–68](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Session/Services/SessionManager.swift#L57-L68)
- [ios-app/Muses3/Application/Session/Services/SessionManager.swift:118–154](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Session/Services/SessionManager.swift#L118-L154)
- [ios-app/Muses3/Application/Session/Services/SessionManager.swift:205–275](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Session/Services/SessionManager.swift#L205-L275)

**Current named contracts:** `trackSession(.restored/.refreshStarted/.refreshSucceeded/.logout/.forcedSignout)`; `InfrastructureTelemetry`; `CorrelationContext.sessionId/userId`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Features/Authentication/Login/LoginInteractor.swift:116–127](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Login/LoginInteractor.swift#L116-L127) | Caller independently emits login success after nonthrowing adoption |
| [ios-app/Muses3/Features/Authentication/EmailVerification/EmailVerificationInteractor.swift:112–123](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/EmailVerification/EmailVerificationInteractor.swift#L112-L123) | Emits login+verification success |
| [ios-app/Muses3/Features/Authentication/PhoneVerification/PhoneVerificationInteractor.swift:146–158](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/PhoneVerification/PhoneVerificationInteractor.swift#L146-L158) | Emits analytics+login+verification success |
| [ios-app/Muses3/Application/Session/Services/SessionBootstrapService.swift:86–92](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Session/Services/SessionBootstrapService.swift#L86-L92) | Bootstrap emits restored while manager emits refresh events |
| [ios-app/Muses3/Application/Session/Services/SessionManager.swift:258–275](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Session/Services/SessionManager.swift#L258-L275) | Forcedsignout emits then endSession emits logout |

**If changed alone:**

1. Removing duplicate names without defining operation-vs-transition boundaries can remove required audit evidence or break catalog/consumer assumptions.
2. Asynchronous telemetry tasks can report success after superseded/persistence-failed adoption if they read mutable context later.
3. Replacing locally random sessionId with server sid changes correlation meaning and must not silently join unrelated legacy records.

**Coordinated edits, correct resulting behavior, and order:**

1. Define committed transition cause in one owner; capture immutable identity/generation/context before asynchronous recording.
2. Retain distinct login attempt/verification outcome vs session transition where useful; one terminal transition per operation, no invented refresh for every adoption.
3. Coordinate existing catalog/constants/consumer expectations under category12; preserve required security/audit retention while excluding tokens.
4. Document old/new correlation ID semantics during stableSID rollout rather than rewriting historical records.

**Verification required:**

1. Storage failure/superseded response emits no committed success; terminal signout produces one declared transition.
2. Login/bootstrap/refresh/logout correlation and catalog parity checked without deleting required security events.

**Evidence qualification:** Confirmed source dependency; failure scenarios require execution


<a id="category-5"></a>
## Category 5 — Logout and server revocation

<a id="s010"></a>
### S010 — Stable backend session identity links family, JWT sid and lifetime

**Origin blocks:**

- [server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift:86–111](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift#L86-L111)
- [server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift:294–324](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift#L294-L324)
- [server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift:496–604](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift#L496-L604)

**Current named contracts:** `IssuedAuthSessionBundle.sessionID`; `RefreshTokenFamily.familyID/user/id`; `IssuedRefreshToken.recordID`; `JWT claims.sid`; `Session.id/createdAt/lastSeenAt`; `enforceSessionLifetimesForRefreshRotation`; `upsertActiveSessionActivity`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [server/Sources/MusesServer/Modules/Auth/Models/RefreshTokenFamily.swift:14–79](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Models/RefreshTokenFamily.swift#L14-L79) | Family has user and lineage but no stable Session association |
| [server/Sources/MusesServer/Modules/Auth/Services/RefreshTokenFamilyStore.swift:12–40](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/RefreshTokenFamilyStore.swift#L12-L40) | Core issuance constructs model and return value without Session |
| [server/Sources/MusesServer/Modules/Auth/Services/RefreshTokenFamilyStore.swift:163–196](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/RefreshTokenFamilyStore.swift#L163-L196) | Request wrapper and IssuedRefreshToken shape must carry binding |
| [server/Sources/MusesServer/Modules/Auth/Migrations/CreateRefreshTokenFamily.swift:7–27](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Migrations/CreateRefreshTokenFamily.swift#L7-L27) | Existing deployed table requires additive association migration |
| [server/Sources/MusesServer/Core/Security/JWTManager.swift:270–301](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Core/Security/JWTManager.swift#L270-L301) | JWT emission serializes sid and verifies UUID |
| [server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift:383–449](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift#L383-L449) | Rotation inherits family and must retain stable Session binding |
| [server/Tests/MusesServerTests/SOC2/AuthRefreshTokenBundleContractTests.swift:55–80](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Tests/MusesServerTests/SOC2/AuthRefreshTokenBundleContractTests.swift#L55-L80) | Existing test explicitly expects sid==active refresh row ID |
| [server/Tests/MusesServerTests/SOC2/AuthRefreshTokenBundleContractTests.swift:114–145](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Tests/MusesServerTests/SOC2/AuthRefreshTokenBundleContractTests.swift#L114-L145) | Route test also asserts rotating row identity |
| [server/Tests/MusesServerTests/SOC2/AuthRefreshTokenBundleContractTests.swift:303–331](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Tests/MusesServerTests/SOC2/AuthRefreshTokenBundleContractTests.swift#L303-L331) | Chained refresh explicitly expects changing sid |

**If changed alone:**

1. Changing sid alone makes current tests fail and leaves family lifetime/revocation unable to identify the intended device.
2. Requiring a nonnull session column before old app servers stop issuing unlinked rows breaks mixed-version writes.
3. Creating another Session on every rotation resets createdAt/device-session identity and may evade intended absolute lifetime or inflate list/concurrency accounting.
4. Backfilling by user alone falsely pairs unrelated devices; old stable-Session and token-record sid schemes coexist in history.

**Coordinated edits, correct resulting behavior, and order:**

1. Define stable Session as revocable device/session authority; token rows are rotating history, familyID is lineage, local generation is separate.
2. Add nullable indexed Session association using a new migration; deploy writers/rotation that preserve binding and return stable identity.
3. Issue initial Session+bound family atomically; rotate under same Session/family lock, validate that Session user/revocation/lifetime, update activity without creating a fresh Session each rotation (category7 transaction unit).
4. Backfill only provable relationships; unresolvable legacy families require bounded documented expiry/revocation/reauthentication, never arbitrary assignment.
5. Update all issueToken wrappers, return model, direct test seed helpers, JWT issuers and sid assertions together. Existing tests encode old behavior, not merely missing coverage.
6. After old writers drain and legacy policy resolves, enforce required foreign key. Keep migration additive for rollback; reverting sid semantics after new sessions exist requires explicit compatibility routing, not restoring old code blindly.

**Verification required:**

1. New signup/login→multiple refreshes retain same sid/createdAt while tokens rotate; independent devices retain distinct sessions.
2. Production PostgreSQL races logout/refresh and lifetime tests prove one authority.
3. Migration rehearsals include mixed writers, provable backfill, unresolvable rows and rollback reader compatibility.

**Evidence qualification:** Confirmed source dependency; failure scenarios require execution


<a id="s011"></a>
### S011 — Revocation scope changes tests and every session-management endpoint

**Origin blocks:**

- [server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift:146–186](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift#L146-L186)
- [server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift:204–275](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift#L204-L275)
- [server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift:327–361](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift#L327-L361)

**Current named contracts:** `revokeSession`; `revokeOtherSessions`; `revokeAll`; `logoutCurrentSession`; `RefreshTokenFamilyStore.revokeAllForUser`; `currentSessionIdentity`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [server/Sources/MusesServer/Modules/Auth/Controllers/AuthController.swift:242–310](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Controllers/AuthController.swift#L242-L310) | HTTP logout/revoke-one/revoke-others/revoke-all supply actor/sid and return result |
| [server/Sources/MusesServer/Modules/Auth/Services/RefreshTokenFamilyStore.swift:139–158](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/RefreshTokenFamilyStore.swift#L139-L158) | Existing helper intentionally revokes user-wide families |
| [server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift:190–201](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift#L190-L201) | Extracts sid by validating access JWT |
| [server/Tests/MusesServerTests/SOC2/LogoutRefreshFamilyCoverageTests.swift:8–90](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Tests/MusesServerTests/SOC2/LogoutRefreshFamilyCoverageTests.swift#L8-L90) | Tests expect all user families revoked even with arbitrary/absent Session IDs |
| [server/Tests/MusesServerTests/SOC2/LogoutRefreshFamilyCoverageTests.swift:124–166](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Tests/MusesServerTests/SOC2/LogoutRefreshFamilyCoverageTests.swift#L124-L166) | Route test asserts no user family survives |
| [server/Tests/MusesServerTests/SOC2/SessionLogoutJWTCoverageTests.swift:8–54](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Tests/MusesServerTests/SOC2/SessionLogoutJWTCoverageTests.swift#L8-L54) | Logout JWT test asserts every user family revoked |
| [server/Tests/MusesServerTests/SOC2/SessionRevokeOthersJWTCoverageTests.swift:8–50](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Tests/MusesServerTests/SOC2/SessionRevokeOthersJWTCoverageTests.swift#L8-L50) | Tests current-session preservation but require family assertions after binding |

**If changed alone:**

1. Changing ordinary logout from user-wide to Session-scoped without binding S010 cannot prove which families to revoke.
2. Changing revoke-one Session only lets its family refresh using another active Session under current lifetime policy.
3. Current tests deliberately assert broad logout behavior; changing them without a declared product scope decision hides regression rather than repairing semantics.
4. Post-commit audit failure can produce failed HTTP response although revocation already occurred.

**Coordinated edits, correct resulting behavior, and order:**

1. Choose/document ordinary logout scope: recommended current-session, with explicit revoke-all for account-wide action. Existing behavior disagreement is confirmed; product-wide logout itself is not inherently invalid if accurately named.
2. Apply Session+family revocation in same transaction for exact scope; coordinate locks with rotation and retain idempotent already-revoked result.
3. Update controllers, response reason/count semantics, audit result scope and tests for two same-user devices plus another account.
4. Keep user-wide helper for explicit revoke-all/security actions; use bound family/session helper for one/others.
5. Deploy after binding readers/writers and legacy handling; rollback must not turn one-device logout into unintended global logout or revive revoked families.

**Verification required:**

1. Two devices A/B: logoutA blocks A access+refresh, B survives; revokeOthers preserves current; revokeAll blocks both.
2. Repeated revoke and post-commit audit failure have safe documented response semantics.
3. Independent transaction query confirms persisted revocation and other-user isolation.

**Evidence qualification:** Confirmed source dependency; failure scenarios require execution


<a id="s012"></a>
### S012 — JWT revocation lookup must distinguish missing state from dependency outage

**Origin blocks:**

- [server/Sources/MusesServer/Middleware/JWTMiddleware.swift:145–202](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Middleware/JWTMiddleware.swift#L145-L202)

**Current named contracts:** `JWTAccessTokenAuthMiddleware.respond`; `BearerValidationFailureMode`; `claims.sub/sid`; `request.authenticatedActor`; `Session.find`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [server/Sources/MusesServer/Bootstrap/configure.swift:31–35](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Bootstrap/configure.swift#L31-L35) | Installs JWT middleware globally |
| [server/Sources/MusesServer/Middleware/AuthGuardMiddleware.swift:25–48](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Middleware/AuthGuardMiddleware.swift#L25-L48) | Protected routes require the actor populated upstream |
| [server/Sources/MusesServer/Modules/Auth/Controllers/AuthController.swift:38–44](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Controllers/AuthController.swift#L38-L44) | Session management protection consumes actor/sid |
| [server/Sources/MusesServer/Modules/Profiles/Controllers/OwnerProfileController.swift:31–40](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Profiles/Controllers/OwnerProfileController.swift#L31-L40) | Owner read separately validates token sub |
| [server/Tests/MusesServerTests/SOC2/JWTAccessTokenAuthMiddlewareTests.swift:36–65](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Tests/MusesServerTests/SOC2/JWTAccessTokenAuthMiddlewareTests.swift#L36-L65) | Existing valid-JWT test needs a valid bound Session fixture when absent rows no longer authenticate |

**If changed alone:**

1. Unconditionally throwing401 for DB errors forces client terminal recovery/signout during outage.
2. Treating absent rows as acceptable undermines stable Session revocation; enforcing presence before legacy sid migration can mass-logout installed users.
3. Global middleware strictness can block public login/refresh carrying a stale bearer unless request auth policy remains explicit.
4. Tests currently using only signed tokens/test actor injection can fail after real Session validation or bypass the new control entirely.

**Coordinated edits, correct resulting behavior, and order:**

1. After S010 legacy rollout, validate known Session matches user, revocation and lifetime rather than try?-collapsing all database outcomes.
2. Represent dependency outage as recoverable503; absent/invalid/revoked session remains unauthorized under protected route policy.
3. Preserve anonymous public-route pass-through while never hydrating actor for rejected sid; centralize owner claims consumption to validated request context when practical.
4. Update real middleware fixtures to persist Sessions and add full-composition route tests, retaining negative actor-header protections.
5. During rollback keep additive sid compatibility and expired/invalidSession rejection; do not reopen missing-session fail-open to rescue deployment failures.

**Verification required:**

1. Known valid/revoked/missing/wrong-owner/expired Session fixtures, DB connection failure, public no-bearer and stale-bearer behavior.
2. Composed JWT→AuthGuard→owner/session endpoints return agreed401/403/503 and client does not clear credentials on503.

**Evidence qualification:** Confirmed source dependency; failure scenarios require execution


<a id="s013"></a>
### S013 — One explicit client logout operation spans sidebar, Settings and lifecycle

**Origin blocks:**

- [ios-app/Muses3/Application/Sidebar/SidebarPresenter.swift:38–71](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Sidebar/SidebarPresenter.swift#L38-L71)
- [ios-app/Muses3/Features/Settings/SettingsInteractor.swift:44–46](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Settings/SettingsInteractor.swift#L44-L46)

**Current named contracts:** `SidebarPresenter.confirmLogout`; `SettingsInteracting.signOut`; `SessionManaging.endSession`; `apiClient.logout(bearerToken:)`; `PendingLogoutService`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Features/Settings/SettingsPresenter.swift:54–67](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Settings/SettingsPresenter.swift#L54-L67) | Displays logout failure but current interactor only clears local state |
| [ios-app/Muses3/Application/MainTabs/MainTabShellView.swift:35–48](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/MainTabs/MainTabShellView.swift#L35-L48) | Constructs sidebar presenter with SessionManaging/APIClient |
| [ios-app/Muses3/Application/AppRoot/AppRootState.swift:100–127](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/AppRoot/AppRootState.swift#L100-L127) | Root retains shared auth API and signup graph |
| [ios-app/Muses3/Muses3App.swift:68–80](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Muses3App.swift#L68-L80) | Constructs pending service/lifecycle with same auth client |
| [ios-app/Muses3/Application/Session/Services/SessionManager.swift:205–226](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Session/Services/SessionManager.swift#L205-L226) | Current local teardown clears tokens then publishes nil |

**If changed alone:**

1. Moving network revocation into SessionManager.endSession without reason/scope distinctions would also send logout on every terminal failure/expiry and could recurse through recovery.
2. Adding a required logout dependency only to sidebar initializer breaks its shell construction; Settings remains divergent if not updated.
3. Clearing active credentials before durably recording intent loses server revocation on process termination; blocking all UI until network responds harms offline logout.

**Coordinated edits, correct resulting behavior, and order:**

1. Keep low-level local teardown distinct from explicit user logout orchestration in existing Application services.
2. Inject one operation through root, shell/sidebar and Settings assembly when active; reuse exact captured identity/revocation context.
3. Persist revocation intent first, invalidate generation/cancel private work, erase active bundle with error handling, publish local logged-out state, then deliver/ack intent.
4. UI confirmation remains sidebar concern; Settings invokes same operation and reports local erase/persistence failures honestly.
5. Server revocation contract S010–S015 deploys before claiming durable session-scoped logout; client-local step ordering and owner generation can ship independently.

**Verification required:**

1. Sidebar and activated Settings produce identical local+remote scope; offline UI exits promptly after durable intent.
2. Kill between each stage; intent survives and active generation cannot revive.
3. Late A logout completion never changes B live bundle.

**Evidence qualification:** Confirmed source dependency; failure scenarios require execution


<a id="s014"></a>
### S014 — Pending revocation collection needs identity-based acknowledgement and migration

**Origin blocks:**

- [ios-app/Muses3/Infrastructure/Networking/AuthTokenStore.swift:220–266](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/AuthTokenStore.swift#L220-L266)
- [ios-app/Muses3/Application/Session/Services/PendingLogoutService.swift:37–55](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Session/Services/PendingLogoutService.swift#L37-L55)
- [ios-app/Muses3/Application/Sidebar/SidebarPresenter.swift:51–70](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Sidebar/SidebarPresenter.swift#L51-L70)

**Current named contracts:** `pendingRevocationAccount=pendingRevocationToken`; `savePendingRevocationToken`; `readPendingRevocationToken`; `clearPendingRevocationToken`; `drainIfNeeded`; `revocation intent ID`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Muses3App.swift:68–71](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Muses3App.swift#L68-L71) | Pending service shares active token store/API |
| [ios-app/Muses3/Application/Lifecycle/AppLifecycleManager.swift:44–45](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Lifecycle/AppLifecycleManager.swift#L44-L45) | Launch drains intent before bootstrap |
| [ios-app/Muses3/Application/Lifecycle/AppLifecycleManager.swift:63–70](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Lifecycle/AppLifecycleManager.swift#L63-L70) | Long background path also drains then bootstraps |
| [ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+Logout.swift:17–44](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BLogout.swift#L17-L44) | Async request returns success without scoped acknowledgement |

**If changed alone:**

1. Single-slot replacement overwrites A with B; delayed drainA then unconditionally clearing slot removes newly queued B.
2. Changing the stored format but leaving readPendingRevocationToken returnString compiles only via lossy adapter and cannot remove exactly acknowledged record.
3. Concurrent launch/foreground drain may send duplicate requests; idempotent server result and queue claim/ack identity are required.
4. Legacy pending bearer may already be expired and cannot magically become a new refresh proof; migration must not falsely mark it revoked.

**Coordinated edits, correct resulting behavior, and order:**

1. Add bounded versioned collection of immutable ID, user/session scope, exact authorized revocation proof and retry state; serialize updates in storage owner.
2. Persist before local erase; read/claim due intents, deliver captured immutable request, remove only matching acknowledged ID. Do not erase active credentials from queue callbacks.
3. Migrate pendingRevocationToken only after new collection write succeeds; keep old unresolved bearer intent classified honestly until explicit protocol can resolve or expiration policy concludes it.
4. Separate active bundle clearing from revocation queue retention. Apply count/age limits with explicit unresolved handling, not silent success.
5. On rollback retain collection reader/drainer or drain before installing legacy code; do not down-convert multiple intents into one slot.

**Verification required:**

1. A queued→drain suspended→B queued→A ack leaves B; A/B late failure orders; duplicate drain; write/delete failures; kill after remote commit before ack.
2. Migration with expired legacy token does not claim completed family revocation.

**Evidence qualification:** Confirmed source dependency; failure scenarios require execution


<a id="s015"></a>
### S015 — Expired bearer401 is not a revocation acknowledgement; wire protocol must be coordinated

**Origin blocks:**

- [ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+Logout.swift:17–44](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BLogout.swift#L17-L44)
- [ios-app/Muses3/Infrastructure/Networking/Core/APIClient.swift:205–216](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Core/APIClient.swift#L205-L216)

**Current named contracts:** `logout(bearerToken:) async throws -> Void`; `LogoutResponseDTO.loggedOut/reason`; `BearerAuthorization`; `AuthGuardMiddleware`; `revocation proof/receipt`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [server/Sources/MusesServer/Modules/Auth/Controllers/AuthController.swift:38–43](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Controllers/AuthController.swift#L38-L43) | Logout currently protected by normal authenticated group |
| [server/Sources/MusesServer/Modules/Auth/Controllers/AuthController.swift:242–250](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Controllers/AuthController.swift#L242-L250) | Handler only executes after valid actor, derives sid from JWT |
| [server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift:190–201](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift#L190-L201) | Expired JWT gives nil session identity |
| [server/Sources/MusesServer/Modules/Auth/DTOs/SessionManagementDTOs.swift:66–69](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/DTOs/SessionManagementDTOs.swift#L66-L69) | Current result has no revocation intent/session scope |
| [ios-app/Muses3/Application/Session/Services/PendingLogoutService.swift:47–51](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Session/Services/PendingLogoutService.swift#L47-L51) | Any helper success deletes queued slot |
| [server/Tests/MusesServerTests/SOC2/SessionLogoutJWTCoverageTests.swift:95–118](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Tests/MusesServerTests/SOC2/SessionLogoutJWTCoverageTests.swift#L95-L118) | Existing test explicitly proves expired JWT yields nil identity |

**If changed alone:**

1. ServerAuthGuard can reject an expired JWT before logout code runs while refresh family remains valid; accepting401 as success drops required revocation.
2. Reusing current access-token recovery while logging out reauthenticates a session the user just ended.
3. Changing helper to return a receipt without APIClient/protocol/callers fails compilation; client-required receipt before server rollout fails decode.
4. Allowing unauthenticated arbitrary session IDs to revoke would create a new cross-user logout vulnerability.

**Coordinated edits, correct resulting behavior, and order:**

1. Define bounded authorized revocation proof usable after access expiry and limited to the one issuing session/family; do not grant access-token issuance or arbitrary user revocation.
2. Add server endpoint/variant validating proof, exact scope and idempotent terminal receipt. Keep existing bearer endpoint compatible for online old clients during rollout.
3. Deploy server first, then APIClient/logout transport/request+response DTO and queue callers; decode acknowledged/already-revoked/retry-later/invalid proof explicitly.
4. Never mark arbitrary401 as family revoked. Keep revocation transport outside session recovery, using captured proof rather than current Keychain token.
5. Rollback keeps endpoint/proof verification long enough to drain issued capabilities; revoke/expire capabilities deliberately if retiring protocol. Log receipts without secrets.

**Verification required:**

1. Expired access plus live family successfully revokes through allowed proof; wrong-user/session proof rejected.
2. Old client/bearer endpoint and new receipt client tested during mixed rollout.
3. Repeated intent returns same terminal scope; offline/429 preserves intent; no logout request mints a new session.

**Evidence qualification:** Confirmed source dependency; failure scenarios require execution


<a id="category-6"></a>
## Category 6 — Signup validation and progression

<a id="a001"></a>
### A001 — A shared draft guard changes the protocol of every continuation, not only its status checks

**Origin blocks:**

- [server/Sources/MusesServer/Modules/Auth/Services/SignupUsernameService.swift:37–101](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupUsernameService.swift#L37-L101)
- [server/Sources/MusesServer/Modules/Auth/Services/SignupPasswordService.swift:34–63](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupPasswordService.swift#L34-L63)
- [server/Sources/MusesServer/Modules/Auth/Services/SignupDisplayNameService.swift:35–72](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupDisplayNameService.swift#L35-L72)
- [server/Sources/MusesServer/Modules/Auth/Services/SignupLocationService.swift:14–58](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupLocationService.swift#L14-L58)
- [server/Sources/MusesServer/Modules/Auth/Services/SignupRoleService.swift:12–50](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupRoleService.swift#L12-L50)
- [server/Sources/MusesServer/Modules/Auth/Services/SignupInterestsService.swift:12–51](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupInterestsService.swift#L12-L51)
- [server/Sources/MusesServer/Modules/Auth/Services/SignupProfilePhotoService.swift:14–62](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupProfilePhotoService.swift#L14-L62)
- [server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift:15–44](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift#L15-L44)
- [server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift:87–130](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift#L87-L130)

**Current named contracts:** `SignupDraft.status`; `signupMethod`; `emailVerified`; `phoneVerified`; `expiresAt`; `currentStep`; `SignupStep.hasReached`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [server/Sources/MusesServer/Modules/Auth/Controllers/AuthController.swift:106–227](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Controllers/AuthController.swift#L106-L227) | Every signup controller forwards DTOs into focused services/facade. |
| [server/Sources/MusesServer/Modules/Auth/Services/AuthService.swift:78–208](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/AuthService.swift#L78-L208) | Facade must carry typed authorized context and same transaction/clock decision. |
| [server/Sources/MusesServer/Modules/Auth/Services/VerificationService.swift:309–343](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/VerificationService.swift#L309-L343) | Verify/resend need method/channel agreement but have a legitimate pre verification lifecycle. |
| [server/Sources/MusesServer/Modules/Auth/Services/VerificationService.swift:440–473](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/VerificationService.swift#L440-L473) | Verify/resend need method/channel agreement but have a legitimate pre verification lifecycle. |
| [server/Sources/MusesServer/Modules/Auth/Services/SignupDraftService.swift:257–355](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupDraftService.swift#L257-L355) | Back shares same lock/revision and downstream invalidation rules. |
| [server/Sources/MusesServer/Modules/SharedDomain/Services/MediaService.swift:72–92](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/SharedDomain/Services/MediaService.swift#L72-L92) | Presign consumes lifecycle decision before grant creation. |

**If changed alone:**

1. Blanket verified-only guard on verify/resend prevents the user ever verifying.
2. Exact-step equality applied without A003 breaks ordinary debounced username edits and retries.
3. Lock obtained before password hashing and held through provider work causes avoidable content i on; unlocked recheck permits stale writes.

**Coordinated edits, correct resulting behavior, and order:**

1. Define operation-specific allowed state and transaction owner, then update all focused services/facade/controller with shared guard.
2. Capture clock under lock; do expensive work outside critical section where safe and revalidate exact draft/revision at commit.
3. Keep method-specific verify/resend exceptions explicit; finalization independently validates all prerequisites.

**Verification required:**

1. Table of every operation×status×verified method×expiry×step; concurrent Back/Continue/hash completion; unchanged rows after rejected write.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="a002"></a>
### A002 — Draft capability storage and transport must migrate together for all11 requests

**Origin blocks:**

- [server/Sources/MusesServer/Modules/Auth/Services/SignupDraftService.swift:99–128](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupDraftService.swift#L99-L128)
- [server/Sources/MusesServer/Modules/Auth/Services/SignupDraftService.swift:174–181](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupDraftService.swift#L174-L181)
- [server/Sources/MusesServer/Modules/Auth/Models/SignupDraft.swift:43–47](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Models/SignupDraft.swift#L43-L47)
- [server/Sources/MusesServer/Modules/Auth/Migrations/CreateSignupDraft.swift:28–29](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Migrations/CreateSignupDraft.swift#L28-L29)
- [server/Sources/MusesServer/Modules/Auth/Migrations/CreateSignupDraft.swift:53–53](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Migrations/CreateSignupDraft.swift#L53-L53)
- [server/Sources/MusesServer/Modules/Auth/Controllers/AuthController.swift:22–37](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Controllers/AuthController.swift#L22-L37)
- [server/Sources/MusesServer/Modules/Auth/Controllers/AuthController.swift:106–227](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Controllers/AuthController.swift#L106-L227)

**Current named contracts:** `draftToken`; `draftId`; `SignupStartResponseDTO`; `SignupFlowState.draftToken`; `authorized draft context`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Features/Authentication/Signup/Core/SignupFlowState.swift:43–49](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/Core/SignupFlowState.swift#L43-L49) | Capability must remain associated with originating draft and clear on reset. |
| [ios-app/Muses3/Features/Authentication/Signup/Core/SignupFlowState.swift:128–146](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/Core/SignupFlowState.swift#L128-L146) | Capability must remain associated with originating draft and clear on reset. |
| [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupIdentifierPresenterLogic.swift:165–166](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupIdentifierPresenterLogic.swift#L165-L166) | Start response stores draftToken; preserve field contract. |
| [ios-app/Muses3/Infrastructure/Networking/Core/APIClient.swift:74–171](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Core/APIClient.swift#L74-L171) | All 11 draft request protocol methods and their DTO callers need request context. |
| [ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+SignupVerification.swift:47–93](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BSignupVerification.swift#L47-L93) | Verify/resend/back must carry capability, including navigation Back. |
| [ios-app/Muses3/Infrastructure/Networking/Media/VaporAPIClient+Media.swift:34–52](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Media/VaporAPIClient%2BMedia.swift#L34-L52) | Public photo presign is also draft-authorized. |
| [server/Sources/MusesServer/Modules/Auth/Services/AuthService.swift:78–208](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/AuthService.swift#L78-L208) | Facade must not re introduce UUID-only bypass after controller guard. |
| [server/Sources/MusesServer/Modules/Auth/DTOs/SignupUsernameCheckRequestDTO.swift:10–18](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/DTOs/SignupUsernameCheckRequestDTO.swift#L10-L18) | Current body fields: draftId: UUID, username: String. These remain request-specific data; the proposed draft capability is verified through the shared header/context. Update controller/context and corresponding client API caller together; do not accidentally rename these wire keys. |
| [server/Sources/MusesServer/Modules/Auth/DTOs/SignupPasswordRequestDTO.swift:7–14](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/DTOs/SignupPasswordRequestDTO.swift#L7-L14) | Current body fields: draftId: UUID, password: String. These remain request-specific data; the proposed draft capability is verified through the shared header/context. Update controller/context and corresponding client API caller together; do not accidentally rename these wire keys. |
| [server/Sources/MusesServer/Modules/Auth/DTOs/SignupDisplayNameRequestDTO.swift:10–18](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/DTOs/SignupDisplayNameRequestDTO.swift#L10-L18) | Current body fields: draftId: UUID, displayName: String. These remain request-specific data; the proposed draft capability is verified through the shared header/context. Update controller/context and corresponding client API caller together; do not accidentally rename these wire keys. |
| [server/Sources/MusesServer/Modules/Auth/DTOs/SignupLocationRequestDTO.swift:5–20](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/DTOs/SignupLocationRequestDTO.swift#L5-L20) | Current body fields: draftId: UUID, locationPermissionGranted: Bool, countryCode: String?, regionCode: String?, city: String?. These remain request-specific data; the proposed draft capability is verified through the shared header/context. Update controller/context and corresponding client API caller together; do not accidentally rename these wire keys. |
| [server/Sources/MusesServer/Modules/Auth/DTOs/SignupRoleRequestDTO.swift:5–11](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/DTOs/SignupRoleRequestDTO.swift#L5-L11) | Current body fields: draftId: UUID, role: String. These remain request-specific data; the proposed draft capability is verified through the shared header/context. Update controller/context and corresponding client API caller together; do not accidentally rename these wire keys. |
| [server/Sources/MusesServer/Modules/Auth/DTOs/SignupInterestsRequestDTO.swift:4–6](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/DTOs/SignupInterestsRequestDTO.swift#L4-L6) | Current body fields: draftId: UUID, interests: [String]. These remain request-specific data; the proposed draft capability is verified through the shared header/context. Update controller/context and corresponding client API caller together; do not accidentally rename these wire keys. |
| [server/Sources/MusesServer/Modules/Auth/DTOs/SignupGuidelinesAcceptRequestDTO.swift:5–20](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/DTOs/SignupGuidelinesAcceptRequestDTO.swift#L5-L20) | Current body fields: draftId: UUID, hasAcceptedTCPP: Bool, guidelinesVersion: String. These remain request-specific data; the proposed draft capability is verified through the shared header/context. Update controller/context and corresponding client API caller together; do not accidentally rename these wire keys. |
| [server/Sources/MusesServer/Modules/Auth/DTOs/SignupBackRequestDTO.swift:5–6](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/DTOs/SignupBackRequestDTO.swift#L5-L6) | Current body fields: draftId: UUID. These remain request-specific data; the proposed draft capability is verified through the shared header/context. Update controller/context and corresponding client API caller together; do not accidentally rename these wire keys. |
| [server/Sources/MusesServer/Modules/Auth/DTOs/SignupVerifyCodeDTO.swift:10–28](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/DTOs/SignupVerifyCodeDTO.swift#L10-L28) | Current body fields: draftId: UUID, code: String, type: String. These remain request-specific data; the proposed draft capability is verified through the shared header/context. Update controller/context and corresponding client API caller together; do not accidentally rename these wire keys. |
| [server/Sources/MusesServer/Modules/Auth/DTOs/SignupResendCodeRequestDTO.swift:5–8](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/DTOs/SignupResendCodeRequestDTO.swift#L5-L8) | Current body fields: draftId: UUID, type: String. These remain request-specific data; the proposed draft capability is verified through the shared header/context. Update controller/context and corresponding client API caller together; do not accidentally rename these wire keys. |

**If changed alone:**

1. Requiring header server-first blocks all old/current mobile clients because they only send draftId.
2. Hashing existing token column without compatibility reader invalidates active drafts or accidentally hashes an already hashed value.
3. Global tokenStore substitution can attach a draft secret to unrelated app/telemetry/S3 requests.

**Coordinated edits, correct resulting behavior, and order:**

1. Use a dedicated request-scoped draft capability header/context; keep response name draftToken during additive rollout unless explicitly versioned.
2. Forward-migrate verifier storage and version it; bind hash to existing token format or deliberately expire legacy drafts. Do not edit deployed migration or retain an indefinite UUID bypass.
3. Ship compatible client transport/state first or enforce a deliberate minimum-version/restart rollout; include every DTO in document 1 category 6 request table.

**Verification required:**

1. All 11 requests plus presign wrong/missing/expired/cross draft proof; old client cutover; reset followed by late start response; no secret in URL/log/S3 header.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="a003"></a>
### A003 — Correction: exact username-step enforcement alone breaks normal typing

**Origin blocks:**

- [server/Sources/MusesServer/Modules/Auth/Services/SignupUsernameService.swift:50–101](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupUsernameService.swift#L50-L101)
- [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupUsernamePresenterLogic.swift:59–150](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupUsernamePresenterLogic.swift#L59-L150)
- [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupUsernamePresenterLogic.swift:190–223](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupUsernamePresenterLogic.swift#L190-L223)

**Current named contracts:** `checkUsernameAvailability()`; `checkSignupUsername`; `usernameStatus`; `response.nextStep`; `submitUsername()`; `currentStep=password`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupUsernamePresenterLogic.swift:26–56](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupUsernamePresenterLogic.swift#L26-L56) | Each locally valid edit schedules another availability check. |
| [ios-app/Muses3/Features/Authentication/Signup/SignupInteractor/SignupInteractor+Username.swift:1–58](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupInteractor/SignupInteractor%2BUsername.swift#L1-L58) | Interactor sends the draft-bound check and returns reservation response. |
| [ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+SignupUsername.swift:1–50](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BSignupUsername.swift#L1-L50) | Backend POST username/check is used for availability/reservation. |
| [server/Sources/MusesServer/Modules/Auth/Services/SignupPasswordService.swift:34–63](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupPasswordService.swift#L34-L63) | Password write consumes the server step established by username checking. |

**If changed alone:**

1. First successful check advances server to password while UI remains username; later keystrokes/checks would be rejected by a new exact username guard.
2. Making check non advancing server-only leaves client Continue as local-only move and password submission is then rejected.

**Coordinated edits, correct resulting behavior, and order:**

1. Recommended coordinated contract: availability/reservation does not advance; explicit Continue commits/reserves the selected normalized name and advances. Add a narrow commit operation/flag with compatible wire semantics, or retain a strictly documented username/password edit exception.
2. Update presenter Continue, interactor/API, controller/facade/service and password prerequisite together. Keep stale-response/request-revision protection on the server, not merely UI equality.

**Verification required:**

1. Type multiple available names after first 200; press Continue without another network race; back from password edit name; out of order check responses; old client compatibility and reservation expiry.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="a004"></a>
### A004 — Step raw strings and Back are a client-server compatibility contract

**Origin blocks:**

- [server/Sources/MusesServer/Modules/Auth/Domain/SignupStep.swift:1–72](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Domain/SignupStep.swift#L1-L72)
- [server/Sources/MusesServer/Modules/Auth/Services/SignupDraftService.swift:283–355](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupDraftService.swift#L283-L355)
- [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupPresenter.swift:300–393](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupPresenter.swift#L300-L393)

**Current named contracts:** `SignupStep.rawValue`; `currentStep`; `nextStep`; `moveToStep(named:)`; `display_name`; `signup_interests`; `profile_photo`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Features/Authentication/Signup/Core/SignupStep.swift:1–45](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/Core/SignupStep.swift#L1-L45) | Client navigation enum intentionally differs from server canonical strings. |
| [ios-app/Muses3/Features/Authentication/Signup/Core/SignupFlowState.swift:128–148](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/Core/SignupFlowState.swift#L128-L148) | reset erases dependent state; preserve draft/context changes coherently. |
| [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupVerificationPresenterLogic.swift:31–207](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupVerificationPresenterLogic.swift#L31-L207) | Verification timers/status must match back/reset and new challenge. |
| [server/Sources/MusesServer/Modules/Auth/Services/VerificationService.swift:309–404](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/VerificationService.swift#L309-L404) | Consumed challenge and awaitingIdentifierVerification rules govern returning to OTP. |
| [server/Sources/MusesServer/Modules/Auth/Services/VerificationService.swift:440–532](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/VerificationService.swift#L440-L532) | Consumed challenge and awaitingIdentifierVerification rules govern returning to OTP. |

**If changed alone:**

1. Renaming enum raw values to match aesthetics breaks stored drafts, response nextStep mapping and older clients.
2. Clearing verified flags on Back while leaving a consumed challenge traps verification/resend.
3. Strict forward-only transitions without explicit replay/back policy reject valid response-loss retries.

**Coordinated edits, correct resulting behavior, and order:**

1. Preserve existing raw values or implement explicit versioned compatibility mapping and stored-data migration.
2. For each upstream edit specify invalidated downstream data; choose whether identifier unchanged preserves verification or issues a valid new challenge.
3. Commit authoritative nextStep/revision and return it; UI must not guess successful server progression.

**Verification required:**

1. Round-trip all server step strings into client navigation, legacy stored steps, Back across verification/username/photo/guidelines, repeat Continue and lost response.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="a005"></a>
### A005 — Canonical account type is distinct from RBAC and profile capability rendering

**Origin blocks:**

- [server/Sources/MusesServer/Modules/Auth/Services/SignupRoleService.swift:31–71](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupRoleService.swift#L31-L71)
- [server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift:99–99](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift#L99-L99)
- [server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift:204–220](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift#L204-L220)

**Current named contracts:** `selectedRoleJSON`; `SignupRoleOption.backendValue`; `CreatorRole`; `accountType`; `no_role`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Features/Authentication/Signup/Core/SignupRoleOption.swift:3–31](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/Core/SignupRoleOption.swift#L3-L31) | Seven signup options define wire values. |
| [ios-app/Muses3/Features/Authentication/Signup/SignupInteractor/SignupInteractor+Role.swift:7–55](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupInteractor/SignupInteractor%2BRole.swift#L7-L55) | Normalization and out going request must accept exact canonical representation. |
| [ios-app/Muses3/Domain/Common/CreatorRole.swift:25–49](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Domain/Common/CreatorRole.swift#L25-L49) | Six creator badges intentionally exclude no_role. |
| [ios-app/Muses3/Features/Profiles/Core/ProfileTab.swift:42–49](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Core/ProfileTab.swift#L42-L49) | Account type selects eligible tabs. |
| [server/Sources/MusesServer/Modules/Security/Services/UserRoleAssignmentService.swift:1–34](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Security/Services/UserRoleAssignmentService.swift#L1-L34) | RBAC role assignment is separate authority; account types must never grant permissions. |

**If changed alone:**

1. Strict new decoding rejects legacy array/string JSON rows unless compatibility is deliberate.
2. Adding no_role as privileged CreatorRole or reusing Security.Role conflates display capability with authorization.
3. Rejecting a formerly sanitized alias may strand an in progress draft without actionable correction.

**Coordinated edits, correct resulting behavior, and order:**

1. Validate canonical membership before storage and promotion; explicitly decode known legacy representations.
2. Document unknown/no_role separately; update client validation, profile projection and error action with same raw values.
3. Retain server RBAC default assignment independent of declared creator type.

**Verification required:**

1. All 7 values, legacy Json array/string, unknown/malformed role, profile tabs and forged privileged role request; no RBAC elevation.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="a006"></a>
### A006 — Interest IDs and count semantics affect taxonomy display and stored drafts/users

**Origin blocks:**

- [server/Sources/MusesServer/Modules/Auth/Services/SignupInterestsService.swift:31–79](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupInterestsService.swift#L31-L79)
- [server/Sources/MusesServer/Modules/Auth/Domain/AuthPolicy.swift:33–52](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Domain/AuthPolicy.swift#L33-L52)
- [ios-app/Muses3/Domain/Common/FashionTaxonomy.swift:1–30](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Domain/Common/FashionTaxonomy.swift#L1-L30)

**Current named contracts:** `fashionInterestsJSON`; `FashionTaxonomyData`; `interests`; `maximumFashionInterests`; `prefix(10)`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Features/Authentication/Signup/SignupInteractor/SignupInteractor+Interests.swift:7–29](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupInteractor/SignupInteractor%2BInterests.swift#L7-L29) | Current silent truncation hides invalid selection; change to explicit validation. |
| [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupInterestsPresenterLogic.swift:5–58](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupInterestsPresenterLogic.swift#L5-L58) | UI minimum/maximum and selection membership must match server. |
| [ios-app/Muses3/Features/Authentication/Signup/Views/Interests/SignupInterestsView.swift:10–88](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/Views/Interests/SignupInterestsView.swift#L10-L88) | Tags currently displayed/selected as strings; map stable IDs back to labels. |
| [server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift:99–101](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift#L99-L101) | Promotes stored interest representation to User. |

**If changed alone:**

1. Replacing labels with IDs server-only rejects all offered client strings; changing client-only makes oldserver store unknown opaque IDs.
2. Deduplication before/after count changes acceptance; arbitrary truncation can turn invalid input into a different accepted interest.

**Coordinated edits, correct resulting behavior, and order:**

1. Version one canonical definition; define duplicate policy and 1–10 unique count; map existing display strings with explicit unknown handling.
2. Deploy decoder/compatibility support and update UI selection/request plus finalization/storage fixtures together; no new taxonomy platform required.

**Verification required:**

1. All offered IDs allowed; empty, 11, unknown, case/duplicate variants; legacy draft/user data; labels remain readable after IDs introduced.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="a007"></a>
### A007 — Real reservations and uniqueness constraints change login, back and finalization

**Origin blocks:**

- [server/Sources/MusesServer/Modules/Auth/Services/SignupUsernameService.swift:64–147](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupUsernameService.swift#L64-L147)
- [server/Sources/MusesServer/Modules/Auth/Models/UsernameReservation.swift:17–49](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Models/UsernameReservation.swift#L17-L49)
- [server/Sources/MusesServer/Modules/Auth/Migrations/CreateUsernameReservation.swift:7–17](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Migrations/CreateUsernameReservation.swift#L7-L17)

**Current named contracts:** `SignupDraft.usernameNormalized`; `UsernameReservation.usernameNormalized (database username_normalized)`; `SignupUsernameCheckResponseDTO.normalizedUsername (camelCase wire property)`; `reservationExpiresAt`; `User.username`; `User.email`; `User.phone`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [server/Sources/MusesServer/Modules/Auth/Services/SignupDraftService.swift:325–331](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupDraftService.swift#L325-L331) | Back currently deletes existing reservation rows; use same authority. |
| [server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift:53–78](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift#L53-L78) | Consume reservation and retain unique insertion authority. |
| [server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift:114–130](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift#L114-L130) | Consume reservation and retain unique insertion authority. |
| [server/Sources/MusesServer/Modules/Auth/Migrations/CreateUser.swift:14–34](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Migrations/CreateUser.swift#L14-L34) | Existing unique username; new identifier indexes need additive migration. |
| [server/Sources/MusesServer/Modules/Auth/Services/LoginService.swift:369–421](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/LoginService.swift#L369-L421) | Normalized identity lookup/legacy schema compatibility must match new canonical unique keys. |
| [server/Sources/MusesServer/Bootstrap/configure.swift:99–106](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Bootstrap/configure.swift#L99-L106) | Register forward migrations before code requires new columns. |
| [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupUsernamePresenterLogic.swift:59–150](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupUsernamePresenterLogic.swift#L59-L150) | Expiry/taken/replay results control Continue capability. |
| [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupUsernamePresenterLogic.swift:190–223](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupUsernamePresenterLogic.swift#L190-L223) | Expiry/taken/replay results control Continue capability. |

**If changed alone:**

1. Adding unique email/phone indexes without duplicate audit can fail migration/startup or merge unrelated accounts accidentally.
2. Changing normalization only on signup makes login unable to find persisted accounts; reservation vs draft expiry can be displayed incorrectly.
3. Different lock order in reservation replacement/back/finalize can dead lock; treating all uniqueness errors as username taken lies about identifier conflict.

**Coordinated edits, correct resulting behavior, and order:**

1. Audit duplicates/case semantics/nullable rules first; backfill explicit normalized fields and create constrained indexes only after resolution.
2. Use existing reservation table atomically, map constraint names to stable conflict codes, preserve original accepted username spelling policy separately.
3. Coordinate A003 reservation check/commit and return actual reservation expiry; deploy expand/backfill/enforce before removing legacy lookup.

**Verification required:**

1. Two draft same name, expired reclaim, name change, Back/finalize race, simultaneous account insert, normalized email/phonecollisions and existing account login after migration.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="a008"></a>
### A008 — Identifier, OTP and legal-version validation changes error recovery and retained consent

**Origin blocks:**

- [server/Sources/MusesServer/Modules/Auth/Services/SignupDraftService.swift:62–94](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupDraftService.swift#L62-L94)
- [server/Sources/MusesServer/Modules/Auth/Services/SignupDraftService.swift:231–245](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupDraftService.swift#L231-L245)
- [server/Sources/MusesServer/Modules/Auth/Services/VerificationService.swift:209–215](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/VerificationService.swift#L209-L215)
- [server/Sources/MusesServer/Modules/Auth/Services/VerificationService.swift:299–307](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/VerificationService.swift#L299-L307)
- [server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift:46–49](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift#L46-L49)
- [server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift:193–201](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift#L193-L201)

**Current named contracts:** `signupMethod`; `email`; `phone`; `birthday`; `code`; `guidelinesVersion`; `guidelinesVersionAccepted`; `hasAcceptedTCPP`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupIdentifierPresenterLogic.swift:1–228](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupIdentifierPresenterLogic.swift#L1-L228) | Identifier formatting/feedback must agree with supported server formats. |
| [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupVerificationPresenterLogic.swift:31–207](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupVerificationPresenterLogic.swift#L31-L207) | Malformed OTP versus wrong OTP and expiry have different recovery/timers. |
| [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupProfilePhotoAndGuidelinesPresenterLogic.swift:106–155](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupProfilePhotoAndGuidelinesPresenterLogic.swift#L106-L155) | Legal acceptance request and completion handling use version/boolean. |
| [ios-app/Muses3/Features/Authentication/Signup/Views/Guidelines/SignupGuidelinesView.swift:1–90](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/Views/Guidelines/SignupGuidelinesView.swift#L1-L90) | Displayed legal material must identify the version actually accepted. |

**If changed alone:**

1. A new phone format policy that silently changes country semantics can reject existing valid users; avoid an unrelated phone product expansion.
2. Unknown legal version rejection without returning supported version/action loops Continue; accepting different displayed/server versions invalidates consent meaning.
3. Malformed OTP that consumes attempts changes user budget and abuse policy unexpectedly.

**Coordinated edits, correct resulting behavior, and order:**

1. Declare supported canonical identifier and fixed numeric OTP shapes; validate before expensive bcrypt with explicit budget policy.
2. Use a server recognized published legal version; return actionable update/reaccept information and bind UI material/version.
3. Version wire/input constraints and handle old in progress drafts explicitly.
4. The current presenter sends guidelinesVersion="v 1" at Signup Profile Photo And Guidelines Presenter Logic.swift:125–129. Replace that hardcoded selection with the version of the published material actually shown; update the legal placeholder/content source before server-recognized-version enforcement.

**Verification required:**

1. Malformed shape/bounded length, numeric Otp boundary, wrong well formed code budget, stale legal version after deploy, displayed accepted version match.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="category-7"></a>
## Category 7 — Transactions, issuance and lost responses

<a id="a009"></a>
### A009 — Transaction outcome types must commit required rejection state without suppressing real rollback

**Origin blocks:**

- [server/Sources/MusesServer/Modules/Auth/Services/VerificationService.swift:309–375](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/VerificationService.swift#L309-L375)
- [server/Sources/MusesServer/Modules/Auth/Services/SignupDraftService.swift:257–276](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupDraftService.swift#L257-L276)
- [server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift:383–433](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift#L383-L433)
- [server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift:496–550](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift#L496-L550)

**Current named contracts:** `db.transaction`; `attemptCount`; `markReuseDetected`; `Abort`; `typed transaction outcome`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [server/Sources/MusesServer/Modules/Auth/Controllers/AuthController.swift:106–227](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Controllers/AuthController.swift#L106-L227) | Controller/facade must translate committed domain rejection after await rather than inside DB closure. |
| [server/Sources/MusesServer/Modules/Auth/Services/VerificationService.swift:201–262](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/VerificationService.swift#L201-L262) | Normal-user OTP saves outside this signup transaction; do not blindly apply identical re location. |
| [server/Tests/MusesServerTests/SOC2/SessionSecurityServiceRefreshFamilyTests.swift:99–134](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Tests/MusesServerTests/SOC2/SessionSecurityServiceRefreshFamilyTests.swift#L99-L134) | Current expectations need fresh persisted-state assertions, not only HTTP401. |

**If changed alone:**

1. Returning rejection normally can accidentally allow caller to proceed with success unless the outer switch is exhaustive.
2. Catching every error and returning normal outcome commits partial infrastructure failures; only expected security rejection should commit.
3. A helper using req.db instead of transaction db breaks atomicity while appearing transaction-wrapped.

**Coordinated edits, correct resulting behavior, and order:**

1. Introduce explicit success/rejected outcome at transaction owner; expected rejection commits intended writes then outer layer throws mapped Http error.
2. Preserve thrown DB/signing/unexpected failures for rollback and carry one DB handle through all atomic helpers.
3. Use consistent locks and supplied clock; distinguish expired policy from compromised token reason.

**Verification required:**

1. Nwrong OTP persisted increments, N+1 blocked, parallel guesses; fresh connection family/session revocation read; injected Db failure rolls back rather than commits.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="a010"></a>
### A010 — Historical refresh lookup cannot replace the active-only helper globally

**Origin blocks:**

- [server/Sources/MusesServer/Modules/Auth/Services/RefreshTokenFamilyStore.swift:49–98](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/RefreshTokenFamilyStore.swift#L49-L98)
- [server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift:383–449](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift#L383-L449)

**Current named contracts:** `findActiveMatch(refreshToken:on:lockForUpdate:)`; `revokedAt`; `reuseDetectedAt`; `replacedByFamilyID`; `tokenLookupHash`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [server/Tests/MusesServerTests/SOC2/RefreshTokenFamilyStoreTests.swift:29–86](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Tests/MusesServerTests/SOC2/RefreshTokenFamilyStoreTests.swift#L29-L86) | Existing helper tests require revoked/expired rows excluded; preserve that contract. |
| [server/Tests/MusesServerTests/SOC2/AuthRefreshFamilyRouteTests.swift:39–79](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Tests/MusesServerTests/SOC2/AuthRefreshFamilyRouteTests.swift#L39-L79) | Replay route expected outcome needs historical classification and descendant revocation. |
| [server/Sources/MusesServer/Modules/Auth/Services/RefreshTokenFamilyStore.swift:101–158](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/RefreshTokenFamilyStore.swift#L101-L158) | Revocation scope/mutation must share stable family/session lock with S010/S011. |

**If changed alone:**

1. Broadening active-only find globally can make other security consumers accept revoked credentials.
2. Looking up only old row allows concurrent descendant rotation to escape a revocations can.
3. Changing replacement family fieldname or semantics breaks existing history/models/migrations, not just one argument.

**Coordinated edits, correct resulting behavior, and order:**

1. Add a dedicated historical verified token lookup for rotation; preserve current active helper for existing callers.
2. Classify actual token state before required revocation outcome; combine A009 commits with S010 stable authority.
3. Add successor-token link only if chosen replay protocol needs it, via forward migration and compatible history handling.

**Verification required:**

1. Unknown/malformed token no effects; old rotated token revokes intended live descendants; active helper remains active only; rotate versus revoke independent connections.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="a011"></a>
### A011 — Dialect/time correction changes SQL locking guarantees and fixture schema

**Origin blocks:**

- [server/Sources/MusesServer/Modules/Auth/Services/RefreshTokenFamilyStore.swift:61–77](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/RefreshTokenFamilyStore.swift#L61-L77)
- [server/Tests/MusesServerTests/SOC2/AuthRefreshFamilyRouteTests.swift:111–118](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Tests/MusesServerTests/SOC2/AuthRefreshFamilyRouteTests.swift#L111-L118)

**Current named contracts:** `SQLDatabase`; `NOW()`; `FOR UPDATE`; `now`; `token_lookup_hash`; `app.databases.use(.sqlite(.memory))`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift:370–449](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift#L370-L449) | Caller supplied now must govern lifetime consistently. |
| [server/Sources/MusesServer/Bootstrap/configure.swift:52–106](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Bootstrap/configure.swift#L52-L106) | Production Postgres and migration order are baseline. |
| [server/Package.swift:15–55](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Package.swift#L15-L55) | SQL ite/Postgres products and test dependencies are defined here. |
| [.github/workflows/ci.yml:78–98](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/.github/workflows/ci.yml#L78-L98) | Existing server job must provision/execute actual Postgres cases, not only claim them. |

**If changed alone:**

1. Dropping For update for all SQL makes tests pass while losing production serialization.
2. Binding clock in onepredicate while later checks use Date()/NOW leaves non deterministic expiry decisions.
3. Fixture only User+Family misses required lookup hash/session schema and can fail before testing the intended logic.

**Coordinated edits, correct resulting behavior, and order:**

1. Select explicit supported dialect strategy and one clock contract; keep production concurrency proof separate from SQL ite pure behavior cases.
2. Update minimal canonical fixtures with all used migrations/stable sessions; add DB service/config for production dialect cases.

**Verification required:**

1. SQL ite route behavior plus Postgres independent connection refresh/revoke/finalize; fixed clock expiry boundaries and migration-from-baseline test.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="a012"></a>
### A012 — Signup completion receipt changes retry response and client adoption/reset semantics

**Origin blocks:**

- [server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift:15–189](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift#L15-L189)
- [server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift:22–111](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift#L22-L111)

**Current named contracts:** `draft.status=.completed`; `userId`; `issueAuthSessionBundle`; `SignupGuidelinesAcceptResponseDTO`; `onSignupCompleted`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [server/Sources/MusesServer/Modules/Auth/DTOs/SignupGuidelinesAcceptResponseDTO.swift:1–15](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/DTOs/SignupGuidelinesAcceptResponseDTO.swift#L1-L15) | Server response currently represents credentialed completion, not account-created-needs-login. |
| [ios-app/Muses3/Infrastructure/Networking/Auth/DTOs/Signup/SignupGuidelinesAcceptResponseDTO.swift:1–14](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/DTOs/Signup/SignupGuidelinesAcceptResponseDTO.swift#L1-L14) | Client decoder must recognize chosen receipt/recovery without assuming accessToken always present. |
| [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupProfilePhotoAndGuidelinesPresenterLogic.swift:106–155](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupProfilePhotoAndGuidelinesPresenterLogic.swift#L106-L155) | Flow reset and nonthrowing completion currently assume success; S007 owns adoption acknowledgement. |
| [ios-app/Muses3/Application/DependencyInjection/Assembly/Auth/SignupAssembly.swift:45–52](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/DependencyInjection/Assembly/Auth/SignupAssembly.swift#L45-L52) | Adopts complete session or provides explicit created-account recovery. |
| [server/Sources/MusesServer/Modules/Auth/Models/SignupDraft.swift:43–120](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Models/SignupDraft.swift#L43-L120) | Add durable created user/operation association through a forward migration. |

**If changed alone:**

1. Current client token fields are already optional, but presenter only adopts when nextStep=completed and accessToken/expiresAt exist. A receipt-only response can decode and then remain on the guidelines flow because moveToStep does not define completed recovery; update explicit account-created-needs-login behavior. Other required fields or unknown response variants can still cause decoding failure.
2. Completed UUID replay returning fresh credentials without proof creates unauthorized issuance.
3. Making issuer transactional can cause nested transactions if caller facades retain their old transaction ownership.

**Coordinated edits, correct resulting behavior, and order:**

1. Persist completion association/invariants atomically and choose bound receipt+normal-login recovery as the smallest explicit policy, or separately design expiring credential issuance replay.
2. Add compatible response discriminant/fields and deploy decoder/client recovery before requiring new shape; never persist plaintext refresh casually.
3. Use one transaction owner/DB handle for session/family issuance across all callers.

**Verification required:**

1. Double finalize exactly one user; lost response; capability mismatch; account created+storage failure; old client/newserver fixture and deliberate rollback behavior.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="a013"></a>
### A013 — Issuance/rotation response preparation and activity must have one commit boundary

**Origin blocks:**

- [server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift:22–111](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift#L22-L111)
- [server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift:294–324](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift#L294-L324)
- [server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift:436–460](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift#L436-L460)

**Current named contracts:** `issueAuthSessionBundle`; `rotateAuthTokenBundle`; `upsertActiveSessionActivity`; `JWT sid`; `IssuedRefreshToken`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [server/Sources/MusesServer/Modules/Auth/Services/LoginService.swift:70–140](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/LoginService.swift#L70-L140) | Login caller depends on full issued bundle or known failure. |
| [server/Sources/MusesServer/Modules/Auth/Services/VerificationService.swift:245–274](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/VerificationService.swift#L245-L274) | Verification must not consume only credential then lose issuance recovery. |
| [server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift:176–189](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift#L176-L189) | Signup commit/issuance recovery is A012. |
| [server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift:496–604](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift#L496-L604) | Idle/absolute lifetime and activity must use stable Session S010. |

**If changed alone:**

1. Uncaught cosmetic activity error after token rotation withholds the new secret while spending oldtoken.
2. Signing after commit can have same result; moving work inside blindly can nest transaction or hold locks during unrelated I/O.
3. Treating required idle activity as best-effort weakens security even if response succeeds.

**Coordinated edits, correct resulting behavior, and order:**

1. Validate signing config before mutation, prepare full result before commit or provide explicit bounded recovery.
2. Put lifetime critical activity in same transaction; isolate genuinely cosmetic metadata with observable nonfatalfailure.
3. Keep stable Session across refresh; no result may mix different DB handles.

**Verification required:**

1. Inject family insert, activity, signing, audit failure at each boundary; assert no untracked live credentials or defined safe recovery.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="a014"></a>
### A014 — Lost refresh response and external delivery/audit need operation-level recovery

**Origin blocks:**

- [ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift:61–71](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift#L61-L71)
- [ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift:97–118](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift#L97-L118)
- [server/Sources/MusesServer/Modules/Auth/Services/SignupDraftService.swift:128–169](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupDraftService.swift#L128-L169)
- [server/Sources/MusesServer/Modules/Auth/Services/VerificationService.swift:47–107](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/VerificationService.swift#L47-L107)
- [server/Sources/MusesServer/Modules/Auth/Services/VerificationService.swift:201–262](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/VerificationService.swift#L201-L262)
- [server/Sources/MusesServer/Modules/Auth/Services/VerificationService.swift:440–541](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/VerificationService.swift#L440-L541)
- [server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift:139–165](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift#L139-L165)

**Current named contracts:** `refreshToken`; `EmailVerificationJob`; `JobQueue.enqueue`; `SMSService.sendVerificationCode`; `auditService.record`; `req.db`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [server/Sources/MusesServer/Bootstrap/registerServices.swift:4–28](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Bootstrap/registerServices.swift#L4-L28) | Database audit writer constructed from app.db, not current transaction handle. |
| [ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift:48–119](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift#L48-L119) | Single flight does not solve response-loss after server commit. |
| [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupIdentifierPresenterLogic.swift:1–186](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupIdentifierPresenterLogic.swift#L1-L186) | Start delivery failure must preserve/recover known draft, not create duplicates. |
| [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupVerificationPresenterLogic.swift:31–207](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupVerificationPresenterLogic.swift#L31-L207) | Resend/cooldown UI needs known challenge/commit result. |

**If changed alone:**

1. Blind retry of spent refresh indistinguishable from replay; a generic grace period can weaken compromised token detection.
2. Sending SMS/email inside transaction can deliver a code whose DB state rolls back; app.db audit can claim success before commit.
3. Removing all audit failures as best-effort can violate required security evidence; classify guarantee explicitly.

**Coordinated edits, correct resulting behavior, and order:**

1. Choose explicit reauthentication for ambiguous rotation initially or design bounded authenticated operation replay; retain compromise detection.
2. Commit draft+challenge atomically and delivery intent before provider work; return recoverable resend with known draft.
3. Emit post audit after commit or transact required audit descriptor on same DB; make delivery/reconciliation idempotent without building an unrelated event bus.

**Verification required:**

1. Dropped refresh response; provider accepted but response lost; transaction rollback after would-be audit; process restart before delivery; parallel resend and correct OTP consumption.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="category-8"></a>
## Category 8 — Upload and storage lifecycle

<a id="m001"></a>
### M001 — AppConfig.Storage provider selection / configure(_:)

**Origin blocks:**

- [server/Sources/MusesServer/Core/Config/AppConfig+Storage.swift:29–71](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Core/Config/AppConfig%2BStorage.swift#L29-L71)
- [server/Sources/MusesServer/Bootstrap/configure.swift:131–179](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Bootstrap/configure.swift#L131-L179)

**Current named contracts:** `AppConfig.Storage provider selection`; `configure(_:)`; `storageService`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [server/Sources/MusesServer/Infrastructure/Storage/S3StorageService.swift:84–110](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Storage/S3StorageService.swift#L84-L110) | Consumes static credentials, region, bucket and endpoint; owns its AWSClient. |
| [server/Sources/MusesServer/Infrastructure/Storage/LocalStorageService.swift:71–81](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Storage/LocalStorageService.swift#L71-L81) | Fallback currently creates local uploads root with ignored directory-creation error. |
| [server/Sources/MusesServer/Core/Extensions/Application+S3Storage.swift:29–44](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Core/Extensions/Application%2BS3Storage.swift#L29-L44) | Stores either conformer as one application-scoped existential. |
| [server/Sources/MusesServer/Core/Extensions/Application+S3Storage.swift:55–66](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Core/Extensions/Application%2BS3Storage.swift#L55-L66) | Lifecycle closes whichever provider was constructed. |
| [server/Sources/MusesServer/Bootstrap/routes.swift:15–19](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Bootstrap/routes.swift#L15-L19) | MediaController registration runs after storage setup. |
| [server/docker-compose.yml:21–40](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/docker-compose.yml#L21-L40) | Default compose supplies DB variables only and explicitly starts app with --env production. |

**If changed alone:**

1. Fail-closed validation introduced alone breaks existing production-mode compose startup because no storage variables are supplied there.
2. Changing bucket/endpoint/provider can make every existing users.profile_photo_key point into a different physical store while the key string remains unchanged.
3. Making LocalStorageService init throw requires try at configure and a startup error path; the application storage/lifecycle must not receive a partially initialized provider.

**Coordinated edits, correct resulting behavior, and order:**

1. Before enablement, inventory deployed provider, source bucket and local files; the repository does not reveal live configuration.
2. Introduce validated explicit provider configuration with a staged diagnostic period only if needed for deployment migration; keep production local selection forbidden when enforcement is enabled. Set compose explicitly to development for dev-local use, or provision production object-store values.
3. Migrate/copy and verify existing referenced objects before switching physical storage; preserve key mapping or add a provider/reference version. Never change the default bucket as an accidental data migration.
4. Keep the old store readable during cutover and retain an operator rollback mapping; rolling back application code must not silently resume unsafe production local fallback. Preserve one shared instance and shutdown hook.

**Verification required:**

1. Startup matrix: no/partial credentials, missing explicit bucket, unsupported endpoint scheme, explicit dev local, production local rejection, valid S3-compatible endpoint.
2. Compose smoke test uses its chosen environment/provider. Existing user photo resolves from new physical store before cutover; rollback read retains it.

**Evidence qualification:** Confirmed source behavior. Correction: old plan must include compose compatibility and actual deployed-media migration, not simply add a startup guard. External provider configuration is uninspected.


<a id="m002"></a>
### M002 — MediaController.boot(routes:) / devUploadFile

**Origin blocks:**

- [server/Sources/MusesServer/Modules/Media/Controllers/MediaController.swift:40–44](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Media/Controllers/MediaController.swift#L40-L44)
- [server/Sources/MusesServer/Modules/Media/Controllers/MediaController.swift:72–87](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Media/Controllers/MediaController.swift#L72-L87)
- [server/Sources/MusesServer/Modules/Media/Controllers/MediaController.swift:116–130](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Media/Controllers/MediaController.swift#L116-L130)

**Current named contracts:** `MediaController.boot(routes:)`; `devUploadFile`; `devServeFile`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [server/Sources/MusesServer/Bootstrap/routes.swift:15–19](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Bootstrap/routes.swift#L15-L19) | Registers entire controller on the public builder. |
| [server/Sources/MusesServer/Infrastructure/Storage/LocalStorageService.swift:88–106](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Storage/LocalStorageService.swift#L88-L106) | Generates URLs targeting the exact dev-upload/dev-file routes. |
| [server/Sources/MusesServer/Modules/SharedDomain/Services/MediaService.swift:95–121](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/SharedDomain/Services/MediaService.swift#L95-L121) | Returns generated local URL through ordinary presign DTO. |
| [server/Sources/MusesServer/Modules/Profiles/Services/ProfileOwnerService.swift:117–133](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Profiles/Services/ProfileOwnerService.swift#L117-L133) | Resolves existing keys through configured provider; local output depends on dev-file route. |

**If changed alone:**

1. Gating the entire MediaController behind account authentication breaks pre-account signup presigning.
2. Disabling dev routes while retaining local provider makes both signup PUT and existing owner avatars fail.
3. Changing URL route shape without a transition invalidates local URLs already returned to clients.

**Coordinated edits, correct resulting behavior, and order:**

1. Gate only dev route registration and defensive handlers by explicit allowed environment plus local provider; keep signup presign authenticated by draft capability rather than account JWT.
2. Make invalid environment/provider combinations startup errors in M001 so no running app advertises unavailable URLs.
3. When introducing grant URLs, keep a controlled development-only transition for already issued legacy URLs, or invalidate outstanding dev operations and make clients obtain new grants; do not re-enable legacy routes in production as rollback.

**Verification required:**

1. Boot real route composition for production including injected-local negative case; no dev PUT/GET registered.
2. Development presign→PUT→attachment→owner GET works; public presign still requires valid draft possession.

**Evidence qualification:** Confirmed source dependency; proposed design must be implemented and tested.


<a id="m003"></a>
### M003 — PresignedUploadRequestDTO: purpose, contentType, draftId / requestPresignedUpload(purpose:contentType:draftId:)

**Origin blocks:**

- [server/Sources/MusesServer/Modules/SharedDomain/DTOs/MediaDTO.swift:30–42](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/SharedDomain/DTOs/MediaDTO.swift#L30-L42)
- [server/Sources/MusesServer/Modules/SharedDomain/Services/MediaService.swift:49–92](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/SharedDomain/Services/MediaService.swift#L49-L92)

**Current named contracts:** `PresignedUploadRequestDTO: purpose, contentType, draftId`; `requestPresignedUpload(purpose:contentType:draftId:)`; `draft possession`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Infrastructure/Networking/Media/MediaNetworkDTOs.swift:43–53](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Media/MediaNetworkDTOs.swift#L43-L53) | Encodable uses matching camelCase keys; no custom CodingKeys. |
| [ios-app/Muses3/Infrastructure/Networking/Core/APIClient.swift:189–193](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Core/APIClient.swift#L189-L193) | Protocol fixes current argument list. |
| [ios-app/Muses3/Infrastructure/Networking/Media/VaporAPIClient+Media.swift:34–51](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Media/VaporAPIClient%2BMedia.swift#L34-L51) | Constructs request DTO and uses requiresAuthorization:false. |
| [ios-app/Muses3/Features/Authentication/Signup/SignupInteractor/SignupInteractor+ProfilePhoto.swift:54–60](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupInteractor/SignupInteractor%2BProfilePhoto.swift#L54-L60) | Calls presign with current draftId and hard-coded image/jpeg. |
| [ios-app/Muses3/Features/Authentication/Signup/Core/SignupFlowState.swift:45–66](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/Core/SignupFlowState.swift#L45-L66) | Existing draft state carries identifiers/capability context; verify exact field and issuance semantics with category 6. |
| [server/Sources/MusesServer/Modules/Media/Controllers/MediaController.swift:57–59](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Media/Controllers/MediaController.swift#L57-L59) | Decodes wire contract and forwards to service. |

**If changed alone:**

1. Requiring a new nonoptional server DTO field immediately causes decode errors for already installed key-only clients.
2. Adding a protocol parameter alone breaks concrete implementation and every call; adding account bearer to this call makes signup impossible.
3. A draft UUID plus a scoped path is not independent proof of possession; merely echoing draftId in a new grant reproduces the existing gap.

**Coordinated edits, correct resulting behavior, and order:**

1. Use category 6 canonical draft-capability validator; add capability proof/header consistently in presign and subsequent attachment. Preserve public routing while authenticating this pre-account context.
2. Deploy an explicitly versioned or capability-negotiated server contract and coordinated client; do not create an undocumented UUID-only fallback for clients that lack proof. Unsupported old clients receive a clear upgrade/restart outcome.
3. On new grant creation bind server-side operation to authenticated draft identity, exact purpose/key/canonical type and bounded policy; no client may choose another key.
4. Persist minimal operation state before URL issuance so a server restart cannot forget issuance; migration must precede writing the new state. Rollback must stop new-contract issuance before reverting a server that cannot read it.

**Verification required:**

1. Encode/decode fixtures assert exact current and new keys, malformed/missing proof, another draft proof, expired proof, and old-client policy.
2. One legitimate signup with no account JWT can upload; knowing another draftId alone is rejected.

**Evidence qualification:** Confirmed DTO/caller chain. Capability design is new work; current capability validation and all signup endpoints are shared with category 6. Never infer secure possession from an identifier field.


<a id="m004"></a>
### M004 — MediaService draft status guards / SignupProfilePhotoService lifecycle guards

**Origin blocks:**

- [server/Sources/MusesServer/Modules/SharedDomain/Services/MediaService.swift:72–92](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/SharedDomain/Services/MediaService.swift#L72-L92)
- [server/Sources/MusesServer/Modules/Auth/Services/SignupProfilePhotoService.swift:17–30](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupProfilePhotoService.swift#L17-L30)

**Current named contracts:** `MediaService draft status guards`; `SignupProfilePhotoService lifecycle guards`; `SignupStep.hasReached`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [server/Sources/MusesServer/Modules/Auth/Domain/SignupStep.swift:55–72](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Domain/SignupStep.swift#L55-L72) | hasReached allows later steps; canAdvance is distinct immediate-next helper. |
| [server/Sources/MusesServer/Modules/Auth/Services/SignupProfilePhotoService.swift:48–62](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupProfilePhotoService.swift#L48-L62) | A permitted request overwrites photo key and unconditionally sets guidelines step. |
| [server/Sources/MusesServer/Modules/Auth/Services/SignupDraftService.swift:264–292](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupDraftService.swift#L264-L292) | Back path rejects cancelled/clock expiry and has specific photo/guidelines rollback behavior. |
| [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupProfilePhotoAndGuidelinesPresenterLogic.swift:75–97](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupProfilePhotoAndGuidelinesPresenterLogic.swift#L75-L97) | Client adopts returned nextStep for upload, reused key, or skip. |
| [server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift:98–130](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift#L98-L130) | Finalization promotes draft photo state into User before marking completed. |

**If changed alone:**

1. Changing hasReached globally to equality can break intended earlier-step editing in every signup service, not only media.
2. Allowing a repeated attachment after guidelines acceptance without distinguishing replay vs edit can move draft state backward or replace final photo after checks.
3. Adding a presign-only expiry check leaves an already granted upload attachable after draft cancellation/expiry.

**Coordinated edits, correct resulting behavior, and order:**

1. Keep global SignupStep semantics stable. Define exact allowed photo mutation/replay states in the shared lifecycle guard and call it both before grant issuance and under the attachment commit transaction.
2. Validate expiry with one injected now at each boundary; skip/continue/replay policies must be explicit. Do not use cleanup status as the clock.
3. Coordinate category 7 same-draft locking/idempotency: attach expected operation only, return same replay outcome, reject obsolete operation rather than blindly setting guidelines.
4. Old in-progress drafts must have a defined restart/recovery path if new proof or lifecycle state is absent. Completed users remain readable; do not backfill their state as pending uploads.

**Verification required:**

1. Presign valid then cancel/expire before attach; valid skip; replay from guidelines; completed draft; competing skip/attach; rejected requests leave currentStep and key unchanged.

**Evidence qualification:** Confirmed source dependency; proposed design must be implemented and tested.


<a id="m005"></a>
### M005 — MediaKeyBuilder.isValidProfilePhotoKey / sanitizeUploadKey

**Origin blocks:**

- [server/Sources/MusesServer/Modules/SharedDomain/Models/Media.swift:118–125](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/SharedDomain/Models/Media.swift#L118-L125)
- [server/Sources/MusesServer/Modules/Auth/Services/SignupProfilePhotoService.swift:33–56](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupProfilePhotoService.swift#L33-L56)
- [server/Sources/MusesServer/Modules/Auth/Services/SignupProfilePhotoService.swift:66–79](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupProfilePhotoService.swift#L66-L79)

**Current named contracts:** `MediaKeyBuilder.isValidProfilePhotoKey`; `sanitizeUploadKey`; `SignupProfilePhotoRequestDTO: draftId, hasProfilePhoto, profilePhotoUploadKey`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [server/Sources/MusesServer/Modules/Auth/DTOs/SignupProfilePhotoRequestDTO.swift:9–24](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/DTOs/SignupProfilePhotoRequestDTO.swift#L9-L24) | Current server Content accepts camelCase key fields and optional raw object key. |
| [ios-app/Muses3/Infrastructure/Networking/Auth/DTOs/Signup/SignupProfilePhotoRequestDTO.swift:4–7](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/DTOs/Signup/SignupProfilePhotoRequestDTO.swift#L4-L7) | Client Codable mirrors the same three fields. |
| [ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+SignupProfilePhoto.swift:5–37](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BSignupProfilePhoto.swift#L5-L37) | Rebuilds DTO while sanitizing/truncating key again, then sends unauthenticated backend request. |
| [ios-app/Muses3/Features/Authentication/Signup/SignupInteractor/SignupInteractor.swift:86–102](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupInteractor/SignupInteractor.swift#L86-L102) | Both submit and combined upload protocol expose raw key/UIImage API. |
| [ios-app/Muses3/Features/Authentication/Signup/SignupInteractor/SignupInteractor+ProfilePhoto.swift:6–34](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupInteractor/SignupInteractor%2BProfilePhoto.swift#L6-L34) | Constructs attachment DTO and records success metadata. |
| [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupProfilePhotoAndGuidelinesPresenterLogic.swift:79–97](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupProfilePhotoAndGuidelinesPresenterLogic.swift#L79-L97) | Reused-key and skip paths must adopt the new operation contract too. |
| [server/Sources/MusesServer/Modules/Auth/DTOs/SignupProfilePhotoResponseDTO.swift:1–18](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/DTOs/SignupProfilePhotoResponseDTO.swift#L1-L18) | Attachment response must agree on authoritative operation/media identity, hasProfilePhoto and nextStep; update both server and client shapes when replacing arbitrary keys. |
| [ios-app/Muses3/Infrastructure/Networking/Auth/DTOs/Signup/SignupProfilePhotoResponseDTO.swift:1–9](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/DTOs/Signup/SignupProfilePhotoResponseDTO.swift#L1-L9) | Attachment response must agree on authoritative operation/media identity, hasProfilePhoto and nextStep; update both server and client shapes when replacing arbitrary keys. |

**If changed alone:**

1. Replacing only server raw-key field with required grant ID yields client 400/decode failures; replacing only client breaks Codable/memberwise initialization/protocol calls.
2. Strict opaque-key rejection can reject previously tolerated noncanonical keys; removing sanitization alone does not establish issuance or existence.
3. Making skip require an upload grant prevents the deliberately supported no-photo path.

**Coordinated edits, correct resulting behavior, and order:**

1. Use a canonical upload operation reference and derive storage key server-side; keep prefix check only as secondary validation while raw keys exist.
2. Update all listed protocol declarations, request builders, submit/upload paths, skip/reused-key paths and server service as one wire change. Prefer versioned contract and explicit old-client restart policy rather than unverified legacy bypass.
3. Accept exact previously issued canonical legacy keys only under an authenticated, server-verifiable migration path; do not grandfather arbitrary prefix strings. Inventory persisted keys before changing read handling; strict new-write validation does not imply deleting legacy photos.
4. No semantic normalization/truncation of opaque identity. Return typed malformed/unknown/expired operation outcomes through categories 1–2; do not let client change keys to make a request pass.

**Verification required:**

1. Current-field fixture, new operation fixture, missing grant, fabricated same-prefix key, wrong draft/purpose, changed suffix, too-long identifier, skip with contradictory key/grant, repeat attachment.

**Evidence qualification:** Confirmed source dependency; proposed design must be implemented and tested.


<a id="m006"></a>
### M006 — PresignedUploadResponseDTO: uploadURL, storageKey, contentType, expiresAt / StorageService.generatePresignedUploadURL

**Origin blocks:**

- [server/Sources/MusesServer/Infrastructure/Storage/StorageService.swift:33–41](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Storage/StorageService.swift#L33-L41)
- [server/Sources/MusesServer/Modules/SharedDomain/Services/MediaService.swift:101–121](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/SharedDomain/Services/MediaService.swift#L101-L121)

**Current named contracts:** `PresignedUploadResponseDTO: uploadURL, storageKey, contentType, expiresAt`; `StorageService.generatePresignedUploadURL`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [server/Sources/MusesServer/Infrastructure/Storage/S3StorageService.swift:129–145](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Storage/S3StorageService.swift#L129-L145) | Conformer currently returns URL only; provider internally determines signature TTL. |
| [server/Sources/MusesServer/Infrastructure/Storage/LocalStorageService.swift:88–99](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Storage/LocalStorageService.swift#L88-L99) | Conformer returns permanent encoded-key URL with no expiry enforcement. |
| [server/Sources/MusesServer/Modules/SharedDomain/DTOs/MediaDTO.swift:53–68](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/SharedDomain/DTOs/MediaDTO.swift#L53-L68) | Server Content response carries URL/key/type/expiry. |
| [ios-app/Muses3/Infrastructure/Networking/Media/MediaNetworkDTOs.swift:60–76](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Media/MediaNetworkDTOs.swift#L60-L76) | iOS decodes same camelCase response properties. |
| [ios-app/Muses3/Features/Authentication/Signup/SignupInteractor/SignupInteractor+ProfilePhoto.swift:54–79](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupInteractor/SignupInteractor%2BProfilePhoto.swift#L54-L79) | Consumes URL/type/key; never consults expiresAt before PUT. |

**If changed alone:**

1. Changing protocol return type without both conformers fails server compilation. Changing response shape without iOS decode support fails presign despite a generated valid URL.
2. Current service computes Date()+TTL after asynchronous signing; independently calculating returned expiry can overstate the URL validity. Local advertised expiry currently has no enforcement.
3. Rounding up remaining seconds or imposing an independently computed ceil can expose a URL as valid beyond provider expiry.

**Coordinated edits, correct resulting behavior, and order:**

1. Make the signing/grant result carry the actual valid-until instant from the same clock/policy used for signature issuance. Clamp to draft/grant validity when necessary; never derive later from response-send time.
2. Implement the result contract in both S3 and local providers, then adapt MediaService and wire DTO together. Keep existing URL string response fields during an additive client transition where safe.
3. Use exact timestamp comparisons and an explicit early-renewal safety margin; avoid floating-point ceiling of remaining TTL. Test with injected clock, including signing delays and near-expiry boundary.
4. Renew or replay same operation rather than allocating a fresh orphan for every expiry. A rollback can keep optional extra response fields, but must not issue legacy permanent local grants after new enforcement is promised.

**Verification required:**

1. Contract compile with both conformers, old/new DTO fixtures, fake slow signer, clock equal/before/after expiry, server/client clock skew, and no upload when validity margin is exhausted.

**Evidence qualification:** Confirmed source chain. Correction to prior plan: the actual expiry must originate with signing/grant creation, not a later independent Date()+TTL or nondeterministic ceil.


<a id="m007"></a>
### M007 — MediaContentType / S3StorageService.generatePresignedUploadURL

**Origin blocks:**

- [server/Sources/MusesServer/Modules/SharedDomain/Models/Media.swift:66–85](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/SharedDomain/Models/Media.swift#L66-L85)
- [server/Sources/MusesServer/Modules/SharedDomain/Services/MediaService.swift:59–65](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/SharedDomain/Services/MediaService.swift#L59-L65)
- [server/Sources/MusesServer/Infrastructure/Storage/S3StorageService.swift:121–145](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Storage/S3StorageService.swift#L121-L145)

**Current named contracts:** `MediaContentType`; `S3StorageService.generatePresignedUploadURL`; `MediaUploadService.upload`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Features/Authentication/Signup/SignupInteractor/SignupInteractor+ProfilePhoto.swift:56–70](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupInteractor/SignupInteractor%2BProfilePhoto.swift#L56-L70) | Current caller asks specifically for image/jpeg and passes echoed contentType into upload. |
| [ios-app/Muses3/Infrastructure/Networking/Media/MediaUploadService.swift:69–97](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Media/MediaUploadService.swift#L69-L97) | Always encodes JPEG but accepts arbitrary header string and does not enforce actual encoded size. |
| [server/Sources/MusesServer/Core/Config/AppConfig+Storage.swift:54–62](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Core/Config/AppConfig%2BStorage.swift#L54-L62) | Declares maxProfilePhotoBytes with no executable enforcement found. |
| [server/Sources/MusesServer/Modules/Media/Controllers/MediaController.swift:89–99](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Media/Controllers/MediaController.swift#L89-L99) | Local request body has the global cap and nonempty check, not actual image decode. |

**If changed alone:**

1. Narrowing server accepted formats can reject old third-party/modified callers or previously supported provider content types; iOS currently uses JPEG, so a normal shipped call does not require HEIC upload support.
2. A changed contentType argument alone can label JPEG bytes PNG/HEIC; signing the header does not validate body content.
3. Reducing byte limits solely client-side does not protect attachment acceptance; reducing globally may also affect telemetry batches.

**Coordinated edits, correct resulting behavior, and order:**

1. Parse once to canonical MIME; preserve the existing real JPEG client contract. Decide server decoder-supported formats explicitly, with old-client compatibility tests before narrowing.
2. Prepare encoded data once and validate client byte size for user feedback; server validation remains authoritative for actual bytes, dimensions and decode resource budget.
3. Use purpose-specific server limits and required provider enforcement where available; do not assert signed PUT expiry or unobserved bucket policy enforces Content-Length.
4. If canonicalizing final output to JPEG, record resulting MIME and sign/serve that; retain legacy final photo readability independent of new upload-format rules.

**Verification required:**

1. JPEG body/mismatched header, invalid bytes with allowed MIME, zero/oversize bytes, huge pixel dimensions, valid legacy formats, and unchanged normal telemetry body handling.

**Evidence qualification:** Confirmed application checks; bucket policy and provider-side size enforcement are uninspected. Correction: local body already has 10mb cap; this is not an unlimited-request-body finding.


<a id="m008"></a>
### M008 — StorageService inspection/read/finalization seam / validated final media reference

**Origin blocks:**

- [server/Sources/MusesServer/Infrastructure/Storage/StorageService.swift:31–56](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Storage/StorageService.swift#L31-L56)
- [server/Sources/MusesServer/Modules/Auth/Services/SignupProfilePhotoService.swift:35–56](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupProfilePhotoService.swift#L35-L56)

**Current named contracts:** `StorageService inspection/read/finalization seam`; `validated final media reference`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [server/Sources/MusesServer/Infrastructure/Storage/S3StorageService.swift:129–175](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Storage/S3StorageService.swift#L129-L175) | PUT source remains writable until signature expiry; read signer accepts any stored key. |
| [server/Sources/MusesServer/Infrastructure/Storage/LocalStorageService.swift:129–148](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Storage/LocalStorageService.swift#L129-L148) | Raw storeData/readData are used only by local controller and currently allow overwrite. |
| [server/Sources/MusesServer/Modules/SharedDomain/Models/Media.swift:100–125](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/SharedDomain/Models/Media.swift#L100-L125) | Key names currently distinguish draft scope but not validated immutable final object. |
| [server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift:98–114](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift#L98-L114) | Promotes whichever draft key exists into committed user. |

**If changed alone:**

1. Adding a protocol requirement breaks both conformers and any test double unless all are updated; repository search found no current StorageService test conformer to name. New fixtures must implement the real contract, not be assumed to exist.
2. HEAD-only validation can race a later overwrite via still-live signed PUT; a trusted final reference would then serve unvalidated replacement bytes.
3. Copying/normalizing to a final key without persistent operation state leaves orphan final object when DB commit fails, or attaches obsolete source when two operations race.

**Coordinated edits, correct resulting behavior, and order:**

1. Design one bounded profile-photo validation/finalization operation, with durable state referencing exact source/version and expected draft revision. Add minimal inspect/bounded-read/finalize APIs to both providers; existing lifecycle shutdown remains a separate unchanged requirement.
2. Read/decode bytes outside the draft DB lock, then materialize a server-controlled final object that temporary grant cannot overwrite (or pin immutable provider version consistently in reads).
3. Recheck draft lifecycle and expected operation/revision under transaction before attaching final reference. Record/reconcile precreated final object on DB failure; old operation must never win against a replacement.
4. Expand schema first; continue legacy key reads while new writes store validated references. Do not migrate all legacy media by presuming they were already validated. Rollback must understand newly persisted final keys or stop new writes before older code resumes.

**Verification required:**

1. Mutable source overwrite after validation, concurrent A/B operation finalize, invalid image, object store read/final-write failure, DB failure after final object write, process restart reconciliation, both provider conformances and injected storage test doubles.

**Evidence qualification:** Confirmed missing validation/finalization seam and overwrite capability; immutable-finalization strategy is proposed rather than existing code.


<a id="m009"></a>
### M009 — LocalStorageService.generatePresignedUploadURL / base64URLEncode/base64URLDecode

**Origin blocks:**

- [server/Sources/MusesServer/Infrastructure/Storage/LocalStorageService.swift:88–106](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Storage/LocalStorageService.swift#L88-L106)
- [server/Sources/MusesServer/Infrastructure/Storage/LocalStorageService.swift:164–188](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Storage/LocalStorageService.swift#L164-L188)
- [server/Sources/MusesServer/Modules/Media/Controllers/MediaController.swift:78–106](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Media/Controllers/MediaController.swift#L78-L106)

**Current named contracts:** `LocalStorageService.generatePresignedUploadURL`; `base64URLEncode/base64URLDecode`; `devUploadFile`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [server/Sources/MusesServer/Modules/SharedDomain/Services/MediaService.swift:102–121](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/SharedDomain/Services/MediaService.swift#L102-L121) | Exposes local URL as an apparently expiring upload grant. |
| [server/Sources/MusesServer/Modules/Media/Controllers/MediaController.swift:122–153](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Media/Controllers/MediaController.swift#L122-L153) | Serves arbitrary allowed-prefix local file and infers type from suffix. |
| [server/Sources/MusesServer/Infrastructure/Storage/LocalStorageService.swift:129–161](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Storage/LocalStorageService.swift#L129-L161) | Writes/reads physical path; normalizes .. by replacement rather than rejecting identity. |
| [server/Sources/MusesServer/Bootstrap/configure.swift:50–50](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Bootstrap/configure.swift#L50-L50) | Existing global 10mb body cap remains; purpose policy must not accidentally change telemetry limit. |

**If changed alone:**

1. Adding a signature only to URL generation without verifying handlers provides no enforcement. Requiring signature only in handlers invalidates every old URL generator/client fixture.
2. Changing encoded path identity can make persisted local keys or old generated URLs unreadable; silently rewriting keys can alias caller inputs.
3. Making file IO paths throw on validation failure affects storeData/readData/deleteObject call signatures/handling.

**Coordinated edits, correct resulting behavior, and order:**

1. Implement grant-bearing local URL generation and validation together, bind exact key/method/type/expiry and active operation, reject arbitrary prefix requests. Keep dev-only route environment gates M002.
2. Use exact canonical issued keys with explicit containment checks; reject malformed/escaped path, define symlink behavior, and return validation failures without rewriting identity. Maintain a read migration path for verified old canonical keys.
3. Have final local image metadata determine content type. Add a purpose-specific body cap; preserve the existing global cap for other APIs.
4. Old dev URLs may be deliberately invalidated and clients told to retry; document this transition. Rollback must not leave signed-looking grants accepted by unsigned handlers.

**Verification required:**

1. Bad/expired signature or grant, method mismatch, exact expiry boundary, prefix forgery, suffix/encoding manipulation, containment/symlink checks, accepted-final overwrite, and full dev flow after restart.

**Evidence qualification:** Confirmed source dependency; proposed design must be implemented and tested.


<a id="m010"></a>
### M010 — SignupFlowState.selectedProfilePhoto/profilePhotoUploadKey / saveEditedPhoto

**Origin blocks:**

- [ios-app/Muses3/Features/Authentication/Signup/Core/SignupFlowState.swift:85–98](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/Core/SignupFlowState.swift#L85-L98)
- [ios-app/Muses3/Features/Authentication/Signup/Views/ProfilePhoto/SignupProfilePhotoView.swift:244–270](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/Views/ProfilePhoto/SignupProfilePhotoView.swift#L244-L270)
- [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupProfilePhotoAndGuidelinesPresenterLogic.swift:50–86](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupProfilePhotoAndGuidelinesPresenterLogic.swift#L50-L86)

**Current named contracts:** `SignupFlowState.selectedProfilePhoto/profilePhotoUploadKey`; `saveEditedPhoto`; `submitSignupProfilePhotoStep`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupProfilePhotoAndGuidelinesPresenterLogic.swift:12–16](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupProfilePhotoAndGuidelinesPresenterLogic.swift#L12-L16) | Continue availability accepts either selected image or any existing key. |
| [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupPresenter.swift:298–334](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupPresenter.swift#L298-L334) | Back adopts server currentStep; guidelines→photo retains key, interests clears key. |
| [server/Sources/MusesServer/Modules/Auth/Services/SignupDraftService.swift:283–292](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupDraftService.swift#L283-L292) | Server photo→interests clears key, guidelines→photo clears legal state only. |
| [ios-app/Muses3/Features/Authentication/Signup/SignupInteractor/SignupInteractor+ProfilePhoto.swift:44–87](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupInteractor/SignupInteractor%2BProfilePhoto.swift#L44-L87) | Uploads selected image only when presenter chooses combined upload branch. |

**If changed alone:**

1. Clearing only the key in crop view fixes one replacement path but leaves old asynchronous completion able to restore old key.
2. Making Continue always upload ignores safe retry of unchanged selection and duplicates objects.
3. Clearing server committed photo optimistically on new local selection can lose current valid avatar if replacement fails.

**Coordinated edits, correct resulting behavior, and order:**

1. Add photo-selection revision and upload-operation identity to existing flow state; on accepted new crop invalidate pending upload state for the previous selection without deleting already committed media.
2. Continue must bind to current selection revision; only identical revision may reuse grant/upload/attachment state. Mutate revision and image together so UI cannot temporarily pair new image with old key.
3. Coordinate server edit/replay policy and client back semantics: retain old final media until validated replacement commit, but never mistake old key for upload of newly selected crop.
4. No wire change is needed merely for UI revision, but a server expected revision/operation is required to prevent stale attachments across devices/requests. Persisted in-progress drafts need their current operation mapped or an explicit restart.

**Verification required:**

1. A upload→guidelines→back→crop B→Continue attaches B; unchanged A retry does not reupload; crop failure remains coherent; delayed A success cannot overwrite B; server rollback retains old final photo on replacement failure.

**Evidence qualification:** Confirmed source dependency; proposed design must be implemented and tested.


<a id="m011"></a>
### M011 — uploadAndRegisterProfilePhoto / MediaUploadService.upload

**Origin blocks:**

- [ios-app/Muses3/Features/Authentication/Signup/SignupInteractor/SignupInteractor+ProfilePhoto.swift:44–95](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupInteractor/SignupInteractor%2BProfilePhoto.swift#L44-L95)
- [ios-app/Muses3/Infrastructure/Networking/Media/MediaUploadService.swift:69–97](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Media/MediaUploadService.swift#L69-L97)
- [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupProfilePhotoAndGuidelinesPresenterLogic.swift:65–101](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupProfilePhotoAndGuidelinesPresenterLogic.swift#L65-L101)

**Current named contracts:** `uploadAndRegisterProfilePhoto`; `MediaUploadService.upload`; `uploaded-but-unattached progress`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Infrastructure/Networking/Media/MediaNetworkDTOs.swift:60–76](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Media/MediaNetworkDTOs.swift#L60-L76) | Presign operation metadata currently stays on local call stack. |
| [ios-app/Muses3/Features/Authentication/Signup/SignupInteractor/SignupInteractor.swift:93–102](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupInteractor/SignupInteractor.swift#L93-L102) | Protocol offers combined call returning only final attachment DTO. |
| [ios-app/Muses3/Features/Authentication/Signup/Core/SignupFlowState.swift:95–97](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/Core/SignupFlowState.swift#L95-L97) | Stores only image and optional final key, no stage/operation identity. |
| [ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+SignupProfilePhoto.swift:15–21](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BSignupProfilePhoto.swift#L15-L21) | Attachment uses shared app HTTP helper; must retain its real failure reason. |
| [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupProfilePhotoAndGuidelinesPresenterLogic.swift:70–75](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupProfilePhotoAndGuidelinesPresenterLogic.swift#L70-L75) | Presenter saves key and clears image only after whole combined call returns. |

**If changed alone:**

1. Retrying existing combined call after PUT success+attachment failure creates another presign/upload because no key is retained at PUT boundary.
2. Changing combined protocol return to stage events/results breaks presenter and mocks; silently changing to fire callbacks can advance UI before server attachment.
3. Naive retries on storage 403 can repeat expired signature or accidentally trigger app-session refresh; hardcoded URLSession.shared prevents reliable injected fault testing.

**Coordinated edits, correct resulting behavior, and order:**

1. Expose staged operation progress through existing interactor boundary, not a second backend client. Preserve operation ID/draft/photo revision after successful presign and PUT, then retry the same idempotent attachment on ambiguous failure.
2. Inject uploader/URLSession dependency and prepare image once; explicitly carry cancellation and stage failure. Never send app bearer to signed storage URL.
3. Use actual expiry M006 before PUT; renew the same operation under server rules, classify signature-expiry separately from wrong type/policy failure. Do not blindly retry every 403 or every transport error.
4. Wire server replay/read-back of same operation before declaring lost-response recovery complete; retain attachment record across restart. Older clients may still duplicate temporary sources, so cleanup must tolerate them while rollout proceeds.

**Verification required:**

1. Lose PUT response; lose attachment response; fail attachment 429/503; retry unchanged photo; no duplicate final objects; new selection cancels/ignores old operation; inspect outbound headers prove no app bearer.

**Evidence qualification:** Confirmed source dependency; proposed design must be implemented and tested.


<a id="m012"></a>
### M012 — SignupPresenter.resetForFreshSignupStart / enforceDraftExpiryIfNeeded

**Origin blocks:**

- [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupPresenter.swift:271–295](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupPresenter.swift#L271-L295)
- [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupPresenter.swift:395–426](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupPresenter.swift#L395-L426)
- [ios-app/Muses3/Features/Authentication/Signup/Core/SignupFlowState.swift:128–151](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/Core/SignupFlowState.swift#L128-L151)

**Current named contracts:** `SignupPresenter.resetForFreshSignupStart`; `enforceDraftExpiryIfNeeded`; `SignupFlowState.cancel`; `late upload completion`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupProfilePhotoAndGuidelinesPresenterLogic.swift:37–102](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupProfilePhotoAndGuidelinesPresenterLogic.swift#L37-L102) | After awaits updates shared flow and nextStep without generation guard. |
| [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupProfilePhotoAndGuidelinesPresenterLogic.swift:137–149](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupProfilePhotoAndGuidelinesPresenterLogic.swift#L137-L149) | Successful signup resets flow then invokes session-adoption callback. |
| [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupPresenter.swift:297–338](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupPresenter.swift#L297-L338) | Back-navigation can clear/change draft/photo stage while an earlier operation awaits. |
| [ios-app/Muses3/Features/Authentication/Signup/SignupInteractor/SignupInteractor+ProfilePhoto.swift:54–87](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupInteractor/SignupInteractor%2BProfilePhoto.swift#L54-L87) | One async chain spans presign, PUT and attachment to old draft. |

**If changed alone:**

1. Cancelling Swift Task alone cannot undo a server-committed upload/attachment and does not protect a completion already delivered.
2. Adding only UI generation guard can keep screen safe while server still attaches cancelled obsolete media; server expected-operation check is also necessary.
3. Existing reset cancels usernameAvailabilityTask but has no photo task; resetting loading false while old photo defer fires can interfere with new request loading state.

**Coordinated edits, correct resulting behavior, and order:**

1. Capture flow generation, draft ID, selection revision and operation identity at task start; verify them at every result-application boundary. Advance generation synchronously on cancel, expiry, new draft, selection replacement and completed-flow reset.
2. Retain/cancel photo task explicitly; loading/error updates belong to the active operation, so stale defer/error may not clear a new request or show old error.
3. Server cancellation/supersession and attachment compare-and-set must match client invalidation; cleanup obsolete server operations independently of UI task cancellation.
4. Do not suppress final signup onSignupCompleted merely because reset deliberately increments generation after validated completion: validate before reset, capture credential response, then invoke intended session callback. Coordinate category 4 identity-safe adoption.

**Verification required:**

1. Pause each await boundary then cancel/expire/back/new signup; deliver old success/error and assert no step/photo/loading/error mutation.
2. Complete signup with a photo, reset flow and start session once; stale photo attachment cannot resurrect reset flow.

**Evidence qualification:** Confirmed missing photo cancellation/generation protection in inspected paths; actual timing failures require deterministic delayed-completion tests.


<a id="m013"></a>
### M013 — renderCroppedImage / MediaUploadService jpegData

**Origin blocks:**

- [ios-app/Muses3/Features/Authentication/Signup/Views/ProfilePhoto/SignupProfilePhotoView.swift:278–306](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/Views/ProfilePhoto/SignupProfilePhotoView.swift#L278-L306)
- [ios-app/Muses3/Infrastructure/Networking/Media/MediaUploadService.swift:54–86](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Media/MediaUploadService.swift#L54-L86)

**Current named contracts:** `renderCroppedImage`; `MediaUploadService jpegData`; `image/jpeg canonical payload`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Features/Authentication/Signup/Views/ProfilePhoto/SignupProfilePhotoView.swift:261–267](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/Views/ProfilePhoto/SignupProfilePhotoView.swift#L261-L267) | Passes toDiameter:512 interpreted as renderer points. |
| [ios-app/Muses3/Features/Authentication/Signup/Core/SignupFlowState.swift:85–95](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/Core/SignupFlowState.swift#L85-L95) | Retains rendered UIImage before JPEG conversion. |
| [ios-app/Muses3/Features/Authentication/Signup/SignupInteractor/SignupInteractor+ProfilePhoto.swift:56–70](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/SignupInteractor/SignupInteractor%2BProfilePhoto.swift#L56-L70) | Requests JPEG and uploads JPEG-converted image under returned header. |
| [server/Sources/MusesServer/Core/Config/AppConfig+Storage.swift:61–62](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Core/Config/AppConfig%2BStorage.swift#L61-L62) | Server max-byte declaration is independent of device renderer output. |

**If changed alone:**

1. A literal 512-point UIGraphicsImageRenderer with default display scale does not guarantee 512×512 output pixels. Tight server dimensions may reject existing normal clients if their device scale produced larger image.
2. Encoding once to compute size then re-encoding after a new grant can change bytes/checksum; setting arbitrary echoed MIME does not change actual JPEG bytes.

**Coordinated edits, correct resulting behavior, and order:**

1. If exact 512px is a chosen product contract, set/test rendering scale explicitly; otherwise document a bounded dimension range and avoid inventing a strict old-client constraint.
2. Prepare canonical encoded payload and metadata once per selection revision; presign/size/checksum policy and PUT consume that same payload. Validate header is canonical image/jpeg for this uploader.
3. Server validation must allow supported old-client dimensions during staged rollout; final server canonicalization can normalize them. Keep decoder byte/pixel limits regardless of client behavior.

**Verification required:**

1. 1x/2x/3x renderer tests inspect CGImage pixel dimensions and bytes; fixture normal old-client outputs; retry uses identical prepared payload; MIME/checksum stay consistent.

**Evidence qualification:** Correction: current 512 comment promises upload resolution but renderer is in points; no current strict server pixel limit exists, so this is a proposed contract hazard rather than a proven rejected-image bug.


<a id="m014"></a>
### M014 — SignupDraft.profilePhotoUploadKey / User.profilePhotoKey

**Origin blocks:**

- [server/Sources/MusesServer/Modules/Auth/Models/SignupDraft.swift:106–107](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Models/SignupDraft.swift#L106-L107)
- [server/Sources/MusesServer/Modules/Auth/Models/User.swift:83–84](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Models/User.swift#L83-L84)
- [server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift:98–130](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift#L98-L130)

**Current named contracts:** `SignupDraft.profilePhotoUploadKey`; `User.profilePhotoKey`; `SignupGuidelinesService promotion`; `finalized media migration`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [server/Sources/MusesServer/Modules/Auth/Migrations/CreateSignupDraft.swift:43–49](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Migrations/CreateSignupDraft.swift#L43-L49) | Historical schema stores optional profile_photo_upload_key String. |
| [server/Sources/MusesServer/Modules/Auth/Migrations/AddSignupFieldsToUser.swift:18–33](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Migrations/AddSignupFieldsToUser.swift#L18-L33) | Adds/removes profile_photo_key String in existing historical migration. |
| [server/Sources/MusesServer/Modules/Auth/Services/SignupProfilePhotoService.swift:48–62](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupProfilePhotoService.swift#L48-L62) | Attaches raw draft key and returns it to client. |
| [server/Sources/MusesServer/Modules/Profiles/Services/ProfileOwnerService.swift:72–89](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Profiles/Services/ProfileOwnerService.swift#L72-L89) | Reads User.profilePhotoKey and signs it without separate media lookup. |
| [server/Sources/MusesServer/Infrastructure/Storage/S3StorageService.swift:161–175](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Storage/S3StorageService.swift#L161-L175) | Read signer needs actual object key; a grant UUID is not a key. |
| [server/Sources/MusesServer/Infrastructure/Storage/LocalStorageService.swift:103–106](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Storage/LocalStorageService.swift#L103-L106) | Local signer also expects physical storage key. |

**If changed alone:**

1. Persisting a grant ID where profilePhotoKey previously held a physical key makes owner photo GET sign/read a nonexistent object.
2. Changing model field type to media entity without additive schema/read adapter breaks existing user rows and old server binaries.
3. Editing old migration instead of adding a new migration changes clean installs while deployed DBs retain old shape.
4. Backfilling every legacy key as validated asserts a guarantee never checked; deleting source before reference cutover loses photos.

**Coordinated edits, correct resulting behavior, and order:**

1. Choose additive final-media identity/metadata plus stable physical final key or a versioned reference adapter. Add new migration and register it before new writes; leave historical migrations unchanged.
2. New attachments persist only validated final references; finalization promotes the expected attached finalized operation, not pending source key. Existing completed users keep legacy-read fallback until migrated/validated by explicit policy.
3. Inventory legacy provider/key/object existence and migrate in resumable batches without asserting prior validation. Cut over reads only after final copy/metadata and DB reference commit succeed.
4. During expand/contract rollout, dual-read supported legacy/new formats; stop new-format writes before rolling back to code that cannot understand them. Retain old objects until rollback window ends and referential checks pass.

**Verification required:**

1. Database migration on existing rows, clean install, mixed legacy/new profiles, finalization replay, grant ID never signed as object key, provider copy failure, batch resume, and rolling binary rollback with new rows.

**Evidence qualification:** Confirmed source dependency; proposed design must be implemented and tested.


<a id="m015"></a>
### M015 — StorageService.deleteObject / cleanup outcome

**Origin blocks:**

- [server/Sources/MusesServer/Infrastructure/Storage/StorageService.swift:51–52](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Storage/StorageService.swift#L51-L52)
- [server/Sources/MusesServer/Infrastructure/Storage/S3StorageService.swift:187–195](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Storage/S3StorageService.swift#L187-L195)
- [server/Sources/MusesServer/Infrastructure/Storage/LocalStorageService.swift:110–119](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Storage/LocalStorageService.swift#L110-L119)

**Current named contracts:** `StorageService.deleteObject`; `cleanup outcome`; `skip/back/reset lifecycle`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [server/Sources/MusesServer/Modules/Auth/Services/SignupProfilePhotoService.swift:48–56](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupProfilePhotoService.swift#L48-L56) | Skip clears linkage; no current deleteObject call. |
| [server/Sources/MusesServer/Modules/Auth/Services/SignupDraftService.swift:283–292](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupDraftService.swift#L283-L292) | Back clears photo key when leaving photo step. |
| [ios-app/Muses3/Features/Authentication/Signup/Core/SignupFlowState.swift:147–148](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/Core/SignupFlowState.swift#L147-L148) | Client cancel drops local image/key but is not server object cleanup. |
| [server/Sources/MusesServer/Modules/Auth/Jobs/VerificationCleanupJob.swift:18–37](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Jobs/VerificationCleanupJob.swift#L18-L37) | Existing cleanup only deletes expired VerificationCode; no photo cleanup to reuse blindly. |
| [server/Sources/MusesServer/Core/Extensions/Application+S3Storage.swift:55–66](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Core/Extensions/Application%2BS3Storage.swift#L55-L66) | Provider shutdown is an unrelated throws requirement; do not change it just because deletion result changes. |

**If changed alone:**

1. Changing async Void deleteObject to throws/result breaks both conformances and future cleanup callers unless adopted together. No current production deleteObject caller or StorageService test mock was found in scoped search.
2. Deleting on skip/back without operation/reference identity can remove already finalized user photo, especially because finalization currently reuses draft-scoped key.
3. Logging-only deletion result means a queue could mark cleanup complete while physical deletion failed.

**Coordinated edits, correct resulting behavior, and order:**

1. Add observable classified deletion outcome to shared protocol and both providers; distinguish absent object (idempotent success) from transient/permission failure. Keep errors out of successful user-action result only if durable retry obligation is saved.
2. Use upload operation metadata from M003/M008/M014 to retain source/final cleanup obligations; delete only obsolete/unreferenced expected object/version. Never infer orphanhood solely from draft-prefixed path.
3. Run bounded cleanup with restart-safe progress and backoff; protect current finalized reference by rechecking under operation state transition. Existing verification cleanup job is not evidence this exists.
4. Provider lifecycle policies may expire temporary sources after maximum recovery retention, but must exclude final objects and support rollback retention. Deploy cleanup disabled/dry-run first and inspect candidates before enabling physical deletion.

**Verification required:**

1. Delete outage then process restart; no-such-key; permission denied; delayed cleanup A after B attach; finalize racing cleanup; legacy final user key under draft prefix retained; external lifecycle TTL excludes referenced final object.

**Evidence qualification:** Confirmed source dependency; proposed design must be implemented and tested.


<a id="m016"></a>
### M016 — StorageService.resolveURL(for:logger:) / profile_photo_url

**Origin blocks:**

- [server/Sources/MusesServer/Infrastructure/Storage/StorageService.swift:43–49](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Storage/StorageService.swift#L43-L49)
- [server/Sources/MusesServer/Infrastructure/Storage/S3StorageService.swift:148–175](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Storage/S3StorageService.swift#L148-L175)
- [server/Sources/MusesServer/Modules/Profiles/Services/ProfileOwnerService.swift:72–95](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Profiles/Services/ProfileOwnerService.swift#L72-L95)

**Current named contracts:** `StorageService.resolveURL(for:logger:)`; `profile_photo_url`; `actual signed download expiry`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [server/Sources/MusesServer/Infrastructure/Storage/LocalStorageService.swift:101–106](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Storage/LocalStorageService.swift#L101-L106) | Returns nonexpiring dev URL; must report different capability truthfully. |
| [server/Sources/MusesServer/Modules/Profiles/Services/ProfileOwnerService.swift:117–133](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Profiles/Services/ProfileOwnerService.swift#L117-L133) | Helper returns String? and collapses all signer errors to nil. |
| [server/Sources/MusesServer/Modules/Profiles/Controllers/OwnerProfileController.swift:68–95](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Profiles/Controllers/OwnerProfileController.swift#L68-L95) | Server DTO currently String? profilePhotoURL encoded as profile_photo_url. |
| [ios-app/Muses3/Infrastructure/Networking/Profile/DTOs/ProfileOwnerResponseDTO.swift:41–43](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Profile/DTOs/ProfileOwnerResponseDTO.swift#L41-L43) | Client DTO String?; CodingKeys line70 preserves snake_case wire name. |
| [ios-app/Muses3/Features/Profiles/Core/ProfileOwnerSnapshot.swift:31–34](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Core/ProfileOwnerSnapshot.swift#L31-L34) | Snapshot stores URL? without expiry/status; mapping at line64. |
| [ios-app/Muses3/Features/Profiles/Components/ProfileHeaderView.swift:78–89](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Components/ProfileHeaderView.swift#L78-L89) | Passes URL to compact avatar. |
| [ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerView.swift:98–102](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerView.swift#L98-L102) | Captures URL into ExpandedAvatarItem for modal. |

**If changed alone:**

1. Changing resolveURL return from String? to media descriptor without both conformers and ProfileOwnerService helper breaks compile.
2. Replacing profile_photo_url String with object breaks installed client decoding; a new required expiry on client breaks responses from old server.
3. Computing response expiry after signing or rounding TTL upward can keep stale URL alive in UI/cache beyond actual signature. Nil-only fallback cannot distinguish no photo from signer outage.

**Coordinated edits, correct resulting behavior, and order:**

1. Return signing metadata from same issuance clock: URL, actual expiry and availability semantics; local provider reports nonexpiring dev reference explicitly or enforces matching signed expiry, never fictitious deadline.
2. Keep profile_photo_url during additive wire migration and add optional explicit expiry/status/reference version; update server and iOS DTO, CodingKeys, mapper and fixtures together.
3. Coordinate category10: key lifetime of cache entry must not exceed actual signed URL validity minus explicit margin; prefer stable reference caching and reacquire URL. Do not use ceil of remaining seconds.
4. Retain legacy response handling only as an explicitly supported fallback, e.g. refresh on load/failure instead of pretending unknown expiry equals fresh forever. Rollback remains safe with optional additive fields.

**Verification required:**

1. Fake signer slow request, expiry exact boundary, optional old response field compatibility, local nonexpiring vs S3 expiring metadata, signer outage distinct from no-photo, no forbidden viewer receives URL.

**Evidence qualification:** Confirmed String/DTO consumer chain; lifecycle descriptor is proposed. Correction: old plan must not assign independently computed or rounded-up expiry to provider URL.


<a id="m017"></a>
### M017 — ProfileAvatarView.AsyncImage / ExpandedAvatarItem

**Origin blocks:**

- [ios-app/Muses3/Features/Profiles/Components/ProfileAvatarView.swift:14–39](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Components/ProfileAvatarView.swift#L14-L39)
- [ios-app/Muses3/Features/Profiles/Components/ExpandedProfileAvatarView.swift:3–7](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Components/ExpandedProfileAvatarView.swift#L3-L7)
- [ios-app/Muses3/Features/Profiles/Components/ExpandedProfileAvatarView.swift:52–67](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Components/ExpandedProfileAvatarView.swift#L52-L67)
- [ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerView.swift:27–59](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerView.swift#L27-L59)

**Current named contracts:** `ProfileAvatarView.AsyncImage`; `ExpandedAvatarItem`; `ExpandedProfileAvatarView`; `snapshot photo URL renewal`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerView.swift:95–127](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerView.swift#L95-L127) | Header uses loaded snapshot; avatar tap freezes URL into modal item; refreshable invokes presenter.refresh. |
| [ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerPresenter.swift:79–113](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerPresenter.swift#L79-L113) | Refresh reloads DTO but can restore old snapshot on failure. |
| [ios-app/Muses3/Features/Profiles/Core/ProfileOwnerSnapshot.swift:59–71](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Core/ProfileOwnerSnapshot.swift#L59-L71) | Snapshot conversion discards expiry currently absent from DTO. |
| [server/Sources/MusesServer/Modules/Profiles/Services/ProfileOwnerService.swift:98–102](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Profiles/Services/ProfileOwnerService.swift#L98-L102) | Optional server cache can return DTO with embedded URL when activated; active controller omits cache. |

**If changed alone:**

1. Refreshing underlying viewState alone need not renew an already-open modal because ExpandedAvatarItem copied URL on tap.
2. Making both AsyncImage views independently refresh whole profile on every failure can cause a request loop or duplicate refreshes.
3. Treating network decode failure or 403 expired image as account unauthorized improperly clears app session; image origin has its own credential.

**Coordinated edits, correct resulting behavior, and order:**

1. Carry media reference/expiry through snapshot and one shared owner media renewal operation; both compact and expanded renderers consume current descriptor or a bounded renewal callback rather than permanent copied URL.
2. When descriptor renews, update/recreate modal item without disrupting user intent; capture target user/reference generation so old renewal cannot replace new photo/account.
3. Retry on actual media lifetime/availability semantics with one coalesced renewal and bounded retry; no global auth recovery for object-store 403. Preserve honest no-photo and temporary-unavailable UI.
4. Additive view initializer updates require all call sites listed. Preserve old DTO fallback and cache-disabled truth; do not claim existing inactive server cache leaks data.

**Verification required:**

1. Hold expanded avatar open past signed TTL then renew; compact/expanded concurrent failure produces one renewal; replace photo while open; offline failure remains bounded; object-store 403 leaves app tokens untouched.

**Evidence qualification:** Confirmed source dependency; proposed design must be implemented and tested.


<a id="category-9"></a>
## Category 9 — Profile semantics and presentation

<a id="p001"></a>
### P001 — Metric availability must cross the whole owner projection and UI contract

**Origin blocks:**

- [server/Sources/MusesServer/Modules/Profiles/Services/ProfileOwnerService.swift:66–96](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Profiles/Services/ProfileOwnerService.swift#L66-L96)
- [server/Sources/MusesServer/Modules/Profiles/Services/ProfileOwnerService.swift:136–140](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Profiles/Services/ProfileOwnerService.swift#L136-L140)
- [server/Sources/MusesServer/Modules/Profiles/Models/ProfileMetrics.swift:17–78](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Profiles/Models/ProfileMetrics.swift#L17-L78)
- [server/Sources/MusesServer/Modules/Profiles/Migrations/CreateProfileMetrics.swift:9–25](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Profiles/Migrations/CreateProfileMetrics.swift#L9-L25)

**Current named contracts:** `trustScore`; `lastComputedAt`; `userScore`; `scoreProgress`; `followersCount`; `followingCount`; `friendsCount`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [server/Sources/MusesServer/Modules/Profiles/Controllers/OwnerProfileController.swift:68–96](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Profiles/Controllers/OwnerProfileController.swift#L68-L96) | Server Content response defines required numeric wire fields. |
| [ios-app/Muses3/Infrastructure/Networking/Profile/DTOs/ProfileOwnerResponseDTO.swift:10–76](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Profile/DTOs/ProfileOwnerResponseDTO.swift#L10-L76) | Client Decodable/CodingKeys currently require those numbers. |
| [ios-app/Muses3/Features/Profiles/Core/ProfileOwnerSnapshot.swift:24–71](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Core/ProfileOwnerSnapshot.swift#L24-L71) | Domain properties and initializer copy/clamp required scalarvalues. |
| [ios-app/Muses3/Features/Profiles/Components/ProfileHeaderView.swift:80–132](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Components/ProfileHeaderView.swift#L80-L132) | Header passes scalar score/counts into concrete components. |
| [ios-app/Muses3/Features/Profiles/Components/ProfileScoreRing.swift:19–64](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Components/ProfileScoreRing.swift#L19-L64) | Formatting/accessibility require score/progress numbers. |
| [ios-app/Muses3/Features/Profiles/Components/ProfileStatButton.swift:14–50](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Components/ProfileStatButton.swift#L14-L50) | Count formatting/action/accessibility need explicit unavailable state. |

**If changed alone:**

1. Returning null/removing user_score server-only makes old client fail decoding, not display unavailable.
2. Adding optional numeric fields but using zero defaults preserves the semantic bug; changing Swift property names without CodingKeys changes wire silently.
3. Int conversion of invalid/nonfinite stored trust can trap before response; changing value meaning in existing trust column corrupts moderation semantics.

**Coordinated edits, correct resulting behavior, and order:**

1. Deploy additive explicit availability/version information with old client/min version strategy; migrate server DTO, client DTO, domain initializer, component APIs and accessibility together.
2. Immediate safe interpretation is unavailable/uncomputed rather than creating a scoring engine. Preserve trust/completion fields and historical DB meaning; add a forward migration only if real new computed data is introduced.
3. Test legacy rows with lastComputedAt nil and distinguish known zero from DB default zero.

**Verification required:**

1. Old/new DTO fixtures, missing row, computed zero, trust change, noNaN/overflow, unknown metric status, UI/accessibility accurately state availability.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="p002"></a>
### P002 — Failable identity mapping changes interactor error handling and joined-date formatting

**Origin blocks:**

- [server/Sources/MusesServer/Modules/Profiles/Services/ProfileOwnerService.swift:83–96](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Profiles/Services/ProfileOwnerService.swift#L83-L96)
- [ios-app/Muses3/Features/Profiles/Core/ProfileOwnerSnapshot.swift:59–83](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Core/ProfileOwnerSnapshot.swift#L59-L83)
- [ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerInteractor.swift:58–100](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerInteractor.swift#L58-L100)

**Current named contracts:** `UserID(dto.userID)`; `ProfileOwnerSnapshot.init(from:)`; `userID`; `joinedAt`; `joinedDateDisplay`; `displayName`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Features/Profiles/Core/ProfileOwnerSnapshot.swift:24–54](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Core/ProfileOwnerSnapshot.swift#L24-L54) | Stored immutable types must represent chosen date/metric availability. |
| [ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerPresenter.swift:41–113](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerPresenter.swift#L41-L113) | Receives mapped snapshot or typed feature error; must not swallow mapping failure into stale access denial. |
| [ios-app/Muses3/Features/Profiles/Components/ProfileHeaderView.swift:89–110](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Components/ProfileHeaderView.swift#L89-L110) | Joined date Text currently expects non optional String. |
| [ios-app/Muses3/Features/Profiles/Core/ProfileOwnerError.swift:54–64](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Core/ProfileOwnerError.swift#L54-L64) | Contract failure must not become authSessionExpired or an endlessly retryable unknown failure. |

**If changed alone:**

1. Changing init to throws requires try and typed catch at the actual interactor call; optional initializer needs guard instead of arbitrary replacement identity.
2. Making joinedAt optional without joinedDateDisplay/header changes breaks compile or crashes forced formatting.
3. Rejecting legitimate optional name/no_role values as corruption removes valid users; separate requirements from display defaults.

**Coordinated edits, correct resulting behavior, and order:**

1. Validate actual fetched ID and request/response identity equality; define historical missing date as unavailable or explicit data repair.
2. Update server wire compatibility, client DTO, dateformatter/domain types and header before removing fabricated fallback.
3. Preserve nonfinite/range validation as contract error with safe diagnostics; cancellation stays neutral.

**Verification required:**

1. Malformed UUID, valid different owner, missing created At, optional name/no role, invalid metrics and mapping error without logout or fabricated identity.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="p003"></a>
### P003 — Unknown account type and no_role affect badges, tabs and refresh normalization

**Origin blocks:**

- [ios-app/Muses3/Domain/Common/CreatorRole.swift:25–49](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Domain/Common/CreatorRole.swift#L25-L49)
- [ios-app/Muses3/Features/Profiles/Core/ProfileTab.swift:42–49](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Core/ProfileTab.swift#L42-L49)
- [ios-app/Muses3/Features/Profiles/Core/ProfileOwnerSnapshot.swift:27–29](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Core/ProfileOwnerSnapshot.swift#L27-L29)
- [ios-app/Muses3/Features/Profiles/Core/ProfileOwnerSnapshot.swift:63–63](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Core/ProfileOwnerSnapshot.swift#L63-L63)

**Current named contracts:** `CreatorRole.from(rawAccountType:)`; `SignupRoleOption`; `no_role`; `ProfileTab.tabs(for:)`; `selectedTab`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Features/Profiles/Components/ProfileHeaderView.swift:85–100](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Components/ProfileHeaderView.swift#L85-L100) | Optional badge currently nil for both unknown and no_role. |
| [ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerPresenter.swift:58–63](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerPresenter.swift#L58-L63) | Only initial success normalizes selectedTab; refresh currently does not. |
| [ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerPresenter.swift:97–100](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerPresenter.swift#L97-L100) | Only initial success normalizes selectedTab; refresh currently does not. |
| [ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerView.swift:113–120](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerView.swift#L113-L120) | Available tab list and selected tab must be coherent on every snapshot. |
| [ios-app/Muses3/Features/Authentication/Signup/Core/SignupRoleOption.swift:3–31](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Signup/Core/SignupRoleOption.swift#L3-L31) | Wire accounttype source must remain aligned with canonical validation A005. |

**If changed alone:**

1. Adding an unknown case to CreatorRole itself can make existing exhaustive switches fail; mapping unknown to a known creator grants unintended capability.
2. A refresh role change can keep selectedTab outside the displayed tab list even though request succeeded.

**Coordinated edits, correct resulting behavior, and order:**

1. Prefer explicit parsed account type/provenance while preserving CreatorRole canonical values; update badge/tab policy and Codable compatibility deliberately.
2. Centralize success application for initial load/refresh/retry and normalize selectedTab after every accepted role change.

**Verification required:**

1. Every canonical role, no_role, unknown future type, creator-to-no_role refresh with creator-only tab selected and return to allowed tab.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="p004"></a>
### P004 — Freshness state changes every phase switch and terminal modal behavior

**Origin blocks:**

- [ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerViewState.swift:13–23](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerViewState.swift#L13-L23)
- [ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerViewState.swift:35–68](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerViewState.swift#L35-L68)
- [ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerPresenter.swift:41–126](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerPresenter.swift#L41-L126)

**Current named contracts:** `ProfileOwnerPhase`; `loaded`; `refreshing`; `failed`; `snapshot`; `isLoading`; `isRefreshing`; `error`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerView.swift:67–89](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerView.swift#L67-L89) | Exhaustive phase switch, refreshable, error retry button and sheets consume current helpers. |
| [ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerView.swift:95–128](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerView.swift#L95-L128) | Exhaustive phase switch, refreshable, error retry button and sheets consume current helpers. |
| [ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerView.swift:147–174](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerView.swift#L147-L174) | Exhaustive phase switch, refreshable, error retry button and sheets consume current helpers. |
| [ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerRouter.swift:1–48](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerRouter.swift#L1-L48) | showingEditProfile/showingRelationships state must reset on terminal owner/access loss. |
| [ios-app/Muses3/Features/Profiles/Core/ProfileOwnerError.swift:13–64](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Core/ProfileOwnerError.swift#L13-L64) | Typed terminal-versus-transient determines retain/clear behavior. |
| [ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerInteractor.swift:49–100](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerInteractor.swift#L49-L100) | Cancellation and contract failures feed presenter result handling. |

**If changed alone:**

1. Adding stale enum case without updating exhaustive View switch fails compile; changing helper snapshot to include stale inconsistently hides or retains wrong data.
2. Keeping old snapshot after 403/404 can display private data after access gone; clearing old snapshot on every timeout destroys useful authorized state.
3. Sheet state can outlive invalidated snapshot and still show an old expanded photo.

**Coordinated edits, correct resulting behavior, and order:**

1. Choose one freshness representation, update enum/helpers/View/presenter as one unit; retain last successful data only while authorization remains valid.
2. Apply terminal denial/identity invalidation to route/sheet state too, and keep retry eligibility from T008.
3. Do not add a parallel state machine or nested-observation subscriptions: View already observes the actual View State.

**Verification required:**

1. Initial load, manual refresh, retry, stale offline, 403, 404, protocol error, cancellation, modals open at logout and accessibility freshness.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="p005"></a>
### P005 — Correction: profile DI changes must update both construction paths and StateObject identity

**Origin blocks:**

- [ios-app/Muses3/Application/DependencyInjection/Assembly/Profiles/ProfileAssembly.swift:31–40](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/DependencyInjection/Assembly/Profiles/ProfileAssembly.swift#L31-L40)
- [ios-app/Muses3/Application/DependencyInjection/Assembly/Profiles/ProfileAssembly.swift:64–98](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/DependencyInjection/Assembly/Profiles/ProfileAssembly.swift#L64-L98)
- [ios-app/Muses3/Application/MainTabs/MainTabShellView.swift:150–155](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/MainTabs/MainTabShellView.swift#L150-L155)

**Current named contracts:** `ProfileAssembly.build(userID:profileAPIClient:telemetry:)`; `ProfileOwnerCoordinatorView`; `@StateObject`; `userID`; `generation`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Application/AppRoot/AppRootView.swift:68–87](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/AppRoot/AppRootView.swift#L68-L87) | Second live construction path: full-screen profile/deeplink route also calls ProfileAssembly.build. |
| [ios-app/Muses3/Application/MainTabs/MainTabCoordinator.swift:1–28](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/MainTabs/MainTabCoordinator.swift#L1-L28) | Shellfactory carries dependencies into MainTabShellView. |
| [ios-app/Muses3/Application/AppRoot/AppRootState.swift:93–130](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/AppRoot/AppRootState.swift#L93-L130) | Root owns shared profile client/session/telemetry graph. |
| [ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerPresenter.swift:41–126](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerPresenter.swift#L41-L126) | Outstanding loads need generation/coalescing; repeated retry can overlap. |
| [ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerView.swift:81–88](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerView.swift#L81-L88) | Task, pullrefresh, retry all initiate same presenter work. |
| [ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerView.swift:126–128](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerView.swift#L126-L128) | Task, pullrefresh, retry all initiate same presenter work. |
| [ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerView.swift:156–159](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerView.swift#L156-L159) | Task, pullrefresh, retry all initiate same presenter work. |

**If changed alone:**

1. Adding build parameter only to shell call leaves full-screen profile failing compilation or missing generation context.
2. Changing View struct userID does not automatically replace StateObjects/interactor captured ID; token rotation-triggered re creation unnecessarily resets valid UI.
3. Cancellation alone cannot prevent an already-completing request from mutating replaced graph state.

**Coordinated edits, correct resulting behavior, and order:**

1. Thread new dependencies through both build calls and their factories; tie graph identity to owner+local generation, not accessToken value.
2. Coalesce/supersede loads and compare generation before terminal UI write; dismiss sheets when owner graph invalidates.
3. Do not assert a demonstrated current cross account leak; prove retention/reordering using controlled responses.
4. Original 9.12 listed shell construction. Full-screen AppRootView.swift:78–87 is another active ProfileAssembly.build caller and must receive every new context dependency too.

**Verification required:**

1. Shell profile/fullscreen profile/deeplink all compile and receive sameowner context; A-to-B replacement with held A response; ordinary token refresh preserves valid screen.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="category-10"></a>
## Category 10 — Cache, local persistence and replay

<a id="p006"></a>
### P006 — Inactive server cache must not be enabled accidentally by a protocol cleanup

**Origin blocks:**

- [server/Sources/MusesServer/Modules/Profiles/Controllers/OwnerProfileController.swift:31–54](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Profiles/Controllers/OwnerProfileController.swift#L31-L54)
- [server/Sources/MusesServer/Modules/Profiles/Services/ProfileOwnerService.swift:45–60](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Profiles/Services/ProfileOwnerService.swift#L45-L60)
- [server/Sources/MusesServer/Modules/Profiles/Services/ProfileOwnerService.swift:98–102](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Profiles/Services/ProfileOwnerService.swift#L98-L102)
- [server/Sources/MusesServer/Infrastructure/Cache/CachePort.swift:10–20](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Cache/CachePort.swift#L10-L20)

**Current named contracts:** `cachePort`; `CacheKey.userProfile`; `CacheKey.feedTimeline`; `CacheKey.searchResults`; `CacheKey.groupMembership`; `TTL.userProfile`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [server/Sources/MusesServer/Infrastructure/Cache/InMemoryCacheService.swift:4–37](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Cache/InMemoryCacheService.swift#L4-L37) | Generic memory adapter currently unused by owner composition. |
| [server/Sources/MusesServer/Infrastructure/Cache/RedisCacheService.swift:3–44](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Cache/RedisCacheService.swift#L3-L44) | Generic Redis adapter also not constructed in production profile path. |
| [profile_system_build_plan.md:382–409](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/profile_system_build_plan.md#L382-L409) | Proposed 900 sceiling is a policy target, not proof cache currently active. |
| [profile_system_build_plan.md:995–998](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/profile_system_build_plan.md#L995-L998) | Proposed 900 sceiling is a policy target, not proof cache currently active. |

**If changed alone:**

1. Passing an available cache instance while changing signatures activates an untestedpath and changes freshness/security behavior.
2. Changing key format without schema namespace leaves stale or incompatible DTOblobs accessible; space underscore query alias remains if only TTL changes.
3. Viewer-ID everywhere can over part it i on true group facts; omitting context for viewer-dependent permission decisions can cross-scope results.

**Coordinated edits, correct resulting behavior, and order:**

1. Keep disabled until actual journey needs it; document value/projection/version and re authorize before lookup.
2. Namespace new DTO/key formats; owner-only projection can use owner namespace+target when access rechecked, while future feed/search/permission values include actual viewer/filter/cursor context.
3. Use structured canonical key encoding, and never build unused cache families merely to satisfy forward-looking concerns.

**Verification required:**

1. Seeded private cache cannot bypass owner 403; schema namespace miss; space/underscore filters distinct; future viewer results cannot alias; DB truth on cache outage.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="p007"></a>
### P007 — Projection invalidation follows the real User write owner, not an unused Profile revision

**Origin blocks:**

- [server/Sources/MusesServer/Modules/Profiles/Models/Profile.swift:16–47](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Profiles/Models/Profile.swift#L16-L47)
- [server/Sources/MusesServer/Modules/Profiles/Migrations/CreateProfile.swift:10–17](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Profiles/Migrations/CreateProfile.swift#L10-L17)
- [server/Sources/MusesServer/Modules/Profiles/Services/ProfileOwnerService.swift:62–102](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Profiles/Services/ProfileOwnerService.swift#L62-L102)

**Current named contracts:** `visibilityMode`; `isSearchable`; `projectionVersion`; `projectionCacheInvalidatedAt`; `User.displayName`; `User.bio`; `User.profilePhotoKey`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift:87–130](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift#L87-L130) | Creates promoted User identity/photo used by owner read. |
| [server/Sources/MusesServer/Modules/Profiles/Controllers/OwnerProfileController.swift:31–54](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Profiles/Controllers/OwnerProfileController.swift#L31-L54) | Authorization remains before signing/cache; public privacy policy is not implemented here. |
| [ios-app/Muses3/Features/Profiles/Views/EditProfileView/EditProfileView.swift:23–57](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Views/EditProfileView/EditProfileView.swift#L23-L57) | Future identity edit currently has no authoritative write; invalidate upon actual Phase 7 commit. |
| [server/Sources/MusesServer/Infrastructure/Cache/CachePort.swift:10–20](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Cache/CachePort.swift#L10-L20) | Exact projection namespace/version must be used consistently for cache write/read/delete. |

**If changed alone:**

1. Incrementing Profile.projectionVersion alone changes no active owner read because service reads User/metrics and never loads Profile.
2. Changing key format/revision without reader knowing the current revision can keep stale data; TTL alone cannot deliver immediate block privacy promises.

**Coordinated edits, correct resulting behavior, and order:**

1. Choose authority/revision update at each committed identity/policy write when implemented; make reader observe that authority before cache lookup.
2. Keep owner-only access checks; add server viewer/target/content decision when first non-owner journey exists, consume across its active surfaces.
3. Define signed Url revocation limitations with M016; clearing cache cannot revoke already issued URL.

**Verification required:**

1. Committed identity edit reflectedfresh; rollback leaves old projection; old private cache cannot restore deleted/blockedtarget; policy change+signed Url behavior match declared contract.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="p008"></a>
### P008 — Cache lifetime conversion must not extend media validity or trap on invalid numbers

**Origin blocks:**

- [server/Sources/MusesServer/Infrastructure/Cache/InMemoryCacheService.swift:4–37](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Cache/InMemoryCacheService.swift#L4-L37)
- [server/Sources/MusesServer/Infrastructure/Cache/RedisCacheService.swift:14–40](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Cache/RedisCacheService.swift#L14-L40)
- [server/Sources/MusesServer/Infrastructure/Cache/CachePort.swift:17–20](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Cache/CachePort.swift#L17-L20)

**Current named contracts:** `ttl: TimeInterval`; `expiresAt`; `Int(ttl.rounded())`; `max(1,...)`; `get`; `exists`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [server/Sources/MusesServer/Modules/Profiles/Services/ProfileOwnerService.swift:98–102](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Profiles/Services/ProfileOwnerService.swift#L98-L102) | Future cache writer passes policy TTL; effective media validity must be computed before adapter. |
| [server/Sources/MusesServer/Core/Config/AppConfig+Storage.swift:56–59](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Core/Config/AppConfig%2BStorage.swift#L56-L59) | Down load lifetime is separate from identity TTL. |
| [server/Sources/MusesServer/Infrastructure/Storage/S3StorageService.swift:161–175](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Infrastructure/Storage/S3StorageService.swift#L161-L175) | Signed expiry actual source; use returned metadata M016. |

**If changed alone:**

1. Redis minimum 1 s can cache expired/zero-remaining data; rounding up can exceed security ceiling; NaN/overflow integer conversion can trap.
2. Memory get/exists disagreeing expiry equality makes boundary behavior provider dependent.

**Coordinated edits, correct resulting behavior, and order:**

1. Validate finite positive bounded TTL at shared boundary; no cache/miss for non positive validity.
2. Use non extending expiration conversion; cap by actual Url remaining minus margin if complete DTO cached.
3. Do not extend TTL oncachehit; adapter errors remain miss/fallback only when authorized Db read available.

**Verification required:**

1. Negative, zero, fractional, NaN, infinity, huge TTL; exact expiry; Redis/memory parity; URL near window never fresh past deadline.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="p009"></a>
### P009 — Private local scope requires Codable and collection-key migration before activation

**Origin blocks:**

- [ios-app/Muses3/PlatformCore/LoggingTracking/PersistentTelemetryStores.swift:60–79](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/LoggingTracking/PersistentTelemetryStores.swift#L60-L79)
- [ios-app/Muses3/PlatformCore/LoggingTracking/PersistentTelemetryStores.swift:97–102](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/LoggingTracking/PersistentTelemetryStores.swift#L97-L102)
- [ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift:179–207](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift#L179-L207)
- [ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift:443–450](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift#L443-L450)
- [ios-app/Muses3/PlatformCore/Errors/PersistentErrorStores.swift:3–31](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/Errors/PersistentErrorStores.swift#L3-L31)
- [ios-app/Muses3/PlatformCore/Errors/PersistentErrorStores.swift:65–70](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/Errors/PersistentErrorStores.swift#L65-L70)

**Current named contracts:** `FeatureStateSnapshotRecord`; `featureKey`; `expiresAt`; `RetryOperationRecord`; `idempotencyKey`; `feature_state_snapshot`; `retry_operation_queue`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/PlatformCore/LoggingTracking/ObservabilityCenter.swift:37–62](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/LoggingTracking/ObservabilityCenter.swift#L37-L62) | Actively constructs stores for diagnostics, not private profile cache. |
| [ios-app/Muses3/PlatformCore/LoggingTracking/Diagnostics/DiagnosticsCenter.swift:34–40](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/LoggingTracking/Diagnostics/DiagnosticsCenter.swift#L34-L40) | Known snapshot writer uses redacted diagnostic state; retain its allowed scope. |
| [ios-app/Muses3/PlatformCore/Storage/OfflineQueue.swift:10–42](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/Storage/OfflineQueue.swift#L10-L42) | Business intent model needs owner/session fields before use. |
| [ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift:294–352](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift#L294-L352) | The adapter round trip currently over loads idempotency Key with feature Area. |
| [ios-app/Muses3/Application/Session/Services/SessionManager.swift:205–226](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Session/Services/SessionManager.swift#L205-L226) | Logout purge must be scope aware and preserve pending revocations/security evidence. |

**If changed alone:**

1. Adding required Codable owner field breaks reading existing Json files; treating unknown owner as current signed in owner can replay another users intent.
2. Changing only idempotencyKey write leaves read mapping reconstructing invalid FeatureArea/default platform Core.
3. Purging all stores on logout can erase diagnostic/crash/revocation evidence while notcancelling late old writer.

**Coordinated edits, correct resulting behavior, and order:**

1. Add versioned records and explicit legacy decoding; quarantine unknown private owner, preserve legitimate trusted diagnostic namespace.
2. Separate featureArea from durable idempotencykey and preserve fields in reconstruction/scheduling.
3. Enforce expiry on read even without prune, scope lookup/removal/replay, and generation fence afterawait. Activate only when real private journey selected.

**Verification required:**

1. Old Json decode, expired snapshot no save, A logout Breads/replay, unknown owner legacy, late old write post purge; diagnostics retention and revocation intent survive as intended.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="p010"></a>
### P010 — All five collection stores must move to one serialized engine mutation boundary

**Origin blocks:**

- [ios-app/Muses3/Infrastructure/Storage/LocalDatabaseEngine.swift:37–49](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Storage/LocalDatabaseEngine.swift#L37-L49)
- [ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift:86–91](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift#L86-L91)
- [ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift:111–139](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift#L111-L139)
- [ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift:151–167](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift#L151-L167)
- [ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift:179–184](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift#L179-L184)
- [ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift:195–207](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift#L195-L207)
- [ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift:219–224](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift#L219-L224)
- [ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift:237–271](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift#L237-L271)
- [ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift:364–369](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift#L364-L369)
- [ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift:380–410](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift#L380-L410)

**Current named contracts:** `readCollection(named:as:)`; `writeCollection(_:named:)`; `loadRecords`; `saveRecords`; `prune`; `LocalDatabaseEngine actor`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift:424–450](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift#L424-L450) | Typed load/save extensions encode fixed collection names and record types; preserve wire on disk. |
| [ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/AnalyticsEngine.swift:85–109](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/AnalyticsEngine.swift#L85-L109) | Active outbox ack/failure operations caninterleave with enqueue/prune. |
| [ios-app/Muses3/PlatformCore/Errors/AppError.swift:169–188](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/Errors/AppError.swift#L169-L188) | Crash delivery deletes/schedules current staging records. |
| [ios-app/Muses3/PlatformCore/LoggingTracking/ObservabilityCenter.swift:37–62](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/LoggingTracking/ObservabilityCenter.swift#L37-L62) | Composition can construct multiple wrapper objects sharing engine; wrapper lock alone insufficient. |

**If changed alone:**

1. Protecting only one wrapper still allows other wrapper instances/prune to overwrite collection state.
2. An async mutation closure with await can reenter actor, defeating atomicity.
3. Overwriting corrupt read with empty array loses unrelated records; changing collection names/encoders without migration orphans existing outbox.

**Coordinated edits, correct resulting behavior, and order:**

1. Read transform retain write in one non-suspending engine operation using Sendable/actor compatible types; record transform must not perform external I/O.
2. Move ALL listed read–modify–write blocks, including prune and delete, together. Preserve collection names/record encoding and propagate failures.
3. Retain atomic filesystem write for crash consistency but recognize it does not prevent logical interleaving by itself.

**Verification required:**

1. Many concurrent enqueue, enqueue vs ack, enqueue vs prune, two wrappers sharing the same engine; unchanged unrelated records; read/write corruption failures; restart retains unacked records.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="p011"></a>
### P011 — Offline acknowledgements, retry and dead-letter contracts affect every queue conformer

**Origin blocks:**

- [ios-app/Muses3/PlatformCore/Storage/OfflineQueue.swift:10–69](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/Storage/OfflineQueue.swift#L10-L69)
- [ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift:283–352](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift#L283-L352)
- [ios-app/Muses3/Infrastructure/OfflineQueue/OfflineQueueCoordinator.swift:26–59](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/OfflineQueue/OfflineQueueCoordinator.swift#L26-L59)

**Current named contracts:** `OfflineQueue.enqueue`; `dueItems`; `markSucceeded`; `markFailed`; `memoryFallback`; `ReplayHandler`; `maxAttempts`; `deadLettered`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Infrastructure/OfflineQueue/OfflineQueueTelemetry.swift:1–78](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/OfflineQueue/OfflineQueueTelemetry.swift#L1-L78) | Telemetry must describe confirmed persistence/ack/retry/dead letter outcome, not mereattempt. |
| [ios-app/Muses3/PlatformCore/Errors/PersistentErrorStores.swift:3–31](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/Errors/PersistentErrorStores.swift#L3-L31) | Durable operation fields/state protocols need matching changes. |
| [ios-app/Muses3/PlatformCore/Errors/PersistentErrorStores.swift:65–70](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/Errors/PersistentErrorStores.swift#L65-L70) | Durable operation fields/state protocols need matching changes. |
| [ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift:219–279](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift#L219-L279) | Underlying retry queue acknowledgement/attempt record reconstruction must retain new state and ownership. |

**If changed alone:**

1. Changing protocol async Void to throws/result requires both In Memory and persistent conformers and coordinator updates; an adapter that swallows errors retains misleading durable-success behavior.
2. Two replay passes can process same item across await without claim; mark Succeeded on dead letter loses intent needed for recovery.

**Coordinated edits, correct resulting behavior, and order:**

1. Keep unactivated business replay unactivated; before use add claim/coalescing, owner/generation validation and server idempotency.
2. Make enqueue/ack durability observable, terminal-versus-transient retry explicit and dead letter a bounded persisted state.
3. Preserve memory fallback non-durable label and clear it by scope; do not report durable delete before store ack.

**Verification required:**

1. Both conformers compile; duplicate passes, remove failure, terminal 403, 429 cooldown, cancel/account switch, maxattempts restart and persistent dead letter record.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="category-11"></a>
## Category 11 — Offered behavior and navigation

<a id="g001"></a>
### G001 — Capability-gating shell actions changes callback signatures and accessibility

**Origin blocks:**

- [ios-app/Muses3/Application/MainTabs/MainTabShellView.swift:90–94](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/MainTabs/MainTabShellView.swift#L90-L94)
- [ios-app/Muses3/Application/MainTabs/MainTabShellView.swift:145–165](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/MainTabs/MainTabShellView.swift#L145-L165)
- [ios-app/Muses3/Application/MainTabs/BottomNavBarView.swift:42–55](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/MainTabs/BottomNavBarView.swift#L42-L55)
- [ios-app/Muses3/Application/AppRoot/FeatureSurfacePlaceholderViews.swift:7–46](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/AppRoot/FeatureSurfacePlaceholderViews.swift#L7-L46)

**Current named contracts:** `onCreatePost`; `BottomNavBarView`; `contentView`; `MainTabShellPresenter.currentRoute`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Application/MainTabs/MainTabCoordinator.swift:1–28](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/MainTabs/MainTabCoordinator.swift#L1-L28) | The factory constructs the shell and must thread new capability inputs. |
| [ios-app/Muses3/Application/AppRoot/AppRootView.swift:68–87](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/AppRoot/AppRootView.swift#L68-L87) | Root constructs shell and fullscreen profile; gating one path does not cover the other. |
| [ios-app/Muses3/Application/Sidebar/SidebarPresenter.swift:1–38](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Sidebar/SidebarPresenter.swift#L1-L38) | Sidebar selects actual shell route; retain one authority. |

**If changed alone:**

1. Making on Create Post optional without button handling can leave enabled dead CTA; changing the initializer without the factory/root updates fails compile.
2. Removing placeholders by routing an unavailable feature to an unwired interactor creates false completion and new runtime failures.

**Coordinated edits, correct resulting behavior, and order:**

1. Pass availability from existing composition; disable or produce explicit unavailable action with accessibility state.
2. Replace only selected delivered route with real assembly and test from actual shell; keep unavailable destinations honest.

**Verification required:**

1. Every enabled Cta has observable outcome; disabled button accessibility; the actual shell route reaches its intended interactor/service.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="g002"></a>
### G002 — Owner versus public profile navigation must agree at both destination factories

**Origin blocks:**

- [ios-app/Muses3/Application/AppRoot/AppRootView.swift:78–87](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/AppRoot/AppRootView.swift#L78-L87)
- [ios-app/Muses3/Features/Explore/ExploreRouter.swift:23–25](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Explore/ExploreRouter.swift#L23-L25)
- [ios-app/Muses3/Features/Feed/FeedRouter.swift:29–31](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Feed/FeedRouter.swift#L29-L31)

**Current named contracts:** `AppRoute.profile(userID:)`; `ProfileAssembly.build`; `viewerID`; `targetID`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Application/MainTabs/MainTabShellView.swift:150–155](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/MainTabs/MainTabShellView.swift#L150-L155) | Shell profile destination also uses owner assembly. |
| [server/Sources/MusesServer/Modules/Profiles/Controllers/OwnerProfileController.swift:25–54](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Profiles/Controllers/OwnerProfileController.swift#L25-L54) | Server rejects another user owner request with 403; retain Idor defense. |
| [ios-app/Muses3/Infrastructure/Networking/VaporAPIClient+Profile.swift:23–138](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/VaporAPIClient%2BProfile.swift#L23-L138) | Current 403 recoverywouldturnnavigationmismatchintosessionfailureunlessT001/T008 fixed. |
| [ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerRouter.swift:1–48](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerRouter.swift#L1-L48) | Sheet navigation is owner-specific. |

**If changed alone:**

1. Treating every.profile target as owner breaks exploration/deeplinks; weakening the server owner guard to fix the UI exposes the private projection.
2. Adding new App Route case without all root/shell switch/deep-link mapping updates fails compilation or leaves navigation unhandled.

**Coordinated edits, correct resulting behavior, and order:**

1. Until public journey exists restrict owner assembly to authenticated owner and provide unavailable projection for others.
2. When implemented dispatch to server-authorized public projection with separate DTO/fields; update both factories and deep-link handling together.

**Verification required:**

1. Own profile works; another user's deep link returns the appropriate public/unavailable UI without logout; server owner endpoint still 403; anonymous shared Url safe.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="g003"></a>
### G003 — Settings success values require immutable state replacement and real persistence

**Origin blocks:**

- [ios-app/Muses3/Features/Settings/SettingsInteractor.swift:10–46](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Settings/SettingsInteractor.swift#L10-L46)
- [ios-app/Muses3/Features/Settings/SettingsEntity.swift:12–35](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Settings/SettingsEntity.swift#L12-L35)
- [ios-app/Muses3/Features/Settings/SettingsPresenter.swift:25–90](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Settings/SettingsPresenter.swift#L25-L90)

**Current named contracts:** `SettingsInteracting`; `SettingsState.notificationsEnabled`; `analyticsOptOut`; `privacyMode`; `defaultState`; `loadSettings`; `updateNotifications`; `updateAnalyticsOptOut`; `updatePrivacyMode`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Features/Settings/SettingsRouter.swift:27–41](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Settings/SettingsRouter.swift#L27-L41) | Sub route availability must match actual capability. |
| [ios-app/Muses3/Application/MainTabs/MainTabShellView.swift:162–162](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/MainTabs/MainTabShellView.swift#L162-L162) | Current settings destination is placeholder and does not construct this interactor/presenter. |
| [server/Sources/MusesServer/Modules/Settings/Services/SettingsService.swift:4–25](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Settings/Services/SettingsService.swift#L4-L25) | Audit only helper is not persisted settings write. |
| [ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/PrivacyAwareEventFilter.swift:11–33](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/PrivacyAwareEventFilter.swift#L11-L33) | ConsentpolicyisinG004; returning Void does not change it. |

**If changed alone:**

1. Changing Void write into saved Settings State requires protocol/conformer/presenter consumption and mock updates.
2. Settings State fields are let; attempting in-place field mutation fails compilation, use authoritative immutable value replacement.
3. Throwing unsupported is intentional behavior change; unchanged UI can appear like failure without availability state.
4. Newserver endpoint alone has no actual shell consumer; do not count it delivered.

**Coordinated edits, correct resulting behavior, and order:**

1. Keep inactive Settings inactive until selected; separate capability/loading from default pre view value.
2. Return confirmed persisted state and apply only latest request/version; revert/retain prior state on failure.
3. Wire one actual assembly/API/DTO/server validation/store path when activated; delegateexplicitlogouttoS013.

**Verification required:**

1. Save fresh read relaunch; unsupported and failed writes never look saved; a stale delayed load cannot overwrite a confirmed toggle; actual shell activation verified.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="g004"></a>
### G004 — Analytics opt-out crosses enqueue, persisted outbox and later delivery

**Origin blocks:**

- [ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/PrivacyAwareEventFilter.swift:11–33](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/PrivacyAwareEventFilter.swift#L11-L33)
- [ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/AnalyticsEngine.swift:41–55](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/AnalyticsEngine.swift#L41-L55)
- [ios-app/Muses3/PlatformCore/LoggingTracking/ObservabilityCenter.swift:54–62](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/LoggingTracking/ObservabilityCenter.swift#L54-L62)

**Current named contracts:** `PrivacyAwareEventFilter.sanitize`; `allows`; `AnalyticsEngine`; `analyticsOptOut`; `privacyClassification`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Features/Settings/SettingsInteractor.swift:36–38](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Settings/SettingsInteractor.swift#L36-L38) | Saved preference currently unsupported; no real consent source exists. |
| [ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/AnalyticsEngine.swift:85–109](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/AnalyticsEngine.swift#L85-L109) | Delivery can flush already queued optional data after a new preference. |
| [ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift:86–139](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Storage/ClientLocalPersistenceStores.swift#L86-L139) | Outbox retention/removalmustuseP010 atomic mutations. |

**If changed alone:**

1. Filtering only new enqueue leaves queued optional analytics deliverable; deleting all outbox without classification can drop required security diagnostics.
2. Injecting mutable MainActor consent into Sendable/nonisolated filter without an explicit contract causes actor/data-raceproblems.

**Coordinated edits, correct resulting behavior, and order:**

1. Define essential versus optional policy and trusted scoped persisted consent; apply at acceptance and delivery with explicit pending record disposition.
2. Thread policy through Observability Center/engine/filter composition rather than another analytics client; preserve redaction independently.

**Verification required:**

1. Opt-out acknowledgement followed by new enqueue and pending flush; optin/account switch; required safe diagnostics retained; consent-read failure policy and actor compile check.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="g005"></a>
### G005 — Discovery availability and request ordering change presenter-facing result semantics

**Origin blocks:**

- [ios-app/Muses3/Features/Explore/ExploreInteractor.swift:10–18](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Explore/ExploreInteractor.swift#L10-L18)
- [ios-app/Muses3/Features/Explore/ExploreInteractor.swift:32–43](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Explore/ExploreInteractor.swift#L32-L43)
- [ios-app/Muses3/Features/Explore/ExploreEntity.swift:12–19](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Explore/ExploreEntity.swift#L12-L19)
- [ios-app/Muses3/Features/Explore/ExploreEntity.swift:47–50](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Explore/ExploreEntity.swift#L47-L50)
- [ios-app/Muses3/Features/Explore/ExplorePresenter.swift:48–109](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Explore/ExplorePresenter.swift#L48-L109)

**Current named contracts:** `ExploreInteracting`; `search(query:)`; `loadFeaturedCreators`; `SearchQuery.text`; `searchTask`; `creators`; `isLoading`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Features/Explore/ExploreRouter.swift:23–29](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Explore/ExploreRouter.swift#L23-L29) | Creator/search navigation must respect actual projection availability. |
| [ios-app/Muses3/Application/MainTabs/MainTabShellView.swift:147–147](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/MainTabs/MainTabShellView.swift#L147-L147) | Current Explore tab is placeholder; stale response risk is preactivation. |
| [ios-app/Muses3/Features/Explore/ExplorePresenter.swift:25–27](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Explore/ExplorePresenter.swift#L25-L27) | Shared creators array is written by both featured and search responses. |
| [ios-app/Muses3/Features/Explore/ExplorePresenter.swift:76–109](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Explore/ExplorePresenter.swift#L76-L109) | Shared creators array is written by both featured and search responses. |

**If changed alone:**

1. Returning unsupported without state handling looks like generic empty/error; making response enum requires protocol/presenter/View updates.
2. Cancelling only the debounce sleep does not stop an already awaited search; featured task can later overwrite current query; an older defer can reset the latest loading flag.

**Coordinated edits, correct resulting behavior, and order:**

1. Keep empty arrays for genuine zero results; define unavailable/loaded/empty/failed when activated.
2. Tag both featured/search with query generation and guard all assignments/loading completion; use canonical Search Query.text.
3. On short/cleared query explicitly select featured state and cancel obsolete work; do not implement search backend solely for cleanup.

**Verification required:**

1. Query A after B, clear while pending, featured after search, cancel inside await, short query, unsupported vs zero; no actual activation claimed until Di wired.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="g006"></a>
### G006 — Navigation hooks and profile actions must not gain a second routing authority

**Origin blocks:**

- [ios-app/Muses3/Features/Explore/ExploreRouter.swift:27–29](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Explore/ExploreRouter.swift#L27-L29)
- [ios-app/Muses3/Features/Feed/FeedRouter.swift:25–27](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Feed/FeedRouter.swift#L25-L27)
- [ios-app/Muses3/Features/Feed/FeedRouter.swift:33–35](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Feed/FeedRouter.swift#L33-L35)
- [ios-app/Muses3/Features/Settings/SettingsRouter.swift:27–41](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Settings/SettingsRouter.swift#L27-L41)
- [ios-app/Muses3/Application/Sidebar/SidebarRouter.swift:13–23](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Sidebar/SidebarRouter.swift#L13-L23)
- [ios-app/Muses3/Features/Authentication/Login/LoginRouter.swift:44–52](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Login/LoginRouter.swift#L44-L52)
- [ios-app/Muses3/Features/Authentication/PhoneVerification/PhoneVerificationRouter.swift:28–30](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/PhoneVerification/PhoneVerificationRouter.swift#L28-L30)

**Current named contracts:** `Routing.push`; `MainTabShellPresenter`; `onTapSignup`; `onTapForgotPassword`; `navigateAfterVerification`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Features/Authentication/Login/LoginPresenter.swift:258–265](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Authentication/Login/LoginPresenter.swift#L258-L265) | Active buttons use App Router directly; legacy Login Router is not actual journey. |
| [ios-app/Muses3/Application/AppRoot/AppRootView.swift:122–128](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/AppRoot/AppRootView.swift#L122-L128) | Forgot password lands at an unsupported placeholder. |
| [ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerView.swift:46–59](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerView.swift#L46-L59) | Actual owner actions open sheets/content placeholders. |
| [ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerView.swift:82–89](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerView.swift#L82-L89) | Actual owner actions open sheets/content placeholders. |
| [ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerView.swift:186–217](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerView.swift#L186-L217) | Actual owner actions open sheets/content placeholders. |
| [ios-app/Muses3/Features/Profiles/Views/EditProfileView/EditProfileView.swift:23–57](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Views/EditProfileView/EditProfileView.swift#L23-L57) | Done currently dismisses, not saves. |
| [ios-app/Muses3/Features/Profiles/Views/UserRelationshipsView/UserRelationshipsView.swift:32–47](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Views/UserRelationshipsView/UserRelationshipsView.swift#L32-L47) | Currently placeholder tab selection, no paginated data. |

**If changed alone:**

1. Implementing unused hook rather than actual button changes tested standalone code without changing user journey.
2. Adding global root routing to phone hook conflicts with Session Manager/App Coordinator and can pop/signup reset.
3. Turning Done into Save without pending/failure handling loses draft edits or implies persistence.

**Coordinated edits, correct resulting behavior, and order:**

1. Reference-check unused hooks and retain/retire intentionally; wire typed routes and destinations only with owning feature.
2. Deliver identity edit with committed save->projection refresh/cache invalidation independent of moodboard/shop; preserve pending edits on failure.
3. Keep relationship/content capabilities gated until Phase 5/6 actual reads/actions work.

**Verification required:**

1. Actual enabled actions from shell; failed save keeps sheet; Session Manager owns root; unknown post/profile target safe; no empty hook is treated as a missing product requirement.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="g007"></a>
### G007 — Share URL and force-update destinations are externally deployed contracts

**Origin blocks:**

- [ios-app/Muses3/Features/Profiles/Components/ProfileHeaderView.swift:53–73](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Components/ProfileHeaderView.swift#L53-L73)
- [ios-app/Muses3/Features/Profiles/Components/ProfileHeaderView.swift:138–143](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Features/Profiles/Components/ProfileHeaderView.swift#L138-L143)
- [ios-app/Muses3/Application/Lifecycle/AppVersionGateService.swift:49–87](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Lifecycle/AppVersionGateService.swift#L49-L87)

**Current named contracts:** `ShareLink`; `profileShareURL`; `username`; `forceUpdate`; `minimumRequiredVersion`; `CFBundleShortVersionString`; `isVersion`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [server/Sources/MusesServer/Core/Config/AppConfig+System.swift:5–14](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Core/Config/AppConfig%2BSystem.swift#L5-L14) | Server version configuration can activate blocking client behavior. |
| [server/Sources/MusesServer/Modules/System/Controllers/SystemController.swift:9–14](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/System/Controllers/SystemController.swift#L9-L14) | Version manifest wire contract must remain compatible. |
| [ios-app/Muses3/Application/Lifecycle/AppLifecycleManager.swift:37–48](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Lifecycle/AppLifecycleManager.swift#L37-L48) | Force update early return happens before bootstrap; broken Cta can block recovery entirely. |
| [ios-app/Muses3/Application/Lifecycle/AppLifecycleManager.swift:63–70](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Lifecycle/AppLifecycleManager.swift#L63-L70) | Force update early return happens before bootstrap; broken Cta can block recovery entirely. |
| [ios-app/Muses3/Application/AppRoot/AppRootView.swift:78–87](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/AppRoot/AppRootView.swift#L78-L87) | Shared/a deep-linked profile ultimately needs an appropriate public projection. |

**If changed alone:**

1. Replacing Url string does not deploy AASA/public web profile; the homepage fallback silently shares the wrong target.
2. Enabling force update before valid store listing makes app unusable; malformedversioncompactMapcanmiscompareevenwithHTTP200.
3. Throwing manifest failure instead of deliberate fail open blocks launch on an outage.

**Coordinated edits, correct resulting behavior, and order:**

1. Validate the externally deployed share/store targets and encode path components safely; gate until verified from another/anonymous viewer.
2. Strict version parser and minimum/latest relationship must agree with published release; keep malformed/offline fail open and visible open Url failure.
3. Stage valid destination before enforcing force Update; test Muses 3 App launch ordering.

**Verification required:**

1. Real share URL/AASA/browser behavior requires deployment check; numeric/malformed version fixtures; missing store URL, offline, startup below the minimum and an unopenable URL.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="g008"></a>
### G008 — Audit helper actor metadata must follow an actual committed business action

**Origin blocks:**

- [server/Sources/MusesServer/Modules/Settings/Services/SettingsService.swift:4–25](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Settings/Services/SettingsService.swift#L4-L25)
- [server/Sources/MusesServer/Modules/Moderation/Services/ModerationService.swift:4–32](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Moderation/Services/ModerationService.swift#L4-L32)
- [server/Sources/MusesServer/Modules/Commerce/Purchases/Services/PurchaseService.swift:4–31](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Commerce/Purchases/Services/PurchaseService.swift#L4-L31)

**Current named contracts:** `AuditDescriptor`; `recordAction`; `recordPrivacySettingsChange`; `actorUserID`; `actorType`; `result`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [server/Sources/MusesServer/Bootstrap/registerServices.swift:4–28](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Bootstrap/registerServices.swift#L4-L28) | Audit writer application binding uses app.db; transactionboundaryisA014. |
| [server/Sources/MusesServer/Modules/Moderation/Services/ModerationService.swift:21–28](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Moderation/Services/ModerationService.swift#L21-L28) | nil actor currently becomes staff; missing identity must not grant trusted actor kind. |

**If changed alone:**

1. Renaming the helper will not create a business operation; claiming success before mutation produces false audit facts.
2. Changing actor kind without reporting compatibility can change aggregations; retaining nil=staff can misattribute future anonymous actions.

**Coordinated edits, correct resulting behavior, and order:**

1. Mark helper status in the activation map and derive actor kind from trusted context when the real mutation connects.
2. Use explicit actor classification and committed outcome; preserve historical audit interpretation rather than rewriting old facts.

**Verification required:**

1. Future failed/a rolled-back action is never audited as success; missing identity not staff; trusted staff action and user action remain distinguishable.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="category-12"></a>
## Category 12 — Authorization, tooling and completion evidence

<a id="g009"></a>
### G009 — Telemetry operations authorization changes server registration, RBAC seeds and all28 route tests

**Origin blocks:**

- [server/Sources/MusesServer/Bootstrap/routes.swift:15–19](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Bootstrap/routes.swift#L15-L19)
- [server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryController.swift:93–152](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryController.swift#L93-L152)
- [server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryOperationsRouteSupport.swift:79–104](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryOperationsRouteSupport.swift#L79-L104)
- [server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryOperationsRouteSupport.swift:121–270](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryOperationsRouteSupport.swift#L121-L270)

**Current named contracts:** `telemetry.grouped`; `AuthGuardMiddleware`; `PermissionMiddleware`; `acknowledgedBy`; `changedBy`; `resolvedBy`; `limit`; `windowHours`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [server/Sources/MusesServer/Middleware/JWTMiddleware.swift:145–178](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Middleware/JWTMiddleware.swift#L145-L178) | Optional Jwt pass-through is not authorization; S012 validates the hydrated actor. |
| [server/Sources/MusesServer/Modules/Security/Middleware/PermissionMiddleware.swift:1–53](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Security/Middleware/PermissionMiddleware.swift#L1-L53) | Reuse actual enforce RBAC mode; must have matching permission seed/assignment. |
| [server/Tests/MusesServerTests/TelemetryOperationsRouteTests.swift:1–923](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Tests/MusesServerTests/TelemetryOperationsRouteTests.swift#L1-L923) | Current direct controller fixture and anonymous success assertions must change with new guard. |
| [server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryController.swift:148–152](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryController.swift#L148-L152) | Public ingestion must remain usable by Http telemetry/Crash deliverers without bearer. |
| [server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryController.swift:119–119](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryController.swift#L119-L119) | Public catalog verifier must remain reachable before auth. |
| [server/Sources/MusesServer/Modules/Security/Migrations/CreateRBACModels.swift:35–55](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Security/Migrations/CreateRBACModels.swift#L35-L55) | Current seed creates system.admin, incident.manage, deployment.manage and compliance.view; proposed telemetry read/mutate permissions do not already exist. |

**If changed alone:**

1. Guarding the entire controller breaks anonymous launch diagnostics/catalog; guard reads but not POST leaves mutations unprotected.
2. Adding permission key without seeded permission/role assignment locks out legitimate operators.
3. Trusting legacy body operator names after auth still allows forged audit identity; removing required field without compatibility breaks operator clients.
4. Unbounded window/limit can overflow or sustain heavy queries despite authentication.

**Coordinated edits, correct resulting behavior, and order:**

1. Split intentionally public catalog/ingestion from all 22 GET and 6 POST operations listed in document 1; apply read/mutation permissions in existing RBAC authority.
2. Inventory actual permission seeds and operators before enforcement; derive the operator from the validated actor and accept old name fields only as ignored compatibility input if needed.
3. Bound query default/ceilings safely and update anonymous/authenticated/read-only/mutating fixtures with production composition.
4. PermissionMiddleware.EnforcementMode.current() reads global RBAC_ENFORCEMENT_MODE and .audit permits missing permissions. It does not expose an existing per-instance enforce parameter. Add an explicit safe route enforcement policy or require and verify production enforce configuration; merely attaching the current middleware does not guarantee authorization in audit mode. Do not silently map account type to system.admin.

**Verification required:**

1. Each 28 routes anonymous 401, unprivileged 403, read role GET only, mutator POST; forged names ignored, limits bounded; all public ingestion/catalog still work.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="g010"></a>
### G010 — Actual route inventory and middleware failure shapes must replace name-based inference

**Origin blocks:**

- [server/Sources/MusesServer/Bootstrap/routes.swift:4–27](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Bootstrap/routes.swift#L4-L27)
- [server/Sources/MusesServer/Modules/Auth/Controllers/AuthController.swift:19–44](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Controllers/AuthController.swift#L19-L44)
- [server/Sources/MusesServer/Modules/Operations/Routes/operationsRoutes.swift:3–8](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Operations/Routes/operationsRoutes.swift#L3-L8)
- [server/Sources/MusesServer/Modules/Compliance/Routes/complianceRoutes.swift:3–5](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Compliance/Routes/complianceRoutes.swift#L3-L5)
- [server/Sources/MusesServer/Modules/Profiles/Routes/profileRoutes.swift:3–6](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Profiles/Routes/profileRoutes.swift#L3-L6)
- [server/Sources/MusesServer/Bootstrap/configure.swift:25–43](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Bootstrap/configure.swift#L25-L43)
- [server/Sources/MusesServer/Modules/Health/Controllers/HealthController.swift:5–7](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Health/Controllers/HealthController.swift#L5-L7)

**Current named contracts:** `app.routes`; `registerPublicRoutes`; `registerAuthenticatedRoutes`; `publicAuth`; `protectedAuth`; `RequestIDMiddleware`; `ErrorMiddleware`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Domain/Contracts/BackendSchemaSpec.swift:17–43](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Domain/Contracts/BackendSchemaSpec.swift#L17-L43) | Minimum onboarding requirements differ from full active surface. |
| [tools/phase_a/check_auth_endpoint_parity.py:24–89](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/phase_a/check_auth_endpoint_parity.py#L24-L89) | auth.post regex misses aliases; set-the equality assumption can misclassify new protected endpoints. |
| [tools/phase_a/check_route_group_parity.py:26–67](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/phase_a/check_route_group_parity.py#L26-L67) | Direct register regex misses helpers and actual Url prefix. |
| [tools/phase_a/check_contract_authority.py:1–45](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/phase_a/check_contract_authority.py#L1-L45) | Presence check is not runtime evidence. |
| [server/Sources/MusesServer/Modules/Health/Controllers/HealthController.swift:15–35](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Health/Controllers/HealthController.swift#L15-L35) | Public readiness currently query counts/leaks raw Db reason; minimal readiness contract needs new fixtures. |

**If changed alone:**

1. Changing text parser alone still does not verify auth middleware or encoded DTO; expanding required Auth Endpoints as exhaustive can break minimum set meaning.
2. Moving middleware based on comment order without Vapor wrap test can lose CORS/correlation/rate/error behavior.
3. Removing readiness count fields without a consumer inventory can break monitoring that assumes them.

**Coordinated edits, correct resulting behavior, and order:**

1. Export/assert actual runtime method/path/auth requirements including helper mounted profiles/incidents/deployments/compliance and media environment policy.
2. Keep minimum requirements separate from full inventory; test actual DTO/status/headers in the composed chain.
3. Version/redact the readiness response and confirm operator monitoring requirements; server logs detailed failure.

**Verification required:**

1. Alias/helper registration recognized; anonymous protected denied; rate/auth errors carry safe JSON/correlation/CORS; DB outage safe 503; public health stays reachable.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="g011"></a>
### G011 — Moved-document paths are executable configuration across tools, outputs and CI

**Origin blocks:**

- [tools/phase_a/phase_a_policy.py:43–82](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/phase_a/phase_a_policy.py#L43-L82)
- [tools/observability/render_phase_closure_report.py:18–18](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/observability/render_phase_closure_report.py#L18-L18)

**Current named contracts:** `required docs`; `progress ledger`; `DEFAULT_OUTPUT`; `docs/telemetry/telemetry-phase-closure-report.md`; `preflight`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [tools/phase_a/phase_a_policy.py:43–82](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/phase_a/phase_a_policy.py#L43-L82) | Canonical required-document path list. |
| [tools/phase_a/phase_a_status_dashboard.py:19–19](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/phase_a/phase_a_status_dashboard.py#L19-L19) | Ledger path and status reader. |
| [tools/phase_a/phase_a_status_dashboard.py:43–46](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/phase_a/phase_a_status_dashboard.py#L43-L46) | Ledger path and status reader. |
| [tools/phase_a/generate_convergence_report.py:20–22](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/phase_a/generate_convergence_report.py#L20-L22) | Report source paths. |
| [tools/phase_a/run_phase_a_session.py:26–28](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/phase_a/run_phase_a_session.py#L26-L28) | Policy ordered runner and generated next steps. |
| [tools/phase_a/run_phase_a_session.py:55–94](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/phase_a/run_phase_a_session.py#L55-L94) | Policy ordered runner and generated next steps. |
| [tools/phase_a/check_auth_checklist_integrity.py:395–400](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/phase_a/check_auth_checklist_integrity.py#L395-L400) | Default check list Cli path. |
| [tools/observability/phase_closure_contract.py:9–9](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/observability/phase_closure_contract.py#L9-L9) | Audit document default. |
| [tools/observability/check_phase_manifest_reconciliation.py:41–41](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/observability/check_phase_manifest_reconciliation.py#L41-L41) | Audit path used by reconciliation. |
| [tools/observability/check_phase_evidence_expectations.py:28–28](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/observability/check_phase_evidence_expectations.py#L28-L28) | Expectation parser input/default CLI. |
| [tools/observability/check_phase_evidence_expectations.py:91–91](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/observability/check_phase_evidence_expectations.py#L91-L91) | Expectation parser input/default CLI. |
| [tools/observability/check_phase_evidence_expectations.py:125–125](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/observability/check_phase_evidence_expectations.py#L125-L125) | Expectation parser input/default CLI. |
| [tools/observability/render_phase_closure_report.py:18–18](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/observability/render_phase_closure_report.py#L18-L18) | Generated report output default. |
| [tools/observability/phase_closure_rules.py:73–73](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/observability/phase_closure_rules.py#L73-L73) | Source path in rule contract. |
| [.github/workflows/ci.yml:73–76](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/.github/workflows/ci.yml#L73-L76) | Renderer command and git diff must target same actual report. |
| [tools/phase_a/README.md:27–28](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/phase_a/README.md#L27-L28) | Documented CLI invocations must agree. |
| [tools/phase_a/README.md:60–60](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/phase_a/README.md#L60-L60) | Documented CLI invocations must agree. |
| [tools/phase_a/README.md:153–153](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/phase_a/README.md#L153-L153) | Documented CLI invocations must agree. |
| [tools/phase_a/README.md:218–218](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/phase_a/README.md#L218-L218) | Documented CLI invocations must agree. |
| [docs/architecture/structural-architecture-roadmap.md:136–141](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/docs/architecture/structural-architecture-roadmap.md#L136-L141) | Ledger/stopline references must not regenerate obsolete work. |
| [docs/architecture/structural-architecture-roadmap.md:184–189](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/docs/architecture/structural-architecture-roadmap.md#L184-L189) | Ledger/stopline references must not regenerate obsolete work. |
| [tools/observability/tests/test_phase_closure_tools.py:15–15](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/observability/tests/test_phase_closure_tools.py#L15-L15) | Update the fixture only if it models a real path. |
| [tools/observability/tests/test_phase_closure_assessment.py:15–15](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/observability/tests/test_phase_closure_assessment.py#L15-L15) | Likewise; synthetic path independent fixture does not need cosmetic rename. |

**If changed alone:**

1. Fixing only the workflow writes the report at the new path while the tool reads the old document and fails; fixing only renderer default does not change explicit Cli output argument.
2. Creating a fake historical ledger to satisfy the check fabricates evidence; retiring a required file without updating the parser contract can misread the current ledger format.

**Coordinated edits, correct resulting behavior, and order:**

1. Select existing current ledger and compatible parser contract; map moved docs and retire missing historical requirements deliberately.
2. Update all listed defaults, explicit commands, rules, generated instructions, fixtures and diff paths as one coherent tooling change.
3. Preserve actual history and distinguish synthetic test paths from repository expectations.

**Verification required:**

1. Run preflight, dashboard, runner, renderer and diff in CIcwd; no obsolete files generated; missing real input fails clearly; existing tool tests after correction.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="g012"></a>
### G012 — Migration parity must track real declarations without silently activating scaffolds

**Origin blocks:**

- [tools/phase_a/check_migration_parity.py:52–60](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/phase_a/check_migration_parity.py#L52-L60)
- [tools/phase_a/check_migration_parity.py:80–85](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/phase_a/check_migration_parity.py#L80-L85)
- [tools/phase_a/migration_policy_allowlist.txt:15–17](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/phase_a/migration_policy_allowlist.txt#L15-L17)
- [server/Sources/MusesServer/Bootstrap/configure.swift:93–127](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Bootstrap/configure.swift#L93-L127)

**Current named contracts:** `Migration`; `AsyncMigration`; `CreateProfile`; `CreateProfileTabPreference`; `CreateProfileLink`; `allowlist`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [server/Sources/MusesServer/Modules/Auth/Migrations/CreateRefreshTokenFamily.swift:7–18](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Auth/Migrations/CreateRefreshTokenFamily.swift#L7-L18) | Forward stable binding/lookup changes must register once; historical file is not rewritten. |
| [.github/workflows/phase-a-guardrails.yml:1–54](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/.github/workflows/phase-a-guardrails.yml#L1-L54) | Existing runner consumes parity; failure meaning must remain honest. |
| [tools/phase_a/run_phase_a_session.py:26–94](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/tools/phase_a/run_phase_a_session.py#L26-L94) | Policy runner invokes check and reports result. |

**If changed alone:**

1. Ignoring all unregistered stems just to pass also hides real unregistered migration; registering inert future tables activates unsupported features.
2. Removing allow list name without checking active/deferred overlap can change report meaning unexpectedly.

**Coordinated edits, correct resulting behavior, and order:**

1. Count concrete Migration declarations and registered instances; classify inert non implementations without making them a new cleanup project.
2. Remove stale Create Profile Link and resolve active/deferred overlap; ensure additive S/A/M migrations are applied in order before dependent code.

**Verification required:**

1. Real unregistered migration fails, registered once passes, inert files classified, stale and double classification is caught; upgrade from the actual baseline schema.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="g013"></a>
### G013 — Xcode test target and actor isolation constrain every Swift signature extraction

**Origin blocks:**

- [ios-app/Muses3.xcodeproj/project.pbxproj:191–199](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3.xcodeproj/project.pbxproj#L191-L199)
- [ios-app/Muses3.xcodeproj/project.pbxproj:232–255](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3.xcodeproj/project.pbxproj#L232-L255)
- [ios-app/Muses3.xcodeproj/project.pbxproj:287–289](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3.xcodeproj/project.pbxproj#L287-L289)
- [ios-app/Muses3.xcodeproj/project.pbxproj:435–465](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3.xcodeproj/project.pbxproj#L435-L465)
- [ios-app/Muses3.xcodeproj/project.pbxproj:469–499](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3.xcodeproj/project.pbxproj#L469-L499)
- [ios-app/Muses3/Tests/Unit/TelemetryDeliveryConfigurationTests.swift:1–38](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Tests/Unit/TelemetryDeliveryConfigurationTests.swift#L1-L38)

**Current named contracts:** `PBXNativeTarget`; `PBXFileSystemSynchronizedRootGroup`; `Muses3`; `@testable import Muses3`; `SWIFT_DEFAULT_ACTOR_ISOLATION=MainActor`; `SWIFT_VERSION=5.0`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3Tests/PlatformCore/LoggingTracking/AnalyticsEngineTests.swift:1–40](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3Tests/PlatformCore/LoggingTracking/AnalyticsEngineTests.swift#L1-L40) | Existing tests need actual Xctest target membership/host. |
| [ios-app/Muses3Tests/PlatformCore/LoggingTracking/TelemetryCatalogParityTests.swift:1–35](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3Tests/PlatformCore/LoggingTracking/TelemetryCatalogParityTests.swift#L1-L35) | Existing parity tests same wiring. |
| [.github/workflows/ci.yml:5–8](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/.github/workflows/ci.yml#L5-L8) | Add Mac build/tests and correct default branch trigger. |
| [.github/workflows/ci.yml:78–98](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/.github/workflows/ci.yml#L78-L98) | Add Mac build/tests and correct default branch trigger. |
| [.github/workflows/phase-a-guardrails.yml:5–26](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/.github/workflows/phase-a-guardrails.yml#L5-L26) | Path filters/default branch need current paths. |
| [ios-app/Muses3/Infrastructure/Networking/VaporAPIClient.swift:21–37](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/VaporAPIClient.swift#L21-L37) | @Sendable callback/actor gate capture must stay isolation-correct. |
| [ios-app/Muses3/Infrastructure/Networking/VaporAPIClient.swift:60–71](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/VaporAPIClient.swift#L60-L71) | @Sendable callback/actor gate capture must stay isolation-correct. |
| [ios-app/Muses3/Infrastructure/Storage/LocalDatabaseEngine.swift:7–49](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Storage/LocalDatabaseEngine.swift#L7-L49) | Actor mutation closure must not inherit UI isolation or await external I/O. |

**If changed alone:**

1. There is no existing iOS XCTest target: adding xcodebuild test alone cannot execute sources.
2. Synchronized app group may compile test-only file into the app unless membership is excluded.
3. Extracting new helper/DTO without nonisolated/Sendable decisions can inherit MainActor and fail across actor or serialization sites.
4. Wrong SDK/simulator destination for iOS 26/project format fails before behavior checks.

**Coordinated edits, correct resulting behavior, and order:**

1. Create actual test target, host/dependency, membership and tracked shared scheme; verify xcodebuild list on matching Mac SDK.
2. Keep UI state MainActor and design transport/DTO/storage Sendable boundaries explicitly; compile under actual project settings without blanket unchecked Sendable.
3. Add CI commands/result bundles with actual scheme/destination and current Main/11-13-26 coverage; Postgres cases remain separate from SQLite.

**Verification required:**

1. Application build excludes test code; discovered tests run; Swift actor/capture compile checks; PR/default push trigger; Mac SDK compatibility and Postgres server fixtures.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="g014"></a>
### G014 — Ownership documents must describe real single-target dependencies and actual data access

**Origin blocks:**

- [docs/architecture/module-dependency-graph.md:6–37](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/docs/architecture/module-dependency-graph.md#L6-L37)
- [docs/architecture/module-dependency-graph.md:43–70](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/docs/architecture/module-dependency-graph.md#L43-L70)
- [profile_system_build_plan.md:359–377](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/profile_system_build_plan.md#L359-L377)
- [profile_system_build_plan.md:438–457](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/profile_system_build_plan.md#L438-L457)
- [profile_system_build_plan.md:780–1217](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/profile_system_build_plan.md#L780-L1217)
- [profile_system_build_plan.md:1297–1307](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/profile_system_build_plan.md#L1297-L1307)
- [profile_system_build_plan.md:1362–1414](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/profile_system_build_plan.md#L1362-L1414)
- [profile_system_build_plan.md:1504–1512](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/profile_system_build_plan.md#L1504-L1512)
- [ios-app/Muses3/Domain/Base/BaseInteractor.swift:3–10](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Domain/Base/BaseInteractor.swift#L3-L10)

**Current named contracts:** `Auth↔Profiles`; `BaseInteractor`; `BasePresenter`; `UserRepository`; `FluentUserRepository`; `D13`; `Phase10`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [server/Sources/MusesServer/Modules/SharedDomain/Repositories/UserRepository.swift:5–15](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/SharedDomain/Repositories/UserRepository.swift#L5-L15) | Unused generic port has limited identity record. |
| [server/Sources/MusesServer/Modules/SharedDomain/Repositories/FluentUserRepository.swift:4–35](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/SharedDomain/Repositories/FluentUserRepository.swift#L4-L35) | Actual implementation lives in Shared Domain not Auth; no current production consumer identified. |
| [server/Sources/MusesServer/Modules/Profiles/Services/ProfileOwnerService.swift:62–70](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Modules/Profiles/Services/ProfileOwnerService.swift#L62-L70) | Current real read uses Fluent User/metrics directly. |
| [docs/auth/AUTH_IMPLEMENTATION_CHECKLIST.md:5–11](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/docs/auth/AUTH_IMPLEMENTATION_CHECKLIST.md#L5-L11) | Historical finished versus active/next statements need explicit regression links. |
| [docs/auth/AUTH_IMPLEMENTATION_CHECKLIST.md:60–74](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/docs/auth/AUTH_IMPLEMENTATION_CHECKLIST.md#L60-L74) | Historical finished versus active/next statements need explicit regression links. |
| [docs/auth/AUTH_IMPLEMENTATION_CHECKLIST.md:87–92](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/docs/auth/AUTH_IMPLEMENTATION_CHECKLIST.md#L87-L92) | Historical finished versus active/next statements need explicit regression links. |
| [docs/ai/ai-feature-delivery-framework.md:165–176](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/docs/ai/ai-feature-delivery-framework.md#L165-L176) | Completion rules must accept actual behavior failures and tests. |
| [docs/plans/profile_system_build_plan_detailed.txt:185–321](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/docs/plans/profile_system_build_plan_detailed.txt#L185-L321) | Superseded Profile layout aliases. |
| [docs/plans/profile_system_build_plan_detailed.txt:515–567](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/docs/plans/profile_system_build_plan_detailed.txt#L515-L567) | Superseded Profile layout aliases. |
| [docs/plans/profile_system_build_plan_detailed_v2.txt:185–321](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/docs/plans/profile_system_build_plan_detailed_v2.txt#L185-L321) | Same historical namespace conflict. |
| [docs/plans/profile_system_build_plan_detailed_v2.txt:515–567](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/docs/plans/profile_system_build_plan_detailed_v2.txt#L515-L567) | Same historical namespace conflict. |
| [server/Sources/MusesServer/Core/Security/RedisRuntimeClient.swift:1–1054](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Core/Security/RedisRuntimeClient.swift#L1-L1054) | Size alone is not an edit requirement; there is no impact change unless a real responsibility is extracted. |

**If changed alone:**

1. Mandating an unused repository forces a new abstraction without needed fields and can move Fluent dependencies into wrong layer.
2. Mandatory Base Interactor inheritance can alter initializer/superclass contracts without any behavior gain; it does not fix actual policy.
3. Treating acceptance checkmarks as shipped evidence conceals inactive paths; renaming Profile/Profiles en masse breaks project documentation/check paths.

**Coordinated edits, correct resulting behavior, and order:**

1. Replace contradictory graph with allowed compile/runtime/read/migration/report dependencies; single-target folders are not enforced modules.
2. Keep pragmatic direct reads documented and introduce narrow ports when actual coupling requires them; correct empty base comment rather than unnecessary inheritance change.
3. Maintain one execution ledger with preserved history, explicit regression follow ups and per phase tests; mark historical plans superseded and add aliases.

**Verification required:**

1. Trace actual UI->API->route/auth->service->persistence for one slice; documentation links resolve; no extra import cycle or framework is introduced; checkmarks link to executed evidence.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.


<a id="g015"></a>
### G015 — NetworkEnvironment fallback changes every API, telemetry and signed-local URL consumer

**Origin blocks:**

- [ios-app/Muses3/Infrastructure/Networking/Core/NetworkEnvironment.swift:3–20](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/Core/NetworkEnvironment.swift#L3-L20)

**Current named contracts:** `NetworkEnvironment.currentBaseURL`; `MUSES_API_BASE_URL`; `defaultDevelopmentBaseURL`; `URL.scheme`; `URL.host`.

**Dependency chain:**

| Current source block | How the change reaches this consumer |
|---|---|
| [ios-app/Muses3/Infrastructure/Networking/VaporAPIClient.swift:60–80](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Infrastructure/Networking/VaporAPIClient.swift#L60-L80) | Main app APIcapturesbase Url at construction. |
| [ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift:22–32](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift#L22-L32) | Refresh captures its own base URL; must match main API. |
| [ios-app/Muses3/Application/Lifecycle/AppVersionGateService.swift:14–19](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/Application/Lifecycle/AppVersionGateService.swift#L14-L19) | Version gate captures its own base Url before bootstrap. |
| [ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/HTTPTelemetryBatchDeliverer.swift:9–20](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/HTTPTelemetryBatchDeliverer.swift#L9-L20) | Telemetry delivery default uses Network Environment. |
| [ios-app/Muses3/PlatformCore/LoggingTracking/TelemetryCatalogVerifying.swift:18–26](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/LoggingTracking/TelemetryCatalogVerifying.swift#L18-L26) | Catalog default uses Network Environment. |
| [ios-app/Muses3/PlatformCore/Errors/CrashReportDelivering.swift:13–24](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/ios-app/Muses3/PlatformCore/Errors/CrashReportDelivering.swift#L13-L24) | Crash delivery same configuration dependency. |
| [server/Sources/MusesServer/Core/Config/AppConfig+Storage.swift:64–71](https://github.com/KojoIdun/Muses3/blob/4a569604a60fb397b98628df491a559f1354fd07/server/Sources/MusesServer/Core/Config/AppConfig%2BStorage.swift#L64-L71) | Server local Base Url is independent and must be reachable from device when presigned local Urls returned. |

**If changed alone:**

1. Changing default LAN to localhost fixes the simulator but breaks a physical device unless an explicit reachable host is configured.
2. Moving only main Api to a new host leaves refresh/version/telemetry captured at the old root; the app appears partly working and loses sessions/diagnostics.
3. Environment Url validation that simply accepts any scheme can create unsupported Urlsession requests; release Http exception policy needs review.

**Coordinated edits, correct resulting behavior, and order:**

1. Define explicit build/deployment configuration and validated http/https policy with dev exception; keep all root consumers consistent and test constructor defaults.
2. Correct comment promising local host while actual fallback is LAN; configuredeviceaccessibleSTORAGE_LOCAL_BASE_URLseparately.
3. Do not hard code a production host or secret in the plan; verify actual deployment values before cutover.

**Verification required:**

1. Simulator, physicaldevice, release config, invalid schemes; main API+refresh+version+telemetry+crash agree; local signed upload Url reachable from test device.

**Evidence qualification:** Current source relationships inspected; proposed compile/runtime consequences are predictions, not executed regression results.

<a id="coverage-appendix"></a>
## Coverage appendix — prior response source blocks

This appendix maps every extracted source-bearing block mention in Part A of the preserved response to its detailed impact chains. It contains **345 mention rows representing 541 referenced source intervals**, including repeated mentions and multiple matching server/client DTO paths; these are not 541 distinct defects. The same shared change intentionally maps to multiple consumers and can appear more than once. Full, unambiguous producer/consumer paths and current names are in the linked impact records.

“Same file” shorthand is retained as it appeared in the original response and resolved through its surrounding source context. Some historical ranges extend past a file's final line; the companion record uses the checked exact current range. A mapping establishes that the block has been considered, not that a future implementation has already passed runtime tests.

| Preserved-response location | Original source reference(s) | Dependency / breakage chains |
|---|---|---|
| [Part A line 24](Muses-Architecture-Implementation-Plan.md#L40) · category 1 | `I/Infrastructure/Networking/Auth/VaporAPIClient+PrivatePipeline.swift:9–42` | [T001](#t001), [T002](#t002), [T003](#t003) |
| [Part A line 25](Muses-Architecture-Implementation-Plan.md#L41) · category 1 | `same file 44–74` | [S005](#s005), [T001](#t001), [T002](#t002) |
| [Part A line 26](Muses-Architecture-Implementation-Plan.md#L42) · category 1 | `same file 76–83` | [T001](#t001) |
| [Part A line 27](Muses-Architecture-Implementation-Plan.md#L43) · category 1 | `same file 88–145` | [S001](#s001), [T002](#t002), [T003](#t003) |
| [Part A line 28](Muses-Architecture-Implementation-Plan.md#L44) · category 1 | `same file 19–27, 93–145, 243–275` | [S001](#s001), [T001](#t001), [T002](#t002), [T003](#t003) |
| [Part A line 29](Muses-Architecture-Implementation-Plan.md#L45) · category 1 | `I/Infrastructure/Networking/Core/AuthenticatedAPIClient.swift:14–48` | [T001](#t001) |
| [Part A line 30](Muses-Architecture-Implementation-Plan.md#L46) · category 1 | `I/Infrastructure/Networking/VaporAPIClient+Profile.swift:23–145` | [G002](#g002), [S001](#s001), [S005](#s005), [T001](#t001), [T003](#t003) |
| [Part A line 31](Muses-Architecture-Implementation-Plan.md#L47) · category 1 | `same file 9–14, 150–164` | [T001](#t001) |
| [Part A line 32](Muses-Architecture-Implementation-Plan.md#L48) · category 1 | `I/Infrastructure/Networking/VaporAPIClient.swift:21–37, 46–47, 60–71, 83–87` | [G013](#g013), [G015](#g015), [S001](#s001), [S008](#s008), [T001](#t001), [T003](#t003) |
| [Part A line 48](Muses-Architecture-Implementation-Plan.md#L64) · category 1 | `VaporAPIClient+Profile.swift:88–112` | [G002](#g002), [S001](#s001), [T001](#t001), [T003](#t003) |
| [Part A line 62](Muses-Architecture-Implementation-Plan.md#L78) · category 1 | `Auth/VaporAPIClient+DeviceToken.swift:6–12` | [T002](#t002), [T005](#t005) |
| [Part A line 63](Muses-Architecture-Implementation-Plan.md#L79) · category 1 | `Auth/VaporAPIClient+Login.swift:46–53` | [T002](#t002) |
| [Part A line 64](Muses-Architecture-Implementation-Plan.md#L80) · category 1 | `Auth/VaporAPIClient+SignupStart.swift:67–74` | [T002](#t002) |
| [Part A line 65](Muses-Architecture-Implementation-Plan.md#L81) · category 1 | `Auth/VaporAPIClient+SignupUsername.swift:41–48` | [A003](#a003), [T002](#t002) |
| [Part A line 66](Muses-Architecture-Implementation-Plan.md#L82) · category 1 | `Auth/VaporAPIClient+SignupPassword.swift:40–47` | [T002](#t002) |
| [Part A line 67](Muses-Architecture-Implementation-Plan.md#L83) · category 1 | `Auth/VaporAPIClient+SignupDisplayName.swift:36–43` | [T002](#t002) |
| [Part A line 68](Muses-Architecture-Implementation-Plan.md#L84) · category 1 | `Auth/VaporAPIClient+SignupLocation.swift:19–26` | [T002](#t002) |
| [Part A line 69](Muses-Architecture-Implementation-Plan.md#L85) · category 1 | `Auth/VaporAPIClient+SignupRole.swift:21–28` | [T002](#t002) |
| [Part A line 70](Muses-Architecture-Implementation-Plan.md#L86) · category 1 | `Auth/VaporAPIClient+SignupInterests.swift:16–23` | [T002](#t002) |
| [Part A line 71](Muses-Architecture-Implementation-Plan.md#L87) · category 1 | `Auth/VaporAPIClient+SignupProfilePhoto.swift:15–22` | [M005](#m005), [M011](#m011), [T002](#t002) |
| [Part A line 72](Muses-Architecture-Implementation-Plan.md#L88) · category 1 | `Auth/VaporAPIClient+SignupGuidelines.swift:18–25` | [T002](#t002) |
| [Part A line 73](Muses-Architecture-Implementation-Plan.md#L89) · category 1 | `Auth/VaporAPIClient+SignupVerification.swift:47–54, 72–79, 86–93` | [A002](#a002), [T002](#t002) |
| [Part A line 74](Muses-Architecture-Implementation-Plan.md#L90) · category 1 | `Auth/VaporAPIClient+Verification.swift:48–55, 74–81` | [T002](#t002) |
| [Part A line 75](Muses-Architecture-Implementation-Plan.md#L91) · category 1 | `Media/VaporAPIClient+Media.swift:45–52` | [A002](#a002), [M003](#m003), [T002](#t002) |
| [Part A line 83](Muses-Architecture-Implementation-Plan.md#L99) · category 1 | `I/Application/Lifecycle/TokenRefreshService.swift:8–10, 22–32, 82–119` | [A014](#a014), [G015](#g015), [S001](#s001), [S002](#s002), [S004](#s004), [S005](#s005), [S006](#s006), [S008](#s008), [T004](#t004) |
| [Part A line 84](Muses-Architecture-Implementation-Plan.md#L100) · category 1 | `I/Infrastructure/Networking/Auth/VaporAPIClient+Logout.swift:17–44` | [S014](#s014), [S015](#s015), [T004](#t004) |
| [Part A line 85](Muses-Architecture-Implementation-Plan.md#L101) · category 1 | `I/Infrastructure/Networking/Media/MediaUploadService.swift:69–97, 104–119` | [M007](#m007), [M011](#m011), [M013](#m013), [T004](#t004) |
| [Part A line 86](Muses-Architecture-Implementation-Plan.md#L102) · category 1 | `I/Application/Lifecycle/AppVersionGateService.swift:22–58` | [G007](#g007), [T004](#t004) |
| [Part A line 87](Muses-Architecture-Implementation-Plan.md#L103) · category 1 | `I/PlatformCore/LoggingTracking/TelemetryCatalogVerifying.swift:29–52` | [T004](#t004) |
| [Part A line 88](Muses-Architecture-Implementation-Plan.md#L104) · category 1 | `I/PlatformCore/LoggingTracking/Analytics/HTTPTelemetryBatchDeliverer.swift:23–51` | [T004](#t004), [T006](#t006) |
| [Part A line 89](Muses-Architecture-Implementation-Plan.md#L105) · category 1 | `I/PlatformCore/Errors/CrashReportDelivering.swift:27–50` | [T004](#t004), [T006](#t006) |
| [Part A line 93](Muses-Architecture-Implementation-Plan.md#L109) · category 1 | `I/Application/Lifecycle/PushNotificationService.swift:34–46, 50–55` | [T005](#t005) |
| [Part A line 95](Muses-Architecture-Implementation-Plan.md#L111) · category 1 | `HTTPTelemetryBatchDeliverer.swift:39–50` | [T004](#t004), [T006](#t006) |
| [Part A line 96](Muses-Architecture-Implementation-Plan.md#L112) · category 1 | `AnalyticsEngine.swift:85–109` | [G004](#g004), [P010](#p010), [T006](#t006) |
| [Part A line 97](Muses-Architecture-Implementation-Plan.md#L113) · category 1 | `CrashReportDelivering.swift:41–50, 58–60` | [T004](#t004), [T006](#t006) |
| [Part A line 98](Muses-Architecture-Implementation-Plan.md#L114) · category 1 | `I/PlatformCore/Errors/AppError.swift:169–188` | [P010](#p010), [T006](#t006) |
| [Part A line 132](Muses-Architecture-Implementation-Plan.md#L148) · category 2 | `S/Core/Errors/ErrorMapper.swift:33–40, 69–79, 91–101` | [T007](#t007) |
| [Part A line 133](Muses-Architecture-Implementation-Plan.md#L149) · category 2 | `S/Core/Errors/AppError.swift:4–13, 38–53, 82–92, 112–137, 240–274` | [T007](#t007), [T010](#t010) |
| [Part A line 134](Muses-Architecture-Implementation-Plan.md#L150) · category 2 | `S/Middleware/ErrorMiddleware.swift:64–73` | [T007](#t007) |
| [Part A line 135](Muses-Architecture-Implementation-Plan.md#L151) · category 2 | `S/Core/Security/RateLimitResponseComposer.swift:12–20, 44–69, 151–167` | [T007](#t007), [T009](#t009) |
| [Part A line 136](Muses-Architecture-Implementation-Plan.md#L152) · category 2 | `S/Middleware/AuthRateLimitMiddleware.swift:277–293` | [T007](#t007) |
| [Part A line 137](Muses-Architecture-Implementation-Plan.md#L153) · category 2 | `S/Middleware/GlobalRateLimitMiddleware.swift:172–195` | [T007](#t007) |
| [Part A line 138](Muses-Architecture-Implementation-Plan.md#L154) · category 2 | `S/Modules/Auth/Services/VerificationService.swift:75, 231, 322, 347–351, 451, 476` | [A001](#a001), [A004](#a004), [A009](#a009), [A014](#a014), [T009](#t009) |
| [Part A line 146](Muses-Architecture-Implementation-Plan.md#L162) · category 2 | `I/Infrastructure/Networking/Auth/VaporAPIClient+PrivatePipeline.swift:4–7, 149–236` | [T007](#t007) |
| [Part A line 147](Muses-Architecture-Implementation-Plan.md#L163) · category 2 | `I/Infrastructure/Networking/Core/APIClientError.swift:3–24` | [T007](#t007), [T008](#t008) |
| [Part A line 148](Muses-Architecture-Implementation-Plan.md#L164) · category 2 | `I/PlatformCore/Errors/AppError.swift:3–20, 24–42, 51–99` | [T008](#t008), [T010](#t010) |
| [Part A line 149](Muses-Architecture-Implementation-Plan.md#L165) · category 2 | `same file 154–164` | [T001](#t001) |
| [Part A line 168](Muses-Architecture-Implementation-Plan.md#L184) · category 2 | `I/Infrastructure/Networking/Core/APIErrorMapper.swift:15–32, 36–69` | [T008](#t008) |
| [Part A line 169](Muses-Architecture-Implementation-Plan.md#L185) · category 2 | `I/Features/Profiles/Core/ProfileOwnerError.swift:13–25, 29–39, 44–64` | [P002](#p002), [P004](#p004), [T008](#t008) |
| [Part A line 170](Muses-Architecture-Implementation-Plan.md#L186) · category 2 | `I/Features/Authentication/Login/LoginPresenter.swift:289–318` | [T008](#t008) |
| [Part A line 171](Muses-Architecture-Implementation-Plan.md#L187) · category 2 | `I/Features/Authentication/Shared/AuthInputPolicy.swift:94–167, 186–197` | [T008](#t008), [T009](#t009) |
| [Part A line 172](Muses-Architecture-Implementation-Plan.md#L188) · category 2 | `I/Features/Authentication/Signup/SignupPresenter/SignupPresenter.swift:569–606, 609–663` | [T008](#t008) |
| [Part A line 173](Muses-Architecture-Implementation-Plan.md#L189) · category 2 | `SignupUsernamePresenterLogic.swift:114–148, 153–185` | [A003](#a003), [A007](#a007), [T008](#t008) |
| [Part A line 174](Muses-Architecture-Implementation-Plan.md#L190) · category 2 | `SignupIdentifierPresenterLogic.swift:187–228` | [A008](#a008), [T008](#t008) |
| [Part A line 175](Muses-Architecture-Implementation-Plan.md#L191) · category 2 | `SignupPasswordPresenterLogic.swift:96–119` | [T008](#t008) |
| [Part A line 176](Muses-Architecture-Implementation-Plan.md#L192) · category 2 | `SignupVerificationPresenterLogic.swift:31–45` | [A004](#a004), [A008](#a008), [A014](#a014), [T008](#t008), [T009](#t009) |
| [Part A line 180](Muses-Architecture-Implementation-Plan.md#L196) · category 2 | `observability/catalog/telemetry-catalog.schema.json:151–181` | [T003](#t003), [T010](#t010) |
| [Part A line 181](Muses-Architecture-Implementation-Plan.md#L197) · category 2 | `S/Modules/SharedDomain/Errors/SharedErrorCodes.swift:3–28` | [T010](#t010) |
| [Part A line 185](Muses-Architecture-Implementation-Plan.md#L201) · category 2 | `LoginService.swift:369–409` | [A007](#a007), [S017](#s017) |
| [Part A line 201](Muses-Architecture-Implementation-Plan.md#L217) · category 3 | `I/Application/Lifecycle/TokenRefreshService.swift:17–20, 41–119` | [A014](#a014), [S001](#s001), [S002](#s002), [S005](#s005), [S006](#s006), [S008](#s008), [T004](#t004) |
| [Part A line 202](Muses-Architecture-Implementation-Plan.md#L218) · category 3 | `I/Application/Session/Protocols/SessionManaging.swift:65–132` | [S003](#s003), [S006](#s006) |
| [Part A line 203](Muses-Architecture-Implementation-Plan.md#L219) · category 3 | `I/Application/AppRoot/AppRootState.swift:100–117` | [P005](#p005), [S001](#s001), [S003](#s003), [S004](#s004), [S008](#s008), [S013](#s013), [T005](#t005) |
| [Part A line 204](Muses-Architecture-Implementation-Plan.md#L220) · category 3 | `I/Application/Session/Services/SessionBootstrapService.swift:36–52` | [S002](#s002), [S003](#s003), [S005](#s005) |
| [Part A line 205](Muses-Architecture-Implementation-Plan.md#L221) · category 3 | `same file 55–65` | [S001](#s001), [S002](#s002), [S003](#s003), [S005](#s005) |
| [Part A line 206](Muses-Architecture-Implementation-Plan.md#L222) · category 3 | `same file 68–92` | [S001](#s001), [S002](#s002), [S003](#s003), [S005](#s005), [S006](#s006), [S008](#s008), [S016](#s016) |
| [Part A line 207](Muses-Architecture-Implementation-Plan.md#L223) · category 3 | `same file 95–118` | [S002](#s002) |
| [Part A line 208](Muses-Architecture-Implementation-Plan.md#L224) · category 3 | `I/Application/Lifecycle/AppLifecycleManager.swift:37–48, 51–90` | [G007](#g007), [S001](#s001), [S002](#s002), [S003](#s003), [S014](#s014), [T005](#t005) |
| [Part A line 209](Muses-Architecture-Implementation-Plan.md#L225) · category 3 | `I/Application/Navigation/Services/AppCoordinator.swift:93–117` | [S003](#s003), [S007](#s007), [S009](#s009) |
| [Part A line 210](Muses-Architecture-Implementation-Plan.md#L226) · category 3 | `I/Application/Session/Services/SessionManager.swift:107–129, 229–275` | [S003](#s003), [S005](#s005), [S006](#s006), [S008](#s008), [S016](#s016) |
| [Part A line 211](Muses-Architecture-Implementation-Plan.md#L227) · category 3 | `I/Application/Lifecycle/TokenRefreshService.swift:122–144` | [S001](#s001), [S004](#s004) |
| [Part A line 212](Muses-Architecture-Implementation-Plan.md#L228) · category 3 | `I/Muses3App.swift:59–80, 93–108` | [S002](#s002), [S004](#s004), [S013](#s013), [S014](#s014) |
| [Part A line 245](Muses-Architecture-Implementation-Plan.md#L261) · category 4 | `I/Infrastructure/Networking/AuthTokenStore.swift:33–36, 55–97` | [S005](#s005) |
| [Part A line 246](Muses-Architecture-Implementation-Plan.md#L262) · category 4 | `same file 111–149` | [S005](#s005) |
| [Part A line 247](Muses-Architecture-Implementation-Plan.md#L263) · category 4 | `same file 155–177` | [S005](#s005) |
| [Part A line 248](Muses-Architecture-Implementation-Plan.md#L264) · category 4 | `same file 182–217` | [S005](#s005) |
| [Part A line 249](Muses-Architecture-Implementation-Plan.md#L265) · category 4 | `same file 220–266` | [S005](#s005), [S014](#s014) |
| [Part A line 250](Muses-Architecture-Implementation-Plan.md#L266) · category 4 | `I/Application/Session/Models/AuthSession.swift:12–25` | [S006](#s006) |
| [Part A line 251](Muses-Architecture-Implementation-Plan.md#L267) · category 4 | `I/Application/Session/Services/SessionManager.swift:103–198` | [S003](#s003), [S005](#s005), [S006](#s006), [S008](#s008), [S016](#s016) |
| [Part A line 252](Muses-Architecture-Implementation-Plan.md#L268) · category 4 | `same file 132–154, 205–275` | [P009](#p009), [S003](#s003), [S005](#s005), [S006](#s006), [S008](#s008), [S009](#s009), [S013](#s013), [S016](#s016) |
| [Part A line 263](Muses-Architecture-Implementation-Plan.md#L279) · category 4 | `SessionManager.swift:182–198` | [S006](#s006) |
| [Part A line 271](Muses-Architecture-Implementation-Plan.md#L287) · category 4 | `I/Features/Authentication/Login/LoginInteractor.swift:68–108, 116–127` | [S006](#s006), [S008](#s008), [S016](#s016) |
| [Part A line 272](Muses-Architecture-Implementation-Plan.md#L288) · category 4 | `I/Features/Authentication/EmailVerification/EmailVerificationInteractor.swift:65–123` | [S006](#s006), [S008](#s008), [S016](#s016) |
| [Part A line 273](Muses-Architecture-Implementation-Plan.md#L289) · category 4 | `I/Features/Authentication/PhoneVerification/PhoneVerificationInteractor.swift:100–158` | [S006](#s006), [S008](#s008), [S016](#s016) |
| [Part A line 274](Muses-Architecture-Implementation-Plan.md#L290) · category 4 | `I/Application/DependencyInjection/Assembly/Auth/SignupAssembly.swift:45–52` | [A012](#a012), [S006](#s006), [S007](#s007), [S008](#s008) |
| [Part A line 275](Muses-Architecture-Implementation-Plan.md#L291) · category 4 | `I/Features/Authentication/Signup/SignupPresenter/SignupPresenter.swift:97–98` | [S007](#s007) |
| [Part A line 276](Muses-Architecture-Implementation-Plan.md#L292) · category 4 | `SignupProfilePhotoAndGuidelinesPresenterLogic.swift:133–148` | [A008](#a008), [A012](#a012), [M012](#m012), [S007](#s007) |
| [Part A line 277](Muses-Architecture-Implementation-Plan.md#L293) · category 4 | `I/Application/Lifecycle/TokenRefreshService.swift:104–114` | [A014](#a014), [S001](#s001), [S002](#s002), [S005](#s005), [S006](#s006), [S008](#s008), [T004](#t004) |
| [Part A line 278](Muses-Architecture-Implementation-Plan.md#L294) · category 4 | `I/Application/Session/Services/SessionBootstrapService.swift:68–92, 109–123` | [S001](#s001), [S002](#s002), [S003](#s003), [S005](#s005), [S006](#s006), [S008](#s008), [S016](#s016) |
| [Part A line 282](Muses-Architecture-Implementation-Plan.md#L298) · category 4 | `I/Infrastructure/Networking/Auth/DTOs/AuthDTO.swift:36–69` | [S006](#s006) |
| [Part A line 283](Muses-Architecture-Implementation-Plan.md#L299) · category 4 | `RefreshSessionResponseDTO.swift:3–9` | [S002](#s002) |
| [Part A line 284](Muses-Architecture-Implementation-Plan.md#L300) · category 4 | `S/Modules/Auth/DTOs/LoginResponseDTO.swift:19–39, 63–84` | [S006](#s006) |
| [Part A line 285](Muses-Architecture-Implementation-Plan.md#L301) · category 4 | `S/Modules/Auth/DTOs/SessionManagementDTOs.swift:44–63` | [S002](#s002) |
| [Part A line 293](Muses-Architecture-Implementation-Plan.md#L309) · category 4 | `SessionManager.swift:38–39, 107–175, 205–226, 258–275` | [P009](#p009), [S003](#s003), [S005](#s005), [S006](#s006), [S008](#s008), [S009](#s009), [S013](#s013), [S016](#s016) |
| [Part A line 294](Muses-Architecture-Implementation-Plan.md#L310) · category 4 | `TokenRefreshService.swift:17–20, 48–70, 82–114, 122–144` | [A014](#a014), [S001](#s001), [S002](#s002), [S004](#s004), [S005](#s005), [S006](#s006), [S008](#s008), [T004](#t004) |
| [Part A line 296](Muses-Architecture-Implementation-Plan.md#L312) · category 4 | `AppRootState.swift:109–116` | [P005](#p005), [S001](#s001), [S003](#s003), [S004](#s004), [S008](#s008), [S013](#s013), [T005](#t005) |
| [Part A line 297](Muses-Architecture-Implementation-Plan.md#L313) · category 4 | `SessionBootstrapService.swift:36–92` | [S001](#s001), [S002](#s002), [S003](#s003), [S005](#s005), [S006](#s006), [S008](#s008), [S016](#s016) |
| [Part A line 324](Muses-Architecture-Implementation-Plan.md#L340) · category 5 | `S/Modules/Auth/Services/SessionSecurityService.swift:86–111` | [A012](#a012), [A013](#a013), [S010](#s010) |
| [Part A line 325](Muses-Architecture-Implementation-Plan.md#L341) · category 5 | `S/Modules/Auth/Models/RefreshTokenFamily.swift:14–21, 58–79` | [S010](#s010) |
| [Part A line 326](Muses-Architecture-Implementation-Plan.md#L342) · category 5 | `S/Modules/Auth/Migrations/CreateRefreshTokenFamily.swift:7–18` | [G012](#g012), [S010](#s010) |
| [Part A line 327](Muses-Architecture-Implementation-Plan.md#L343) · category 5 | `S/Modules/Auth/Services/RefreshTokenFamilyStore.swift:12–40` | [S010](#s010) |
| [Part A line 328](Muses-Architecture-Implementation-Plan.md#L344) · category 5 | `SessionSecurityService.swift:294–324, 553–604` | [A013](#a013), [S010](#s010) |
| [Part A line 329](Muses-Architecture-Implementation-Plan.md#L345) · category 5 | `same file 496–550` | [A009](#a009), [A013](#a013), [S010](#s010) |
| [Part A line 330](Muses-Architecture-Implementation-Plan.md#L346) · category 5 | `same file 327–361` | [S011](#s011) |
| [Part A line 331](Muses-Architecture-Implementation-Plan.md#L347) · category 5 | `same file 146–186, 204–249, 252–275` | [S011](#s011) |
| [Part A line 332](Muses-Architecture-Implementation-Plan.md#L348) · category 5 | `RefreshTokenFamilyStore.swift:139–158` | [A010](#a010), [S011](#s011) |
| [Part A line 333](Muses-Architecture-Implementation-Plan.md#L349) · category 5 | `S/Modules/Auth/Controllers/AuthController.swift:242–250, 260–310` | [S011](#s011), [S015](#s015) |
| [Part A line 334](Muses-Architecture-Implementation-Plan.md#L350) · category 5 | `S/Middleware/JWTMiddleware.swift:164–178` | [G009](#g009), [S012](#s012) |
| [Part A line 335](Muses-Architecture-Implementation-Plan.md#L351) · category 5 | `S/Middleware/AuthGuardMiddleware.swift:25–48` | [S012](#s012) |
| [Part A line 356](Muses-Architecture-Implementation-Plan.md#L372) · category 5 | `I/Application/Sidebar/SidebarPresenter.swift:38–71` | [G001](#g001), [S005](#s005), [S013](#s013), [S014](#s014) |
| [Part A line 357](Muses-Architecture-Implementation-Plan.md#L373) · category 5 | `I/Features/Settings/SettingsInteractor.swift:44–46` | [G003](#g003), [S013](#s013) |
| [Part A line 358](Muses-Architecture-Implementation-Plan.md#L374) · category 5 | `I/Features/Settings/SettingsPresenter.swift:55–68` | [G003](#g003), [S013](#s013) |
| [Part A line 359](Muses-Architecture-Implementation-Plan.md#L375) · category 5 | `I/Application/Session/Services/SessionManager.swift:205–226` | [P009](#p009), [S008](#s008), [S009](#s009), [S013](#s013), [S016](#s016) |
| [Part A line 360](Muses-Architecture-Implementation-Plan.md#L376) · category 5 | `I/Application/Session/Services/PendingLogoutService.swift:37–55` | [S005](#s005), [S014](#s014), [S015](#s015) |
| [Part A line 361](Muses-Architecture-Implementation-Plan.md#L377) · category 5 | `I/Infrastructure/Networking/AuthTokenStore.swift:220–266` | [S005](#s005), [S014](#s014) |
| [Part A line 362](Muses-Architecture-Implementation-Plan.md#L378) · category 5 | `I/Infrastructure/Networking/Auth/VaporAPIClient+Logout.swift:17–44` | [S014](#s014), [S015](#s015), [T004](#t004) |
| [Part A line 363](Muses-Architecture-Implementation-Plan.md#L379) · category 5 | `I/Infrastructure/Networking/Core/APIClient.swift:205–216` | [S015](#s015), [T001](#t001) |
| [Part A line 364](Muses-Architecture-Implementation-Plan.md#L380) · category 5 | `S/Modules/Auth/DTOs/SessionManagementDTOs.swift:66–69` | [S015](#s015) |
| [Part A line 394](Muses-Architecture-Implementation-Plan.md#L410) · category 6 | `SignupUsernameService.swift:37–60, 88–101` | [A001](#a001), [A003](#a003), [A007](#a007) |
| [Part A line 395](Muses-Architecture-Implementation-Plan.md#L411) · category 6 | `SignupPasswordService.swift:34–59` | [A001](#a001), [A003](#a003) |
| [Part A line 396](Muses-Architecture-Implementation-Plan.md#L412) · category 6 | `SignupDisplayNameService.swift:35–67` | [A001](#a001) |
| [Part A line 397](Muses-Architecture-Implementation-Plan.md#L413) · category 6 | `SignupLocationService.swift:14–50` | [A001](#a001) |
| [Part A line 398](Muses-Architecture-Implementation-Plan.md#L414) · category 6 | `SignupRoleService.swift:12–45` | [A001](#a001), [A005](#a005) |
| [Part A line 399](Muses-Architecture-Implementation-Plan.md#L415) · category 6 | `SignupInterestsService.swift:12–46` | [A001](#a001), [A006](#a006) |
| [Part A line 400](Muses-Architecture-Implementation-Plan.md#L416) · category 6 | `SignupProfilePhotoService.swift:14–56` | [A001](#a001), [M004](#m004), [M005](#m005), [M008](#m008), [M014](#m014), [M015](#m015) |
| [Part A line 401](Muses-Architecture-Implementation-Plan.md#L417) · category 6 | `SignupGuidelinesService.swift:15–44, 87–130` | [A001](#a001), [A005](#a005), [A006](#a006), [A007](#a007), [A012](#a012), [M004](#m004), [M008](#m008), [M014](#m014), [P007](#p007) |
| [Part A line 402](Muses-Architecture-Implementation-Plan.md#L418) · category 6 | `VerificationService.swift:309–343, 440–473` | [A001](#a001), [A004](#a004), [A009](#a009), [A014](#a014), [T009](#t009) |
| [Part A line 403](Muses-Architecture-Implementation-Plan.md#L419) · category 6 | `SignupDraftService.swift:257–281, 317–355` | [A001](#a001), [A004](#a004), [A007](#a007), [A009](#a009), [M004](#m004) |
| [Part A line 404](Muses-Architecture-Implementation-Plan.md#L420) · category 6 | `S/Modules/SharedDomain/Services/MediaService.swift:72–92` | [A001](#a001), [M003](#m003), [M004](#m004) |
| [Part A line 426](Muses-Architecture-Implementation-Plan.md#L442) · category 6 | `SignupDraftService.swift:99–128, 174–181` | [A002](#a002), [A014](#a014) |
| [Part A line 427](Muses-Architecture-Implementation-Plan.md#L443) · category 6 | `S/Modules/Auth/Models/SignupDraft.swift:43–47` | [A002](#a002), [A012](#a012) |
| [Part A line 428](Muses-Architecture-Implementation-Plan.md#L444) · category 6 | `CreateSignupDraft.swift:28–29, 53` | [A002](#a002) |
| [Part A line 429](Muses-Architecture-Implementation-Plan.md#L445) · category 6 | `S/Modules/Auth/Controllers/AuthController.swift:22–37, 106–227` | [A001](#a001), [A002](#a002), [A009](#a009), [G010](#g010) |
| [Part A line 430](Muses-Architecture-Implementation-Plan.md#L446) · category 6 | `S/Modules/Auth/Services/AuthService.swift:78–208` | [A001](#a001), [A002](#a002) |
| [Part A line 431](Muses-Architecture-Implementation-Plan.md#L447) · category 6 | `I/Features/Authentication/Signup/Core/SignupFlowState.swift:43–49, 128–146` | [A002](#a002), [A004](#a004), [M003](#m003), [M012](#m012) |
| [Part A line 432](Muses-Architecture-Implementation-Plan.md#L448) · category 6 | `SignupIdentifierPresenterLogic.swift:165–166` | [A002](#a002), [A008](#a008), [A014](#a014) |
| [Part A line 450](Muses-Architecture-Implementation-Plan.md#L466) · category 6 | `SignupUsernameCheckRequestDTO.swift:10–18` | [A002](#a002) |
| [Part A line 451](Muses-Architecture-Implementation-Plan.md#L467) · category 6 | `SignupPasswordRequestDTO.swift:7–14` | [A002](#a002) |
| [Part A line 452](Muses-Architecture-Implementation-Plan.md#L468) · category 6 | `SignupDisplayNameRequestDTO.swift:10–18` | [A002](#a002) |
| [Part A line 453](Muses-Architecture-Implementation-Plan.md#L469) · category 6 | `SignupLocationRequestDTO.swift:5–20` | [A002](#a002) |
| [Part A line 454](Muses-Architecture-Implementation-Plan.md#L470) · category 6 | `SignupRoleRequestDTO.swift:5–11` | [A002](#a002) |
| [Part A line 455](Muses-Architecture-Implementation-Plan.md#L471) · category 6 | `SignupInterestsRequestDTO.swift:4–6` | [A002](#a002) |
| [Part A line 456](Muses-Architecture-Implementation-Plan.md#L472) · category 6 | `SignupProfilePhotoRequestDTO.swift:9–24` | [M005](#m005) |
| [Part A line 457](Muses-Architecture-Implementation-Plan.md#L473) · category 6 | `SignupGuidelinesAcceptRequestDTO.swift:5–20` | [A002](#a002) |
| [Part A line 458](Muses-Architecture-Implementation-Plan.md#L474) · category 6 | `SignupBackRequestDTO.swift:5–6` | [A002](#a002) |
| [Part A line 459](Muses-Architecture-Implementation-Plan.md#L475) · category 6 | `SignupVerifyCodeDTO.swift:10–28` | [A002](#a002) |
| [Part A line 460](Muses-Architecture-Implementation-Plan.md#L476) · category 6 | `SignupResendCodeRequestDTO.swift:5–8` | [A002](#a002) |
| [Part A line 468](Muses-Architecture-Implementation-Plan.md#L484) · category 6 | `S/Modules/Auth/Domain/SignupStep.swift:55–72` | [A004](#a004), [M004](#m004) |
| [Part A line 469](Muses-Architecture-Implementation-Plan.md#L485) · category 6 | `SignupDisplayNameService.swift:58–72` | [A001](#a001) |
| [Part A line 470](Muses-Architecture-Implementation-Plan.md#L486) · category 6 | `SignupLocationService.swift:29–58` | [A001](#a001) |
| [Part A line 471](Muses-Architecture-Implementation-Plan.md#L487) · category 6 | `SignupRoleService.swift:27–50` | [A001](#a001), [A005](#a005) |
| [Part A line 472](Muses-Architecture-Implementation-Plan.md#L488) · category 6 | `SignupInterestsService.swift:27–51` | [A001](#a001), [A006](#a006) |
| [Part A line 473](Muses-Architecture-Implementation-Plan.md#L489) · category 6 | `SignupProfilePhotoService.swift:29–62` | [A001](#a001), [M004](#m004), [M005](#m005), [M008](#m008), [M014](#m014), [M015](#m015) |
| [Part A line 474](Muses-Architecture-Implementation-Plan.md#L490) · category 6 | `SignupGuidelinesService.swift:34–35` | [A001](#a001), [A012](#a012) |
| [Part A line 476](Muses-Architecture-Implementation-Plan.md#L492) · category 6 | `SignupDraftService.swift:283–355` | [A001](#a001), [A004](#a004), [A007](#a007), [M004](#m004), [M010](#m010), [M015](#m015) |
| [Part A line 492](Muses-Architecture-Implementation-Plan.md#L508) · category 6 | `SignupRoleService.swift:31–49, 54–71` | [A001](#a001), [A005](#a005) |
| [Part A line 493](Muses-Architecture-Implementation-Plan.md#L509) · category 6 | `SignupGuidelinesService.swift:99, 204–220` | [A001](#a001), [A005](#a005), [A006](#a006), [A012](#a012), [M004](#m004), [M008](#m008), [M014](#m014), [P007](#p007) |
| [Part A line 494](Muses-Architecture-Implementation-Plan.md#L510) · category 6 | `I/Features/Authentication/Signup/Core/SignupRoleOption.swift:3–31` | [A005](#a005), [P003](#p003) |
| [Part A line 495](Muses-Architecture-Implementation-Plan.md#L511) · category 6 | `SignupInteractor+Role.swift:7–24, 39–55` | [A005](#a005) |
| [Part A line 496](Muses-Architecture-Implementation-Plan.md#L512) · category 6 | `I/Domain/Common/CreatorRole.swift:25–54` | [A005](#a005), [P003](#p003) |
| [Part A line 497](Muses-Architecture-Implementation-Plan.md#L513) · category 6 | `SignupInterestsService.swift:31–46, 55–79` | [A001](#a001), [A006](#a006) |
| [Part A line 498](Muses-Architecture-Implementation-Plan.md#L514) · category 6 | `S/Modules/Auth/Domain/AuthPolicy.swift:33–52` | [A006](#a006) |
| [Part A line 499](Muses-Architecture-Implementation-Plan.md#L515) · category 6 | `I/Domain/Common/FashionTaxonomy.swift:1–30` | [A006](#a006) |
| [Part A line 500](Muses-Architecture-Implementation-Plan.md#L516) · category 6 | `SignupInteractor+Interests.swift:7–16` | [A006](#a006) |
| [Part A line 501](Muses-Architecture-Implementation-Plan.md#L517) · category 6 | `SignupInterestsPresenterLogic.swift:5–8, 12–27` | [A006](#a006) |
| [Part A line 507](Muses-Architecture-Implementation-Plan.md#L523) · category 6 | `SignupUsernameService.swift:64–101, 108–147` | [A001](#a001), [A003](#a003), [A007](#a007) |
| [Part A line 508](Muses-Architecture-Implementation-Plan.md#L524) · category 6 | `S/Modules/Auth/Models/UsernameReservation.swift:17–27, 38–49` | [A007](#a007) |
| [Part A line 509](Muses-Architecture-Implementation-Plan.md#L525) · category 6 | `CreateUsernameReservation.swift:7–17` | [A007](#a007) |
| [Part A line 510](Muses-Architecture-Implementation-Plan.md#L526) · category 6 | `SignupDraftService.swift:325–331` | [A001](#a001), [A004](#a004), [A007](#a007) |
| [Part A line 511](Muses-Architecture-Implementation-Plan.md#L527) · category 6 | `SignupGuidelinesService.swift:114–130` | [A001](#a001), [A007](#a007), [A012](#a012), [M004](#m004), [M008](#m008), [M014](#m014), [P007](#p007) |
| [Part A line 522](Muses-Architecture-Implementation-Plan.md#L538) · category 6 | `CreateUser.swift:14–34` | [A007](#a007) |
| [Part A line 528](Muses-Architecture-Implementation-Plan.md#L544) · category 6 | `SignupDraftService.swift:62–94, 231–245` | [A008](#a008) |
| [Part A line 529](Muses-Architecture-Implementation-Plan.md#L545) · category 6 | `VerificationService.swift:299–307, 209–215` | [A008](#a008), [A009](#a009), [A014](#a014), [T009](#t009) |
| [Part A line 530](Muses-Architecture-Implementation-Plan.md#L546) · category 6 | `SignupGuidelinesService.swift:46–49, 193–201` | [A008](#a008), [A012](#a012) |
| [Part A line 546](Muses-Architecture-Implementation-Plan.md#L562) · category 7 | `S/Modules/Auth/Services/VerificationService.swift:309–375` | [A001](#a001), [A004](#a004), [A009](#a009), [T009](#t009) |
| [Part A line 547](Muses-Architecture-Implementation-Plan.md#L563) · category 7 | `SignupDraftService.swift:257–276` | [A001](#a001), [A009](#a009), [M004](#m004) |
| [Part A line 548](Muses-Architecture-Implementation-Plan.md#L564) · category 7 | `SessionSecurityService.swift:383–418` | [A009](#a009), [A010](#a010), [A011](#a011), [S010](#s010) |
| [Part A line 549](Muses-Architecture-Implementation-Plan.md#L565) · category 7 | `same file 421–433, 496–550` | [A009](#a009), [A010](#a010), [A011](#a011), [A013](#a013), [S010](#s010) |
| [Part A line 563](Muses-Architecture-Implementation-Plan.md#L579) · category 7 | `RefreshTokenFamilyStore.swift:49–86, 89–98` | [A010](#a010), [A011](#a011) |
| [Part A line 564](Muses-Architecture-Implementation-Plan.md#L580) · category 7 | `SessionSecurityService.swift:392–397, 443–446` | [A009](#a009), [A010](#a010), [A011](#a011), [A013](#a013), [S010](#s010) |
| [Part A line 580](Muses-Architecture-Implementation-Plan.md#L596) · category 7 | `RefreshTokenFamilyStore.swift:61–77` | [A010](#a010), [A011](#a011) |
| [Part A line 581](Muses-Architecture-Implementation-Plan.md#L597) · category 7 | `server/Tests/MusesServerTests/SOC2/AuthRefreshFamilyRouteTests.swift:111–118` | [A011](#a011) |
| [Part A line 596](Muses-Architecture-Implementation-Plan.md#L612) · category 7 | `SignupGuidelinesService.swift:15–189` | [A001](#a001), [A005](#a005), [A006](#a006), [A007](#a007), [A008](#a008), [A012](#a012), [A013](#a013), [A014](#a014), [M004](#m004), [M008](#m008), [M014](#m014), [P007](#p007), [S007](#s007) |
| [Part A line 597](Muses-Architecture-Implementation-Plan.md#L613) · category 7 | `SessionSecurityService.swift:22–111` | [A012](#a012), [A013](#a013), [S010](#s010) |
| [Part A line 598](Muses-Architecture-Implementation-Plan.md#L614) · category 7 | `VerificationService.swift:245–274` | [A009](#a009), [A013](#a013), [A014](#a014), [T009](#t009) |
| [Part A line 599](Muses-Architecture-Implementation-Plan.md#L615) · category 7 | `I/Features/Authentication/Signup/SignupPresenter/SignupProfilePhotoAndGuidelinesPresenterLogic.swift:106–155` | [A008](#a008), [A012](#a012), [M012](#m012), [S007](#s007) |
| [Part A line 619](Muses-Architecture-Implementation-Plan.md#L635) · category 7 | `SessionSecurityService.swift:436–460` | [A010](#a010), [A011](#a011), [A013](#a013), [S010](#s010) |
| [Part A line 620](Muses-Architecture-Implementation-Plan.md#L636) · category 7 | `same file 294–324` | [A013](#a013), [S010](#s010) |
| [Part A line 632](Muses-Architecture-Implementation-Plan.md#L648) · category 7 | `TokenRefreshService.swift:61–71, 97–118` | [A014](#a014), [S001](#s001), [S002](#s002), [S005](#s005), [S006](#s006), [S008](#s008), [T004](#t004) |
| [Part A line 644](Muses-Architecture-Implementation-Plan.md#L660) · category 7 | `SignupDraftService.swift:128–148` | [A002](#a002), [A014](#a014) |
| [Part A line 645](Muses-Architecture-Implementation-Plan.md#L661) · category 7 | `same file 152–169` | [A014](#a014) |
| [Part A line 646](Muses-Architecture-Implementation-Plan.md#L662) · category 7 | `VerificationService.swift:440–532` | [A001](#a001), [A004](#a004), [A014](#a014), [T009](#t009) |
| [Part A line 647](Muses-Architecture-Implementation-Plan.md#L663) · category 7 | `same file 47–107` | [A014](#a014), [T009](#t009) |
| [Part A line 648](Muses-Architecture-Implementation-Plan.md#L664) · category 7 | `same file 201–262` | [A008](#a008), [A009](#a009), [A013](#a013), [A014](#a014), [T009](#t009) |
| [Part A line 649](Muses-Architecture-Implementation-Plan.md#L665) · category 7 | `SignupGuidelinesService.swift:139–165` | [A012](#a012), [A014](#a014) |
| [Part A line 650](Muses-Architecture-Implementation-Plan.md#L666) · category 7 | `VerificationService.swift:260–262, 364–404, 536–541` | [A004](#a004), [A009](#a009), [A013](#a013), [A014](#a014), [T009](#t009) |
| [Part A line 668](Muses-Architecture-Implementation-Plan.md#L684) · category 8 | `S/Bootstrap/configure.swift:131–179` | [M001](#m001) |
| [Part A line 669](Muses-Architecture-Implementation-Plan.md#L685) · category 8 | `S/Core/Config/AppConfig+Storage.swift:9–26, 29–51, 64–71` | [G015](#g015), [M001](#m001) |
| [Part A line 670](Muses-Architecture-Implementation-Plan.md#L686) · category 8 | `S/Core/Extensions/Application+S3Storage.swift:10–12, 38–44` | [M001](#m001) |
| [Part A line 671](Muses-Architecture-Implementation-Plan.md#L687) · category 8 | `S/Modules/Media/Controllers/MediaController.swift:27–32, 40–44, 72–87, 116–130` | [M002](#m002), [M009](#m009) |
| [Part A line 672](Muses-Architecture-Implementation-Plan.md#L688) · category 8 | `S/Bootstrap/routes.swift:15–19` | [G009](#g009), [G010](#g010), [M001](#m001), [M002](#m002) |
| [Part A line 687](Muses-Architecture-Implementation-Plan.md#L703) · category 8 | `S/Modules/SharedDomain/Services/MediaService.swift:49–106` | [A001](#a001), [M002](#m002), [M003](#m003), [M004](#m004), [M006](#m006), [M007](#m007), [M009](#m009) |
| [Part A line 688](Muses-Architecture-Implementation-Plan.md#L704) · category 8 | `S/Modules/Auth/Services/SignupProfilePhotoService.swift:17–79` | [A001](#a001), [M004](#m004), [M005](#m005), [M008](#m008), [M014](#m014), [M015](#m015) |
| [Part A line 689](Muses-Architecture-Implementation-Plan.md#L705) · category 8 | `S/Modules/SharedDomain/Models/Media.swift:100–125` | [M005](#m005), [M008](#m008) |
| [Part A line 690](Muses-Architecture-Implementation-Plan.md#L706) · category 8 | `I/Infrastructure/Networking/Auth/VaporAPIClient+SignupProfilePhoto.swift:9–12, 25–37` | [M005](#m005) |
| [Part A line 708](Muses-Architecture-Implementation-Plan.md#L724) · category 8 | `MediaService.swift:23–31, 59–65, 101–121` | [M002](#m002), [M003](#m003), [M006](#m006), [M007](#m007), [M009](#m009) |
| [Part A line 709](Muses-Architecture-Implementation-Plan.md#L725) · category 8 | `S/Infrastructure/Storage/StorageService.swift:31–52` | [M006](#m006), [M008](#m008), [M015](#m015), [M016](#m016) |
| [Part A line 710](Muses-Architecture-Implementation-Plan.md#L726) · category 8 | `S/Infrastructure/Storage/S3StorageService.swift:121–145` | [M006](#m006), [M007](#m007), [M008](#m008) |
| [Part A line 711](Muses-Architecture-Implementation-Plan.md#L727) · category 8 | `AppConfig+Storage.swift:54–62` | [M001](#m001), [M007](#m007), [M013](#m013), [P008](#p008) |
| [Part A line 729](Muses-Architecture-Implementation-Plan.md#L745) · category 8 | `LocalStorageService.swift:71–106, 129–161, 175–188` | [M001](#m001), [M002](#m002), [M006](#m006), [M008](#m008), [M009](#m009), [M014](#m014), [M016](#m016) |
| [Part A line 730](Muses-Architecture-Implementation-Plan.md#L746) · category 8 | `MediaController.swift:78–106, 122–153` | [M002](#m002), [M007](#m007), [M009](#m009) |
| [Part A line 731](Muses-Architecture-Implementation-Plan.md#L747) · category 8 | `configure.swift:50` | [M009](#m009) |
| [Part A line 748](Muses-Architecture-Implementation-Plan.md#L764) · category 8 | `I/Features/Authentication/Signup/SignupInteractor/SignupInteractor+ProfilePhoto.swift:44–95` | [M003](#m003), [M006](#m006), [M007](#m007), [M010](#m010), [M011](#m011), [M012](#m012), [M013](#m013) |
| [Part A line 749](Muses-Architecture-Implementation-Plan.md#L765) · category 8 | `SignupProfilePhotoAndGuidelinesPresenterLogic.swift:37–102` | [M004](#m004), [M005](#m005), [M010](#m010), [M011](#m011), [M012](#m012) |
| [Part A line 750](Muses-Architecture-Implementation-Plan.md#L766) · category 8 | `I/Features/Authentication/Signup/Core/SignupFlowState.swift:85–98, 147–148` | [A004](#a004), [M010](#m010), [M011](#m011), [M012](#m012), [M013](#m013), [M015](#m015) |
| [Part A line 751](Muses-Architecture-Implementation-Plan.md#L767) · category 8 | `SignupProfilePhotoView.swift:244–270` | [M010](#m010), [M013](#m013) |
| [Part A line 752](Muses-Architecture-Implementation-Plan.md#L768) · category 8 | `SignupPresenter.swift:325–334` | [A004](#a004), [M010](#m010), [M012](#m012) |
| [Part A line 753](Muses-Architecture-Implementation-Plan.md#L769) · category 8 | `SignupDraftService.swift:283–292` | [A001](#a001), [A004](#a004), [M004](#m004), [M010](#m010), [M015](#m015) |
| [Part A line 754](Muses-Architecture-Implementation-Plan.md#L770) · category 8 | `I/Infrastructure/Networking/Media/MediaUploadService.swift:69–97` | [M007](#m007), [M011](#m011), [M013](#m013), [T004](#t004) |
| [Part A line 773](Muses-Architecture-Implementation-Plan.md#L789) · category 8 | `S/Modules/SharedDomain/DTOs/MediaDTO.swift:30–42, 53–68` | [M003](#m003), [M006](#m006) |
| [Part A line 774](Muses-Architecture-Implementation-Plan.md#L790) · category 8 | `I/Infrastructure/Networking/Media/MediaNetworkDTOs.swift:43–53, 60–76` | [M003](#m003), [M006](#m006), [M011](#m011) |
| [Part A line 775](Muses-Architecture-Implementation-Plan.md#L791) · category 8 | `I/Infrastructure/Networking/Core/APIClient.swift:175–193` | [M003](#m003), [T001](#t001) |
| [Part A line 776](Muses-Architecture-Implementation-Plan.md#L792) · category 8 | `I/Infrastructure/Networking/Media/VaporAPIClient+Media.swift:34–51` | [A002](#a002), [M003](#m003), [T002](#t002) |
| [Part A line 777](Muses-Architecture-Implementation-Plan.md#L793) · category 8 | `SignupProfilePhotoRequestDTO.swift:9–24` | [M005](#m005) |
| [Part A line 779](Muses-Architecture-Implementation-Plan.md#L795) · category 8 | `SignupProfilePhotoResponseDTO.swift:5–17` | [M005](#m005) |
| [Part A line 780](Muses-Architecture-Implementation-Plan.md#L796) · category 8 | `VaporAPIClient+SignupProfilePhoto.swift:5–37` | [M005](#m005), [M011](#m011), [T002](#t002) |
| [Part A line 781](Muses-Architecture-Implementation-Plan.md#L797) · category 8 | `SignupInteractor.swift:86–102; SignupInteractor+ProfilePhoto.swift:6–34, 44–95` | [M003](#m003), [M005](#m005), [M006](#m006), [M007](#m007), [M010](#m010), [M011](#m011), [M012](#m012), [M013](#m013) |
| [Part A line 782](Muses-Architecture-Implementation-Plan.md#L798) · category 8 | `SignupGuidelinesService.swift:98–130` | [A001](#a001), [A005](#a005), [A006](#a006), [A007](#a007), [A012](#a012), [M004](#m004), [M008](#m008), [M014](#m014), [P007](#p007) |
| [Part A line 788](Muses-Architecture-Implementation-Plan.md#L804) · category 8 | `SignupDraftService.swift:283–292` | [A001](#a001), [A004](#a004), [M004](#m004), [M010](#m010), [M015](#m015) |
| [Part A line 789](Muses-Architecture-Implementation-Plan.md#L805) · category 8 | `SignupProfilePhotoService.swift:48–56` | [A001](#a001), [M004](#m004), [M005](#m005), [M008](#m008), [M014](#m014), [M015](#m015) |
| [Part A line 790](Muses-Architecture-Implementation-Plan.md#L806) · category 8 | `S3StorageService.swift:187–195` | [M015](#m015) |
| [Part A line 791](Muses-Architecture-Implementation-Plan.md#L807) · category 8 | `LocalStorageService.swift:110–119` | [M015](#m015) |
| [Part A line 792](Muses-Architecture-Implementation-Plan.md#L808) · category 8 | `StorageService.swift:51–52` | [M008](#m008), [M015](#m015) |
| [Part A line 798](Muses-Architecture-Implementation-Plan.md#L814) · category 8 | `S3StorageService.swift:148–175` | [M008](#m008), [M014](#m014), [M016](#m016), [P008](#p008) |
| [Part A line 799](Muses-Architecture-Implementation-Plan.md#L815) · category 8 | `ProfileOwnerService.swift:72–95, 117–133` | [M002](#m002), [M014](#m014), [M016](#m016), [P001](#p001), [P002](#p002), [P007](#p007) |
| [Part A line 818](Muses-Architecture-Implementation-Plan.md#L834) · category 9 | `S/Modules/Profiles/Services/ProfileOwnerService.swift:66–81, 90–94, 136–140` | [G014](#g014), [M014](#m014), [M016](#m016), [P001](#p001), [P002](#p002), [P007](#p007) |
| [Part A line 819](Muses-Architecture-Implementation-Plan.md#L835) · category 9 | `S/Modules/Profiles/Models/ProfileMetrics.swift:17–45, 55–78` | [P001](#p001) |
| [Part A line 820](Muses-Architecture-Implementation-Plan.md#L836) · category 9 | `CreateProfileMetrics.swift:9–25` | [P001](#p001) |
| [Part A line 821](Muses-Architecture-Implementation-Plan.md#L837) · category 9 | `ProfileOwnerService.swift:83–96` | [M014](#m014), [M016](#m016), [P001](#p001), [P002](#p002), [P007](#p007) |
| [Part A line 822](Muses-Architecture-Implementation-Plan.md#L838) · category 9 | `OwnerProfileController.swift:68–96` | [M016](#m016), [P001](#p001) |
| [Part A line 823](Muses-Architecture-Implementation-Plan.md#L839) · category 9 | `I/Infrastructure/Networking/Profile/DTOs/ProfileOwnerResponseDTO.swift:10–15, 23–76` | [M016](#m016), [P001](#p001) |
| [Part A line 824](Muses-Architecture-Implementation-Plan.md#L840) · category 9 | `I/Features/Profiles/Core/ProfileOwnerSnapshot.swift:24–54, 59–71` | [M016](#m016), [M017](#m017), [P001](#p001), [P002](#p002), [P003](#p003) |
| [Part A line 825](Muses-Architecture-Implementation-Plan.md#L841) · category 9 | `I/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerInteractor.swift:58–100` | [P002](#p002), [P004](#p004), [T003](#t003) |
| [Part A line 826](Muses-Architecture-Implementation-Plan.md#L842) · category 9 | `I/Domain/Common/CreatorRole.swift:44–48; I/Features/Profiles/Core/ProfileTab.swift:42–49` | [A005](#a005), [P003](#p003) |
| [Part A line 827](Muses-Architecture-Implementation-Plan.md#L843) · category 9 | `ProfileOwnerViewState.swift:13–23, 35–45, 49–68` | [P004](#p004) |
| [Part A line 828](Muses-Architecture-Implementation-Plan.md#L844) · category 9 | `ProfileOwnerPresenter.swift:41–75, 79–113, 117–126` | [M017](#m017), [P002](#p002), [P003](#p003), [P004](#p004), [P005](#p005) |
| [Part A line 829](Muses-Architecture-Implementation-Plan.md#L845) · category 9 | `ProfileOwnerView.swift:67–89, 95–128, 147–174` | [G006](#g006), [M016](#m016), [M017](#m017), [P003](#p003), [P004](#p004), [P005](#p005) |
| [Part A line 830](Muses-Architecture-Implementation-Plan.md#L846) · category 9 | `ProfileAssembly.swift:64–90; MainTabShellView.swift:150–155` | [G001](#g001), [G002](#g002), [P005](#p005), [S009](#s009) |
| [Part A line 831](Muses-Architecture-Implementation-Plan.md#L847) · category 9 | `ProfileHeaderView.swift:80–110, 128–132; ProfileScoreRing.swift:19–22, 29–64; ProfileStatButton.swift:14–16, 20–34` | [M016](#m016), [P001](#p001), [P002](#p002), [P003](#p003) |
| [Part A line 866](Muses-Architecture-Implementation-Plan.md#L882) · category 10 | `OwnerProfileController.swift:31–54; ProfileOwnerService.swift:45–60, 98–102` | [G002](#g002), [M017](#m017), [P006](#p006), [P007](#p007), [P008](#p008), [S012](#s012) |
| [Part A line 867](Muses-Architecture-Implementation-Plan.md#L883) · category 10 | `S/Infrastructure/Cache/CachePort.swift:10–20` | [P006](#p006), [P007](#p007), [P008](#p008) |
| [Part A line 868](Muses-Architecture-Implementation-Plan.md#L884) · category 10 | `same file 17; ProfileOwnerService.swift:54–60, 98–102` | [M017](#m017), [P006](#p006), [P007](#p007), [P008](#p008) |
| [Part A line 869](Muses-Architecture-Implementation-Plan.md#L885) · category 10 | `profile_system_build_plan.md:382–409, 995–998` | [G014](#g014), [P006](#p006) |
| [Part A line 870](Muses-Architecture-Implementation-Plan.md#L886) · category 10 | `StorageService.swift:43–49; S3StorageService.swift:161–175; LocalStorageService.swift:102–108; AppConfig+Storage.swift:56–59` | [M001](#m001), [M002](#m002), [M007](#m007), [M008](#m008), [M009](#m009), [M014](#m014), [M016](#m016), [P008](#p008) |
| [Part A line 871](Muses-Architecture-Implementation-Plan.md#L887) · category 10 | `ProfileOwnerService.swift:74–78, 89, 117–133` | [M002](#m002), [M014](#m014), [M016](#m016), [P001](#p001), [P002](#p002), [P007](#p007) |
| [Part A line 872](Muses-Architecture-Implementation-Plan.md#L888) · category 10 | `ProfileOwnerSnapshot.swift:33–34, 64; owner DTO:68–96` | [M016](#m016), [M017](#m017), [P001](#p001), [P002](#p002) |
| [Part A line 873](Muses-Architecture-Implementation-Plan.md#L889) · category 10 | `ProfileOwnerView.swift:29–32, 46–59, 98–102; ProfileAvatarView.swift:16–39; ExpandedProfileAvatarView.swift:53–67` | [G006](#g006), [M016](#m016), [M017](#m017), [P004](#p004) |
| [Part A line 874](Muses-Architecture-Implementation-Plan.md#L890) · category 10 | `S/Modules/Profiles/Models/Profile.swift:16–26, 36–47; CreateProfile.swift:10–17` | [P007](#p007) |
| [Part A line 875](Muses-Architecture-Implementation-Plan.md#L891) · category 10 | `InMemoryCacheService.swift:4–7, 12–21, 28–37; RedisCacheService.swift:14–40` | [P006](#p006), [P008](#p008) |
| [Part A line 895](Muses-Architecture-Implementation-Plan.md#L911) · category 10 | `I/PlatformCore/LoggingTracking/PersistentTelemetryStores.swift:60–79, 97–102` | [P009](#p009) |
| [Part A line 896](Muses-Architecture-Implementation-Plan.md#L912) · category 10 | `I/Infrastructure/Storage/ClientLocalPersistenceStores.swift:179–207, 443–450` | [P009](#p009), [P010](#p010), [S009](#s009) |
| [Part A line 897](Muses-Architecture-Implementation-Plan.md#L913) · category 10 | `I/PlatformCore/Errors/PersistentErrorStores.swift:3–31, 65–70` | [P009](#p009), [P011](#p011) |
| [Part A line 898](Muses-Architecture-Implementation-Plan.md#L914) · category 10 | `I/PlatformCore/Storage/OfflineQueue.swift:10–42` | [P009](#p009), [P011](#p011), [S009](#s009) |
| [Part A line 899](Muses-Architecture-Implementation-Plan.md#L915) · category 10 | `ClientLocalPersistenceStores.swift:219–279, 294–334` | [P009](#p009), [P010](#p010), [P011](#p011), [S009](#s009) |
| [Part A line 900](Muses-Architecture-Implementation-Plan.md#L916) · category 10 | `same file 283–288, 304–339, 342–352` | [P009](#p009), [P011](#p011) |
| [Part A line 901](Muses-Architecture-Implementation-Plan.md#L917) · category 10 | `I/Infrastructure/OfflineQueue/OfflineQueueCoordinator.swift:26–59` | [P011](#p011), [S009](#s009) |
| [Part A line 909](Muses-Architecture-Implementation-Plan.md#L925) · category 10 | `I/Infrastructure/Storage/LocalDatabaseEngine.swift:37–49` | [G013](#g013), [P010](#p010) |
| [Part A line 950](Muses-Architecture-Implementation-Plan.md#L966) · category 11 | `I/Application/MainTabs/MainTabShellView.swift:90–94; BottomNavBarView.swift:42–55` | [G001](#g001) |
| [Part A line 951](Muses-Architecture-Implementation-Plan.md#L967) · category 11 | `MainTabShellView.swift:145–165; I/Application/AppRoot/FeatureSurfacePlaceholderViews.swift:7–46` | [G001](#g001), [G002](#g002), [G003](#g003), [G005](#g005), [P005](#p005), [S009](#s009) |
| [Part A line 952](Muses-Architecture-Implementation-Plan.md#L968) · category 11 | `I/Application/AppRoot/AppRootView.swift:78–86` | [G001](#g001), [G002](#g002), [G007](#g007), [P005](#p005), [S003](#s003) |
| [Part A line 953](Muses-Architecture-Implementation-Plan.md#L969) · category 11 | `I/Features/Explore/ExploreRouter.swift:23–25; I/Features/Feed/FeedRouter.swift:29–31` | [G002](#g002), [G005](#g005) |
| [Part A line 954](Muses-Architecture-Implementation-Plan.md#L970) · category 11 | `AppRootView.swift:122–128; LoginPresenter.swift:258–265` | [G006](#g006) |
| [Part A line 962](Muses-Architecture-Implementation-Plan.md#L978) · category 11 | `I/Features/Settings/SettingsInteractor.swift:10–15, 28–42` | [G003](#g003), [G004](#g004) |
| [Part A line 963](Muses-Architecture-Implementation-Plan.md#L979) · category 11 | `SettingsPresenter.swift:25–26, 39–51, 69–90` | [G003](#g003) |
| [Part A line 964](Muses-Architecture-Implementation-Plan.md#L980) · category 11 | `SettingsEntity.swift:12–23` | [G003](#g003) |
| [Part A line 979](Muses-Architecture-Implementation-Plan.md#L995) · category 11 | `I/PlatformCore/LoggingTracking/Analytics/PrivacyAwareEventFilter.swift:11–33` | [G003](#g003), [G004](#g004) |
| [Part A line 980](Muses-Architecture-Implementation-Plan.md#L996) · category 11 | `AnalyticsEngine.swift:41–55` | [G004](#g004) |
| [Part A line 981](Muses-Architecture-Implementation-Plan.md#L997) · category 11 | `I/PlatformCore/LoggingTracking/ObservabilityCenter.swift:54–62` | [G004](#g004), [P009](#p009), [P010](#p010) |
| [Part A line 989](Muses-Architecture-Implementation-Plan.md#L1005) · category 11 | `I/Features/Explore/ExploreInteractor.swift:10–18, 32–43` | [G005](#g005) |
| [Part A line 990](Muses-Architecture-Implementation-Plan.md#L1006) · category 11 | `ExploreEntity.swift:12–19, 47–50` | [G005](#g005) |
| [Part A line 991](Muses-Architecture-Implementation-Plan.md#L1007) · category 11 | `ExplorePresenter.swift:48–64, 76–109` | [G005](#g005) |
| [Part A line 1007](Muses-Architecture-Implementation-Plan.md#L1023) · category 11 | `ExploreRouter.swift:27–29` | [G005](#g005), [G006](#g006) |
| [Part A line 1008](Muses-Architecture-Implementation-Plan.md#L1024) · category 11 | `FeedRouter.swift:25–27, 33–35` | [G006](#g006) |
| [Part A line 1009](Muses-Architecture-Implementation-Plan.md#L1025) · category 11 | `SettingsRouter.swift:27–41` | [G003](#g003), [G006](#g006) |
| [Part A line 1010](Muses-Architecture-Implementation-Plan.md#L1026) · category 11 | `I/Application/Sidebar/SidebarRouter.swift:13–23` | [G006](#g006) |
| [Part A line 1011](Muses-Architecture-Implementation-Plan.md#L1027) · category 11 | `I/Features/Authentication/Login/LoginRouter.swift:44–52` | [G006](#g006) |
| [Part A line 1012](Muses-Architecture-Implementation-Plan.md#L1028) · category 11 | `PhoneVerificationRouter.swift:28–30` | [G006](#g006) |
| [Part A line 1018](Muses-Architecture-Implementation-Plan.md#L1034) · category 11 | `ProfileOwnerView.swift:46–59, 82–89, 186–217` | [G006](#g006), [M017](#m017), [P004](#p004), [P005](#p005) |
| [Part A line 1019](Muses-Architecture-Implementation-Plan.md#L1035) · category 11 | `EditProfileView.swift:23–57` | [G006](#g006), [P007](#p007) |
| [Part A line 1020](Muses-Architecture-Implementation-Plan.md#L1036) · category 11 | `UserRelationshipsView.swift:32–47` | [G006](#g006) |
| [Part A line 1021](Muses-Architecture-Implementation-Plan.md#L1037) · category 11 | `ProfileHeaderView.swift:53–73, 138–143` | [G007](#g007) |
| [Part A line 1035](Muses-Architecture-Implementation-Plan.md#L1051) · category 11 | `S/Modules/Settings/Services/SettingsService.swift:4–25` | [G003](#g003), [G008](#g008) |
| [Part A line 1036](Muses-Architecture-Implementation-Plan.md#L1052) · category 11 | `S/Modules/Moderation/Services/ModerationService.swift:4–32` | [G008](#g008) |
| [Part A line 1037](Muses-Architecture-Implementation-Plan.md#L1053) · category 11 | `S/Modules/Commerce/Purchases/Services/PurchaseService.swift:4–31` | [G008](#g008) |
| [Part A line 1039](Muses-Architecture-Implementation-Plan.md#L1055) · category 11 | `ModerationService.swift:24` | [G008](#g008) |
| [Part A line 1045](Muses-Architecture-Implementation-Plan.md#L1061) · category 11 | `I/Application/Lifecycle/AppVersionGateService.swift:49–57, 61–87` | [G007](#g007), [T004](#t004) |
| [Part A line 1046](Muses-Architecture-Implementation-Plan.md#L1062) · category 11 | `S/Core/Config/AppConfig+System.swift:5–14` | [G007](#g007) |
| [Part A line 1047](Muses-Architecture-Implementation-Plan.md#L1063) · category 11 | `S/Modules/System/Controllers/SystemController.swift:9–14` | [G007](#g007) |
| [Part A line 1066](Muses-Architecture-Implementation-Plan.md#L1082) · category 12 | `S/Bootstrap/routes.swift:15–19` | [G009](#g009), [G010](#g010), [M001](#m001), [M002](#m002) |
| [Part A line 1067](Muses-Architecture-Implementation-Plan.md#L1083) · category 12 | `S/Modules/Telemetry/Controllers/TelemetryController.swift:93–104, 118–152` | [G009](#g009) |
| [Part A line 1068](Muses-Architecture-Implementation-Plan.md#L1084) · category 12 | `TelemetryOperationsRouteSupport.swift:79–104, 121–270` | [G009](#g009) |
| [Part A line 1069](Muses-Architecture-Implementation-Plan.md#L1085) · category 12 | `S/Middleware/JWTMiddleware.swift:145–152` | [G009](#g009), [S012](#s012) |
| [Part A line 1104](Muses-Architecture-Implementation-Plan.md#L1120) · category 12 | `S/Bootstrap/routes.swift:4–27` | [G009](#g009), [G010](#g010), [M001](#m001), [M002](#m002) |
| [Part A line 1105](Muses-Architecture-Implementation-Plan.md#L1121) · category 12 | `S/Modules/Auth/Controllers/AuthController.swift:19–44` | [A002](#a002), [G010](#g010), [S012](#s012), [S015](#s015), [T005](#t005) |
| [Part A line 1106](Muses-Architecture-Implementation-Plan.md#L1122) · category 12 | `S/Modules/Operations/Routes/operationsRoutes.swift:3–8` | [G010](#g010) |
| [Part A line 1107](Muses-Architecture-Implementation-Plan.md#L1123) · category 12 | `S/Modules/Compliance/Routes/complianceRoutes.swift:3–5` | [G010](#g010) |
| [Part A line 1108](Muses-Architecture-Implementation-Plan.md#L1124) · category 12 | `S/Modules/Profiles/Routes/profileRoutes.swift:3–6` | [G010](#g010) |
| [Part A line 1109](Muses-Architecture-Implementation-Plan.md#L1125) · category 12 | `S/Modules/Health/Controllers/HealthController.swift:5–7` | [G010](#g010) |
| [Part A line 1110](Muses-Architecture-Implementation-Plan.md#L1126) · category 12 | `S/Bootstrap/configure.swift:25–43` | [G010](#g010), [S012](#s012) |
| [Part A line 1116](Muses-Architecture-Implementation-Plan.md#L1132) · category 12 | `HealthController.swift:15–35` | [G010](#g010) |
| [Part A line 1122](Muses-Architecture-Implementation-Plan.md#L1138) · category 12 | `I/Domain/Contracts/BackendSchemaSpec.swift:17–43` | [G010](#g010) |
| [Part A line 1123](Muses-Architecture-Implementation-Plan.md#L1139) · category 12 | `tools/phase_a/check_auth_endpoint_parity.py:24–58, 65–89` | [G010](#g010) |
| [Part A line 1124](Muses-Architecture-Implementation-Plan.md#L1140) · category 12 | `tools/phase_a/check_route_group_parity.py:26–36, 43–67` | [G010](#g010) |
| [Part A line 1125](Muses-Architecture-Implementation-Plan.md#L1141) · category 12 | `tools/phase_a/check_contract_authority.py:1–45` | [G010](#g010) |
| [Part A line 1126](Muses-Architecture-Implementation-Plan.md#L1142) · category 12 | `tools/phase_a/check_migration_parity.py:52–60, 80–85` | [G012](#g012) |
| [Part A line 1127](Muses-Architecture-Implementation-Plan.md#L1143) · category 12 | `tools/phase_a/migration_policy_allowlist.txt:15–17` | [G012](#g012) |
| [Part A line 1128](Muses-Architecture-Implementation-Plan.md#L1144) · category 12 | `S/Bootstrap/configure.swift:93–127` | [A007](#a007), [A011](#a011), [G012](#g012) |
| [Part A line 1136](Muses-Architecture-Implementation-Plan.md#L1152) · category 12 | `tools/phase_a/phase_a_policy.py:43–82` | [G011](#g011) |
| [Part A line 1137](Muses-Architecture-Implementation-Plan.md#L1153) · category 12 | `tools/phase_a/phase_a_status_dashboard.py:19, 43–46` | [G011](#g011) |
| [Part A line 1138](Muses-Architecture-Implementation-Plan.md#L1154) · category 12 | `tools/phase_a/generate_convergence_report.py:20–22` | [G011](#g011) |
| [Part A line 1139](Muses-Architecture-Implementation-Plan.md#L1155) · category 12 | `tools/phase_a/run_phase_a_session.py:26–28, 55–94` | [G011](#g011), [G012](#g012) |
| [Part A line 1140](Muses-Architecture-Implementation-Plan.md#L1156) · category 12 | `tools/phase_a/check_auth_checklist_integrity.py:395–400` | [G011](#g011) |
| [Part A line 1141](Muses-Architecture-Implementation-Plan.md#L1157) · category 12 | `tools/observability/phase_closure_contract.py:9` | [G011](#g011) |
| [Part A line 1142](Muses-Architecture-Implementation-Plan.md#L1158) · category 12 | `tools/observability/check_phase_manifest_reconciliation.py:41` | [G011](#g011) |
| [Part A line 1143](Muses-Architecture-Implementation-Plan.md#L1159) · category 12 | `tools/observability/check_phase_evidence_expectations.py:28, 91, 125` | [G011](#g011) |
| [Part A line 1144](Muses-Architecture-Implementation-Plan.md#L1160) · category 12 | `tools/observability/render_phase_closure_report.py:18` | [G011](#g011) |
| [Part A line 1145](Muses-Architecture-Implementation-Plan.md#L1161) · category 12 | `tools/observability/phase_closure_rules.py:73` | [G011](#g011) |
| [Part A line 1146](Muses-Architecture-Implementation-Plan.md#L1162) · category 12 | `.github/workflows/ci.yml:73–76` | [G011](#g011) |
| [Part A line 1147](Muses-Architecture-Implementation-Plan.md#L1163) · category 12 | `tools/phase_a/README.md:27–28, 60, 153, 218` | [G011](#g011) |
| [Part A line 1148](Muses-Architecture-Implementation-Plan.md#L1164) · category 12 | `docs/architecture/structural-architecture-roadmap.md:136–141, 184–189` | [G011](#g011) |
| [Part A line 1149](Muses-Architecture-Implementation-Plan.md#L1165) · category 12 | `tools/observability/tests/test_phase_closure_tools.py:15` | [G011](#g011) |
| [Part A line 1150](Muses-Architecture-Implementation-Plan.md#L1166) · category 12 | `tools/observability/tests/test_phase_closure_assessment.py:15` | [G011](#g011) |
| [Part A line 1166](Muses-Architecture-Implementation-Plan.md#L1182) · category 12 | `ios-app/Muses3.xcodeproj/project.pbxproj:191–199, 232–255, 287–289, 435–465, 469–499` | [G013](#g013) |
| [Part A line 1167](Muses-Architecture-Implementation-Plan.md#L1183) · category 12 | `ios-app/Muses3/Tests/Unit/TelemetryDeliveryConfigurationTests.swift:1–38` | [G013](#g013) |
| [Part A line 1169](Muses-Architecture-Implementation-Plan.md#L1185) · category 12 | `.github/workflows/ci.yml:5–8, 78–98` | [A011](#a011), [G013](#g013) |
| [Part A line 1170](Muses-Architecture-Implementation-Plan.md#L1186) · category 12 | `.github/workflows/phase-a-guardrails.yml:5–26` | [G012](#g012), [G013](#g013) |
| [Part A line 1189](Muses-Architecture-Implementation-Plan.md#L1205) · category 12 | `docs/architecture/module-dependency-graph.md:6–37, 43–70` | [G014](#g014) |
| [Part A line 1190](Muses-Architecture-Implementation-Plan.md#L1206) · category 12 | `profile_system_build_plan.md:359–377, 1297–1307, 1504–1512` | [G014](#g014) |
| [Part A line 1191](Muses-Architecture-Implementation-Plan.md#L1207) · category 12 | `I/Domain/Base/BaseInteractor.swift:3–10` | [G014](#g014) |
| [Part A line 1192](Muses-Architecture-Implementation-Plan.md#L1208) · category 12 | `profile_system_build_plan.md:438–457` | [G014](#g014) |
| [Part A line 1193](Muses-Architecture-Implementation-Plan.md#L1209) · category 12 | `S/Modules/SharedDomain/Repositories/UserRepository.swift:5–15; FluentUserRepository.swift:4–35` | [G014](#g014) |
| [Part A line 1194](Muses-Architecture-Implementation-Plan.md#L1210) · category 12 | `profile_system_build_plan.md:780–1217, 1362–1414` | [G014](#g014), [P006](#p006) |
| [Part A line 1195](Muses-Architecture-Implementation-Plan.md#L1211) · category 12 | `docs/auth/AUTH_IMPLEMENTATION_CHECKLIST.md:5–11, 60–74, 87–92` | [G014](#g014) |
| [Part A line 1196](Muses-Architecture-Implementation-Plan.md#L1212) · category 12 | `docs/ai/ai-feature-delivery-framework.md:165–176` | [G014](#g014) |
| [Part A line 1197](Muses-Architecture-Implementation-Plan.md#L1213) · category 12 | `docs/plans/profile_system_build_plan_detailed.txt:185–321, 515–567` | [G014](#g014) |
| [Part A line 1201](Muses-Architecture-Implementation-Plan.md#L1217) · category 12 | `RedisRuntimeClient.swift:1–1054` | [G014](#g014) |

<a id="validation-and-limits"></a>
## Validation and limits

- **Preservation:** Part A's body is copied without abridgment into document one; a byte-equality check against the saved response copy passed. Its SHA-256 is `f4ce7d768680b0b095c0e06a027a4469217e94689c691aa07dae262c98a371b9`. Part B exactly retains the expanded source-review notes. The subsequent corrections are in this document rather than silently rewriting the preserved response.
- **Dependency coverage:** 84 named impact records cover all twelve categories. The coverage appendix has 345 source-mention rows, every row linked to at least one concrete impact chain; no extracted row remains unmapped.
- **Coordinates:** all 773 origin/dependency coordinates across 260 source paths were checked for file existence and in-file start/end bounds at the pinned snapshot. The appendix's shorthand belongs to the preserved response, while detailed records carry checked full paths.
- **Integrity:** record IDs are unique, cross-record references and local document links are checked, and all source anchors use the same immutable commit. This validates document references; it does not prove arbitrary call-graph completeness or future compilation.
- **Actual review:** repository-wide symbol searches, concrete protocol/conformer and call-site inspection, current DTO/model/CodingKeys inspection, constructor/route tracing, and inspection of existing project/test/workflow/tooling definitions. The unchanged remote default-branch source was verified before document publication.
- **Not executed:** no app fix, Swift/Xcode build, database migration, provider deployment, live bucket-policy check, permission rollout, installed-client compatibility test or runtime concurrency/penetration test. Each record states the verification needed for its proposed change. Available static document validation is not described as application test success.
- **External unknowns:** installed app versions, production datasets/duplicates, existing credentials/family associations, object provider metadata/policies, operator clients and App Store/AASA deployment must be inventoried during the stated rollout. The document never assumes that a clean compile makes these safe.
- **Boundary of “all”:** all identified plan blocks are mapped to the current source dependencies found in this review. Reflection, external consumers, platform scheduling and unobserved production data prevent an honest guarantee that no other dependency can exist. Re-run symbol/caller/serializer/schema checks when an implementation changes signatures or the baseline advances.

## Implementation review checklist for each mapped change

1. Start from the origin and all linked records, including overlapping categories.
2. Confirm exact property names, argument labels, generic constraints, optionality, enum cases/raw values, Codable keys, collection/DB names and actor isolation against the current baseline.
3. Change producer, protocol, concrete conformers, direct callers, transitive consumers, DI and exhaustive switches together or through an explicit compatible adapter.
4. Test old/new wire and persisted fixtures; document minimum-version and unknown-value behavior. Do not default invalid identity/authorization to success.
5. Apply forward schema/data changes using expand → compatible writes → proven backfill → enforcement → old-reader removal. Declare rollback limits for credentials, permissions and immutable media.
6. Exercise both intended success and each stated failure-if-edited-alone, including lost responses, cancellation/account replacement and post-commit failure.
7. Verify the actual UI/root/route/middleware journey and fresh persisted state, then link executed evidence to its existing slice ledger.
8. Keep inactive features inactive until their owning journey is selected. Do not activate empty scaffolds or broad infrastructure as a side effect of a shared-helper repair.
