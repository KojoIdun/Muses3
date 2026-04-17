# Muses3 Profile System — Implementation Plan & Backend Systems Reference

**Status:** Production implementation plan with comprehensive backend systems mapping  
**Version:** Merged from detailed_v2.txt + Critical Systems Analysis + Critical File Review (April 2026)  
**Last Updated:** April 2026

---

## Table of Contents

1. [Core Architecture Principles](#core-architecture-principles)
2. [Critical Backend Systems to Remember](#critical-backend-systems-to-remember)
3. [Critical File Review Insights](#critical-file-review-insights)
4. [IDOR Security Defense & ProfileProjectionAssembler](#idor-security-defense--profileprojectionassembler)
5. [Data Model & Schema](#data-model--schema)
6. [Implementation Phases 0-10](#implementation-phases-0-10)
7. [Phase Execution Checklist](#phase-execution-checklist)
8. [Completion Gate](#completion-gate)

---

## Core Architecture Principles

### Profile as a Projection System

The profile is **not** a single database table with fixed visibility rules. Instead:

- **Single underlying user data** (name, bio, photo, account type, verification status, location, etc.)
- **Multiple viewer modes** determine what subset of that data is visible and editable
- **Server-side projection** assembles the correct response shape for each viewer

### The Six Viewer Modes

| Mode | Viewer | Visibility | Edit Access |
|------|--------|------------|-------------|
| **Owner** | User viewing their own profile | All fields including private metrics | Full edit capability |
| **Public** | Another user viewing a public profile | Public fields only (no metrics, no DMs button for everyone) | None |
| **Private** | Viewer not approved to follow a private account | Minimal data (name, photo, joined date) | None |
| **Blocked** | Viewer blocked by target | Minimal data (name, photo, joined date) | None |
| **Admin** | System admin viewing for moderation | Public + moderation metadata + ban status | Admin actions only |
| **Unavailable** | Target user deleted/suspended/banned | Empty state message | None |

### Critical Structural Rule: Foreign Key, Not Duplication

```
❌ WRONG: Profile table with columns for every user field
✅ RIGHT: Profile table with user_id FK → Project from users + profile tables
```

The `Profile` model should **reference** `User` by foreign key. A service resolves the projection by:
1. Fetching the user record
2. Fetching the profile-specific record (preferences, visibility settings)
3. Resolving relationship state (follow, block, mute)
4. Applying visibility policy per the viewer role
5. Returning the correct DTO

This prevents data duplication, keeps the source of truth in `users` table, and makes future schema changes simpler.

### No Profile Header Image

The earlier concept of a separate header/banner image has been removed. Profile image (avatar) lives on `users.profile_photo_key`.

### Tab Order is Canonical

Seven tabs in this exact order:
1. Showcase
2. Collections
3. Creator Shop
4. Moodboard
5. Posts
6. Reposts
7. Likes

Tab visibility and order are customizable per user via `ProfileTabPreference` — stored server-side so it's consistent across sessions.

### Edit Profile is a Routing Gateway

Edit profile (top-right owner icon) is not a giant form. It's a hub with three entry points:

1. **Identity editing** — display name, bio, profile photo
2. **Moodboard editing** — entry into moodboard subsystem
3. **Creator shop management** — entry into commerce subsystem

Each subsystem owns its own editing logic. Profile just provides the entry doors.

---

## Critical Backend Systems to Remember

These systems are **already built** and must be wired into profile as you implement:

### 1. User Model & Encrypted PII (`Modules/Auth/Models/User.swift`)

**Fields currently on the model (all fields profile header needs):**

| Field | Type | Notes |
|-------|------|-------|
| `username` | `String` | Required, unique |
| `displayName` | `String?` | Profile header display name |
| `profilePhotoKey` | `String?` | S3 key — must be resolved to a signed URL before leaving the server |
| `accountType` | `String?` | Raw string — constrain to valid types at the API layer |
| `fashionInterestsJSON` | `String?` | **Raw serialized JSON string** — deserialize in the profile service, not a structured array |
| `locationCountryCode` | `String?` | Use `locationCountryCodeEncrypted` in DTOs |
| `email` / `phone` | `String?` | Use `emailEncrypted` / `phoneEncrypted` variants in DTOs |
| `createdAt` | `Date?` | Projected as `joined_at` on the profile — no extra column needed |
| `guidelinesVersionAccepted` | `String?` | Profile audit use |

**Missing columns that need migrations (do not exist yet):**
- `bio` — user bio for the profile header
- `deleted_at` — soft delete
- `is_banned`, `is_hidden` — moderation state
- `moderation_status`, `restriction_reason_code`, `restriction_expires_at`
- `verified_at` — powers the verification badge
- `account_status` — active/deactivated/banned/deleted
- `updated_at`

**Critical compile-time rule:** `User` deliberately does **not** conform to `Content`. This means you can never accidentally return a raw `User` from a controller — it's a compile-time safety net. All profile DTOs must be separate `Codable` structs.

**Critical rule:** When you expose any contact or location data on the profile, route through encrypted variants (`email_encrypted`, `phone_encrypted`, `location_country_code_encrypted`, etc.). Never expose raw PII in DTOs.

**Action:** Your `ProfileService` must resolve all user fields (encrypted or not) from this single source of truth. Don't duplicate them into a separate `profiles` table.

---

### 2. Storage/S3 Key Resolution (`Infrastructure/Storage/`)

**What's already there:** S3 integration for media uploads, signed URL generation.

**What you need:** 
- `profile_photo_key` is stored on the user row
- Your `ProfileHeaderDTO` must resolve this to a signed URL via the existing storage system, not return the raw key
- Image upload during edit profile routes through the media pipeline

---

### 3. JWT + AuthGuardMiddleware (`Core/Security/JWTManager.swift`)

**What's already there:**
- JWT token validation on protected routes using **HS256 (symmetric HMAC-SHA256)** — not RS256
- `AuthGuardMiddleware` enforces authentication on guarded endpoints
- Session management with refresh token rotation
- Key rotation via `previousSecretsByKeyID` — zero-downtime rotation works without any profile-specific code
- Clock skew tolerance of **30 seconds** — if you see timing-related 401s in dev, this is why

**Every access token contains these claims:**
```swift
struct AccessTokenClaims {
    let sub: String     // userID — use this to determine owner mode
    let sid: String     // sessionID
    let iss: String     // issuer
    let aud: String     // audience
    let iat: Int        // issued at (unix)
    let exp: Int        // expires at (unix)
    let scope: [String] // role scopes — admin check lives here
    let ver: Int        // token version
}
```

**What you need:**
- Public profile routes (`GET /profiles/:userID`) are unauthenticated-accessible — server must handle absent JWT gracefully
- Owner/edit routes require `AuthGuardMiddleware`
- Admin routes require admin role check on `claims.scope` on top of auth
- Owner mode: compare `claims.sub` (the verified viewer identity) against the requested profile's `userID`
- Admin check: inspect `claims.scope` for the admin scope value before serving admin projection

---

### 4. Rate Limiting (`GlobalRateLimitMiddleware`, `AuthRateLimitMiddleware`)

**What's already there:** Per-endpoint and global rate limiting backed by Redis.

**What you need:**
- Profile endpoints that are public-facing (especially username lookup) need aggressive rate limiting
- Scrapers will hammer profile list/search endpoints — apply `GlobalRateLimitMiddleware` with conservative policies

---

### 5. Audit Logging (`Modules/Compliance/`)

**What's already there:** `audit_logs` table and infrastructure for recording sensitive state changes.

**What you need:**
- Any edit to profile fields (bio, links, display name, visibility settings) emits an audit record
- Ban/unban actions emit moderation audit records
- All admin actions on the profile trigger audit entries

---

### 6. Telemetry Catalog (`GeneratedObservabilityCatalog`)

**What's already there:** Structured event schema system with centralized event registration.

**What you need:**
- Register profile events at implementation time, not bolted on after:
  - `profile_viewed` (viewer role, target user, context)
  - `profile_edited` (editor, changed fields)
  - `follow_clicked`, `friend_request_sent`, `message_opened`, `report_submitted`
  - `user_banned`, `user_unbanned`
- Tab load events for each of the 7 tabs
- Failure/retry events for profile operations

---

### 7. Relationship State (`Domain/Relationships/`)

**What's already there:** Domain models for follow, block, mute, friend states (stubbed on iOS).

**What you need:**
- These models determine viewer mode: if viewer is blocked, show restricted mode
- `RelationshipState` must be resolved server-side before constructing the profile DTO
- Client applies these policies before rendering UI

**Critical:** Never trust a client claim about relationship state. Always resolve from server on profile fetch.

---

### 8. Visibility Policies (`Domain/Visibility/`)

**What's already there:** Stubbed visibility policy models on iOS.

**What you need:**
- Both server **and iOS** must enforce the same visibility rules
- Server DTOs only include fields the viewer is entitled to see
- iOS `ProfileFieldVisibilityPolicy` applies the same rules again (defense in depth)
- **Never leak friend count or user score to public/restricted viewers**

---

### 9. Moderation Module (`Modules/Moderation/`)

**What's already there:** Infrastructure for content reports and moderation actions.

**What you need:**
- Profile report actions route into the existing moderation system
- Block/mute actions are relationship graph mutations, not profile-specific
- Admin actions (ban, unban) are moderation operations, not profile-specific

**Critical:** Don't create parallel moderation data paths. Use the shared moderation module.

---

### 10. RealtimeBackbone (`Infrastructure/RealtimeBackbone/`)

**What's already there:** WebSocket infrastructure for real-time updates (stubbed on iOS).

**What you need:**
- Follow/friend relationship changes propagate in real-time
- Profile edits are reflected in real-time for viewers who have the profile open
- Notification events trigger realtime updates

---

### 11. ProfileTabPreference Migration & Table

**What's already there:** Stubbed migration file `CreateProfileTabPreference.swift`.

**What you need:**
- Implement this migration fully — it backs user-customizable tab ordering
- Table schema: `(user_id, tab_key, position, is_enabled)`
- Don't skip this when implementing tabs

---

### 12. Encrypted Field Strategy

**Pattern:** For all PII/sensitive data, follow the pattern established by the auth module:

```swift
// User table
email: String?
email_encrypted: String?  // Use this in responses

phone: String?
phone_encrypted: String?  // Use this in responses
```

**Rule:** DTO response includes the `_encrypted` variant. Client can decrypt if it has the decryption key. Raw fields never leave the server.

---

## Critical File Review Insights

Confirmed facts from direct file inspection. These correct or add precision to earlier analysis.

---

### configure.swift — Server Bootstrap

- Middleware is global and registered in order. Profile routes pick up the right middleware via **route groups** — you do not touch `configure.swift` for individual profile routes.
- Migration registration is **append-only**. New profile migrations go at the end of the list, never inserted between existing ones.
- `registerServices(app)` is the single hook for adding profile service registrations. Inspect how that function is implemented before touching it.
- `try routes(app)` is where profile routes mount. Profile gets its own sub-function called from there.
- **JWT correction from earlier analysis:** JWT uses **HS256 (symmetric HMAC-SHA256)**, not RS256 (asymmetric). Confirmed from `JWTManager.swift`. Keep this in mind for token verification in profile-adjacent middleware.

---

### AppRoute.swift — iOS Navigation Model

- `profile(userID: UserID)` **already exists** as a single case. This is intentional and correct.
- You do **not** need separate cases for `ownerProfile`, `publicProfile`, or `restrictedProfile`. The route carries only a `userID`. `ProfileRouteResolver` resolves the mode after navigation, based on session state and relationship state.
- **Phase 1 additions:** Add edit profile entry cases — `editProfile(userID: UserID)` and `editProfileSection(section: EditProfileSection)` — following the naming convention established by existing signup routes.
- `AppRoute` is `Hashable + Sendable` and lives in Foundation only (no SwiftUI). Keep it that way.

---

### APIClient.swift — The Networking Protocol

**Pattern to follow for profile:**
- One method per endpoint
- DTO-typed: `func fetchProfile(userID: UUID) async throws -> ProfileResponseDTO`
- The concrete implementation (`VaporAPIClient`) is separate from this protocol — add the method to the protocol here, implement it in `VaporAPIClient`
- For any call that might happen during session teardown, accept an explicit token parameter rather than reading from the keychain (see `logout(bearerToken: String)` as reference)

**Methods to add to this protocol:**
```swift
func fetchProfile(userID: UUID) async throws -> ProfileResponseDTO
func updateProfileIdentity(_ request: UpdateProfileIdentityRequestDTO) async throws -> UpdateProfileIdentityResponseDTO
func fetchProfileTab(_ request: ProfileTabRequestDTO) async throws -> ProfileTabResponseDTO
func followUser(_ request: FollowRequestDTO) async throws -> RelationshipActionResponseDTO
func unfollowUser(_ request: UnfollowRequestDTO) async throws -> RelationshipActionResponseDTO
// additional relationship mutations as needed
```

---

### Networking Architecture — Working Pattern vs. Abandoned Stubs

**The working pattern (use this):**

Each feature gets its own slim protocol + `VaporAPIClient` extension in a separate file:

```
Infrastructure/Networking/
  APIClient.swift                     ← Root protocol (feature protocols inherit from this or stand alone)
  ProfileAPIClient.swift              ← ProfileAPIClient protocol (already exists)
  VaporAPIClient+Profile.swift        ← Conformance + implementation
  VaporAPIClient+Auth.swift           ← Same pattern for auth
```

This is correct. Each interactor depends on its slim feature protocol (e.g., `any ProfileAPIClient`), not the fat concrete class. Mocking, testing, and extension all work per-feature.

**Abandoned stubs — DELETE THESE, do not reference as patterns:**

The following files are permanently empty stubs from an abstraction layer that was never built. They are misleading dead weight:

- `Infrastructure/Networking/Core/APIRequest.swift` — empty
- `Infrastructure/Networking/Core/RequestBuilder.swift` — empty
- `Infrastructure/Networking/Core/ResponseDecoder.swift` — empty
- `Infrastructure/Networking/Core/HTTPMethod.swift` — empty
- `Infrastructure/Networking/Auth/AuthAPIClient.swift` — empty stub
- `Infrastructure/Networking/Auth/AuthRequestFactory.swift` — empty stub
- `Infrastructure/Networking/Auth/AuthResponseMapper.swift` — empty stub
- `Infrastructure/Networking/Auth/Endpoints/` — all 7 files are empty stubs

**These files have been deleted.** Do not recreate them. Do not follow them as patterns. The working pattern is protocol-per-feature + VaporAPIClient extension, as described above.

---

### BasePresenter & BaseInteractor — Required for All New VIPER Files

**`BasePresenter`** lives at `Domain/Base/BasePresenter.swift`. All new presenters must inherit from it:

```swift
@MainActor
final class ProfileOwnerPresenter: BasePresenter { ... }  // ✅ correct
```

Never write `class MyPresenter: ObservableObject` directly — `BasePresenter` already conforms and adds shared lifecycle/state.

**`BaseInteractor`** lives at `Domain/Base/BaseInteractor.swift`. All new interactors must inherit from it:

```swift
final class ProfileOwnerInteractor: BaseInteractor { ... }  // ✅ correct
```

**Known gap:** `ProfileOwnerInteractor` currently does NOT inherit from `BaseInteractor` — it's a plain `final class`. This must be closed when the interactor is fleshed out in Phase 4.

Every interactor and presenter listed in Phases 3, 4, 5, 6, 7, and 8 must follow this inheritance pattern. Note it explicitly in each phase's file list.

---

### Profile Cache Staleness & Background Refresh

Identity fields (name, photo, bio) and social counts (followers, following, friends, score) have radically different staleness tolerances. **They must not be treated as one.**

**Identity fields** — change rarely (only when user explicitly edits them):
- Safe to cache for up to 15 minutes
- **Hard ceiling: S3 pre-signed URL lifetime.** Cache TTL must be shorter than the signing window or you'll serve expired photo URLs that 403. Keep TTL ≤ 15 min.
- `CacheKey.TTL.userProfile` is currently 3,600 s (1 hour) — **reduce to 900 s (15 min)** when implementing profile caching.

**Counts** — change constantly from other users' actions (someone follows the user while they're looking at their own profile):
- You cannot know from the client that a count changed.
- Do **not** try to invalidate counts from the client side based on own actions.
- Background refresh is the right mechanism.

**Background refresh pattern (what Instagram/Twitter do):**

```
1. View appears → serve cached data immediately (instant render, no blank loading)
2. In parallel → fire background network request
3. Response returns → if data changed, transition: .refreshing(old) → .loaded(new)
4. UI updates silently — user sees their profile in ≤1 frame, counts update a second later
5. Pull-to-refresh still works as explicit user-triggered refresh (same code path)
```

The cache is purely for eliminating the blank loading state, not for keeping counts accurate.

**One additional invalidation trigger:** after the user performs a social action (follows someone, accepts a friend request), immediately fire a profile background refresh so their own following/friend count updates without waiting for the next natural refresh cycle. This is only for the **user's own** counts — you cannot know when *other* users follow them, and you don't need to. That's the background refresh's job.

---

### ProfileProjectionAssembler — Owner Endpoint Clarification

The owner endpoint (`GET /profiles/{userID}/owner`) is owner-exclusive — the server verifies `jwt.sub == requested userID` and returns 403 on mismatch. So the mode decision logic at the controller level isn't needed.

**But the `ProfileProjectionAssembler` still matters for two reasons:**

1. **Consistency:** The owner endpoint still performs projection — it's just a trivially determined one. The assembler for an owner request verifies `viewerID == targetID` and assembles the owner shape. When you build `GET /profiles/{userID}` (the general endpoint other users hit), you just add mode logic to the same assembler. You don't build two separate assembly systems.

2. **Field separation enforcement:** The owner endpoint returns fields that must not appear in the public projection (friend counts, score progress, bio, etc.). The assembler is what enforces this separation. Without it, "what goes in owner vs public" is scattered across controllers.

**Practical sequencing:** You don't need to build the full assembler before the owner endpoint works — the owner endpoint works right now because the server verifies identity and returns owner fields. Phase 2 becomes critical the moment you build `GET /profiles/{userID}` for other users. **Phase 2 can be deferred until you start the public profile viewer.**

---

### AppConfig Extensions — Profile Config Goes Here

Server-side profile configuration (photo upload size limits, signed URL TTL, etc.) goes in a new extension file, not the main `AppConfig.swift`:

```
Core/Config/AppConfig+Profile.swift   ← profile-specific config constants
```

Follow the existing pattern: `AppConfig+Auth.swift`, `AppConfig+RateLimit.swift`, `AppConfig+Storage.swift` are all separate extension files. Profile gets the same treatment.

---

### Repository Pattern — Server Data Access

Server data access for profile must follow the Repository pattern established by `FluentUserRepository`:

```
Modules/Profile/
  Persistence/
    ProfileRepository.swift          ← protocol: fetch, save, delete
    FluentProfileRepository.swift    ← Fluent implementation
```

A `ProfileRepository` protocol sits between the service and Fluent. Services depend on the protocol, not the Fluent implementation directly. This mirrors `FluentUserRepository` in the Auth module.

---

### Module Dependency Graph — Authoritative Reference

`docs/architecture/module-dependency-graph.md` is the canonical source for module dependency relationships. Profile's position is already documented there (Auth ↔ Profiles).

Phase 0 should reference this document before adding any module imports. Do not introduce circular dependencies that contradict the graph.

---

### SessionManager.swift — Viewer Identity on iOS

**What profile needs from this:**
- `sessionManager.session?.userID` — compare against the target profile's `userID` to determine owner mode
- `sessionManager.isAuthenticated` — gates edit/action endpoints
- `sessionManager.forceSignOutAfterAuthFailure` — called **automatically** by the networking pipeline on repeated 401s. Profile interactors do **not** need to handle this; don't add redundant session teardown logic.

**Concurrency note:** `SessionManager` is `@MainActor`. Profile interactor initialization that reads `session?.userID` must either run on the main actor or capture the `userID` value at startup before going async.

---

### Features/Authentication/ — The VIPER Blueprint

This is the exact architecture to replicate for profile. Key patterns:

**File organization (follow this exactly):**
```
Profiles/
  Core/                   ← ProfileMode, ProfileTab, ProfileRoute, ProfileRouteResolver
  Services/               ← ProfileInteractor, ProfilePresenter, ProfileService
    ProfileInteractor.swift
    ProfileInteractor+Actions.swift   ← relationship mutations
    ProfileInteractor+Tabs.swift      ← tab loading
    ProfilePresenter.swift
    ProfilePresenter+Header.swift
    ProfilePresenter+Tabs.swift
  Views/                  ← Profile view variants for each viewer mode
    ProfileOwnerView/     ← Owner-specific profile view
    ProfilePublicView/    ← Public profile view
    ProfileBlockedView/   ← Viewer is blocked by target
    ProfilePrivateView/   ← Target has private account without follow approval
    ProfileAdminView/     ← Admin moderation view
    ProfileUnavailableView/ ← Target deleted/suspended/banned
  ProfileTabs/            ← One folder per tab
    ShowcaseTab/
    CollectionsTab/
    CreatorShopTab/
    MoodboardTab/
    PostsTab/
    RepostsTab/
    LikesTab/
  Components/             ← Reusable components (header, action bar, stats strip, etc.)
  EditCreatorShop/        ← Entry point to creator shop editing subsystem (managed by Commerce)
  EditMoodBoard/          ← Entry point to moodboard editing subsystem (managed by Moodboard)
  Policies/               ← field visibility, action policy
```

Split large files by concern using extensions (`+Actions`, `+Tabs`, etc.) — the Auth module's `SignupInteractor+Password.swift` / `SignupInteractor+Username.swift` pattern demonstrates this.

---

## IDOR Security Defense & ProfileProjectionAssembler

### The Attack

IDOR (Insecure Direct Object Reference) is the primary security threat on profile endpoints:

```
Attacker is authenticated as UserA.
Normal request:  GET /profiles/userA-UUID  →  JWT sub = userA-UUID → owner mode
Attack request:  GET /profiles/userB-UUID  →  JWT sub = userA-UUID → should be public mode
                                               but attacker hopes server returns owner mode
```

The attacker cannot forge the JWT (signature would fail), but they can freely change the URL parameter. The vulnerability exists if the server uses the URL parameter to determine the projection mode instead of deriving it server-side.

---

### The Defense: Server Derives Mode, Never Trusts It

**The rule:** The server never accepts a viewer mode from the client. It derives it entirely from `(jwt.sub, requested profile ID, relationship state)` — all sourced server-side.

`ProfileProjectionAssembler` does this in one place:

```
1. Extract viewer identity  → from validated JWT `sub` claim (tamper-proof)
2. Extract target identity  → from URL path parameter (resolve to DB record)
3. Query relationship state → from DB (block, follow, private account status)
4. Derive the mode          → server logic only, no client input accepted
5. Assemble the DTO         → only safe fields for that mode
```

The client **never** passes a mode. No `?mode=owner`, no body field, nothing. Any such parameter is ignored or rejected.

---

### Why the JWT Makes This Work

JWT middleware validates the HS256 signature against the server secret before the request reaches any controller. If a single bit of the token is modified — including the `sub` claim — the signature check fails and the request gets a 401.

The server therefore has a cryptographically verified `viewerID`. The attacker cannot change their `sub` to impersonate another user without knowing the server secret.

The mode derivation then becomes:

```swift
// Inside ProfileProjectionAssembler
let viewerID = UUID(string: jwtClaims.sub)    // Who the server knows you are
let targetID = resolvedProfile.userID          // Whose profile was requested

let mode: ProfileMode
if viewerID == targetID {
    mode = .owner
} else if isAdmin(jwtClaims) {
    mode = .admin
} else if isBlocked(viewerID, by: targetID) || isPrivateAndNotApproved(targetID, viewer: viewerID) {
    mode = .restricted
} else {
    mode = .public_
}
```

The attacker sends `GET /profiles/victimUUID` with their own valid JWT. The server extracts `sub = attackerUUID`, sees `attackerUUID ≠ victimUUID`, and returns the public projection. The owner projection is never assembled.

---

### Defense in Depth: DTO Shapes as the Second Gate

Even if mode derivation had a bug, the public projection DTO simply does not contain private fields. There is no `friendCount`, no `locationCity`, no `email` in `PublicProfileResponseDTO`. There is nothing to leak even if the wrong mode were applied, because the data is not in the response shape.

| Layer | Enforcement |
|-------|-------------|
| JWT middleware | Validates HS256 signature — viewer identity is tamper-proof |
| Route group | Owner/edit routes require `AuthGuardMiddleware` — unauthenticated callers can't reach the assembler on protected routes |
| `ProfileProjectionAssembler` | Derives mode from `(jwtSub, targetID, relationship state)` — mode is never accepted from client |
| DTO shapes | Public DTO has no private fields — even if mode logic fails, private data has no transport path |
| Edit/action endpoints | Explicitly verify `jwtSub == pathUserID` before processing — 403 if mismatch |

---

### Edit Endpoint Ownership Check (Non-Negotiable)

Any write endpoint (`PATCH /profiles/:userID/identity`) must perform an ownership check **before any other logic**:

```swift
// ProfileEditingController
func updateIdentity(req: Request) async throws -> Response {
    let jwtSub   = try req.jwtClaims().sub                              // Verified viewer
    let targetID = try req.parameters.require("userID", as: UUID.self)

    guard jwtSub == targetID else {
        throw Abort(.forbidden)  // Hard stop — not negotiable
    }

    // Only now proceed to editing logic
    return try await editingService.applyIdentityEdit(userID: targetID, req: req)
}
```

`ProfileProjectionAssembler` handles read projection. The edit controller handles write authorization. Both check the same invariant: `jwtSub == targetID` for any owner operation.

---

### ProfileProjectionAssembler — Required Method Signature

This signature makes IDOR impossible at the call site:

```swift
func assemble(
    viewerID: UUID?,       // nil for unauthenticated — no mode parameter accepted
    targetUserID: UUID,
    db: Database
) async throws -> ProfileProjectionResult
```

There is no `mode` parameter. Mode is derived internally. Callers cannot inject a mode.

---

## Data Model & Schema

### Core Profile Tables

#### `profiles` (new)

```sql
CREATE TABLE profiles (
  id UUID PRIMARY KEY,
  user_id UUID UNIQUE NOT NULL REFERENCES users(id),
  visibility_mode TEXT NOT NULL DEFAULT 'public',  -- 'public' | 'private'
  is_searchable BOOLEAN NOT NULL DEFAULT true,
  tab_order_json JSONB,  -- Serialized tab ordering
  projection_version INT DEFAULT 0,  -- Cache invalidation
  projection_cache_invalidated_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);
```

#### `profile_metrics` (new, owner/admin guarded)

```sql
CREATE TABLE profile_metrics (
  id UUID PRIMARY KEY,
  user_id UUID UNIQUE NOT NULL REFERENCES users(id),
  follower_count INT DEFAULT 0,
  following_count INT DEFAULT 0,
  friend_count INT DEFAULT 0,
  post_count INT DEFAULT 0,
  like_count INT DEFAULT 0,
  shop_item_count INT DEFAULT 0,
  moodboard_count INT DEFAULT 0,
  trust_score DECIMAL(5,2) DEFAULT 0.0,
  completion_score DECIMAL(5,2) DEFAULT 0.0,
  last_computed_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);
```

#### `profile_tab_preferences` (new)

```sql
CREATE TABLE profile_tab_preferences (
  id UUID PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES users(id),
  tab_key TEXT NOT NULL,  -- 'showcase' | 'collections' | 'creatorShop' | 'moodboard' | 'posts' | 'reposts' | 'likes'
  position INT,
  is_enabled BOOLEAN DEFAULT true,
  UNIQUE(user_id, tab_key),
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);
```

### Extend `users` Table

Add these columns:

```sql
ALTER TABLE users ADD COLUMN (
  bio TEXT NULL,
  deleted_at TIMESTAMPTZ NULL,
  is_banned BOOLEAN NOT NULL DEFAULT false,
  is_hidden BOOLEAN NOT NULL DEFAULT false,
  moderation_status TEXT DEFAULT 'clear',  -- 'clear' | 'under_review' | 'restricted' | 'suspended'
  restriction_reason_code TEXT NULL,
  restriction_expires_at TIMESTAMPTZ NULL,
  verified_at TIMESTAMPTZ NULL,
  account_status TEXT DEFAULT 'active',  -- 'active' | 'deactivated' | 'banned' | 'deleted'
  updated_at TIMESTAMPTZ NULL
);
```

### Relationship Graph Tables

```sql
-- Follow relationships
CREATE TABLE user_follows (
  id UUID PRIMARY KEY,
  follower_id UUID NOT NULL REFERENCES users(id),
  followee_id UUID NOT NULL REFERENCES users(id),
  created_at TIMESTAMPTZ DEFAULT now(),
  UNIQUE(follower_id, followee_id),
  CHECK (follower_id != followee_id)
);

-- Friend relationships
CREATE TABLE friendships (
  id UUID PRIMARY KEY,
  user_a_id UUID NOT NULL REFERENCES users(id),
  user_b_id UUID NOT NULL REFERENCES users(id),
  created_at TIMESTAMPTZ DEFAULT now(),
  UNIQUE(user_a_id, user_b_id),
  CHECK (user_a_id < user_b_id)  -- Enforce ordering for deduplication
);

-- Blocks
CREATE TABLE user_blocks (
  id UUID PRIMARY KEY,
  blocker_id UUID NOT NULL REFERENCES users(id),
  blocked_id UUID NOT NULL REFERENCES users(id),
  created_at TIMESTAMPTZ DEFAULT now(),
  UNIQUE(blocker_id, blocked_id),
  CHECK (blocker_id != blocked_id)
);

-- Mutes
CREATE TABLE user_mutes (
  id UUID PRIMARY KEY,
  muter_id UUID NOT NULL REFERENCES users(id),
  muted_id UUID NOT NULL REFERENCES users(id),
  created_at TIMESTAMPTZ DEFAULT now(),
  UNIQUE(muter_id, muted_id),
  CHECK (muter_id != muted_id)
);
```

### Moderation Tables

```sql
CREATE TABLE profile_reports (
  id UUID PRIMARY KEY,
  reporter_id UUID NOT NULL REFERENCES users(id),
  reported_user_id UUID NOT NULL REFERENCES users(id),
  reason TEXT NOT NULL,
  detail TEXT,
  status TEXT DEFAULT 'submitted',  -- 'submitted' | 'under_review' | 'resolved'
  admin_notes TEXT,
  resolved_at TIMESTAMPTZ,
  resolved_by_admin_id UUID REFERENCES users(id),
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE TABLE user_bans (
  id UUID PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES users(id),
  duration_hours INT,  -- NULL = permanent
  reason TEXT,
  banned_by_admin_id UUID NOT NULL REFERENCES users(id),
  banned_at TIMESTAMPTZ DEFAULT now(),
  expires_at TIMESTAMPTZ,
  revoked_at TIMESTAMPTZ,
  revoked_by_admin_id UUID REFERENCES users(id)
);
```

---

## Implementation Phases 0-10

### Phase 0 — Structural Prep & Folder Normalization

**Goal:** Create permanent profile system skeleton in the real architecture.

**Before writing any code:** Review `docs/architecture/module-dependency-graph.md`. Profile's module dependencies (Auth ↔ Profiles) are documented there. Do not introduce imports or dependencies that contradict the graph.

**Status:** ✅ COMPLETED — New folder structure created with Views, ProfileTabs, and VIPER hierarchy (April 16, 2026)

#### Client Tasks (COMPLETED)

**File/Folder Updates:**
- ✅ `Features/Profiles/` — Reorganized into Views, ProfileTabs, Services, Core, Components, Policies
- ✅ `Features/Profiles/Views/` — Created 6 separate view folders:
  - ProfileOwnerView/ (user viewing own profile)
  - ProfilePublicView/ (another user viewing public profile)
  - ProfileBlockedView/ (viewer is blocked by target)
  - ProfilePrivateView/ (target has private account without follow approval)
  - ProfileAdminView/ (admin viewing for moderation)
  - ProfileUnavailableView/ (target deleted/suspended/banned)
- ✅ `Features/Profiles/ProfileTabs/` — Consolidated all tab views:
  - ShowcaseTab/
  - CollectionsTab/
  - CreatorShopTab/
  - MoodboardTab/
  - PostsTab/
  - RepostsTab/
  - LikesTab/
- ✅ `Features/Profiles/EditCreatorShop/` — Created empty folder with .gitkeep for Commerce subsystem entry
- ✅ `Features/Profiles/EditMoodBoard/` — Created empty folder with .gitkeep for Moodboard subsystem entry
- ✅ `Features/Profiles/Core/` — Created for ProfileMode, ProfileTab, ProfileRoute enums
- ✅ `Features/Profiles/Services/` — Created for VIPER interactor, presenter, services
- ✅ `Features/Profiles/Components/` — Created for reusable UI components
- ✅ `Features/Profiles/Policies/` — Created for visibility and action policy enforcement
- ✅ Deleted `PublicProfile/` folder — Replaced with Views/ProfilePublicView
- ✅ Deleted `OwnerProfile/` folder — Replaced with Views/ProfileOwnerView
- ✅ Split `Restricted` view concept into two distinct modes:
  - **ProfileBlockedView** — when viewer is blocked by target
  - **ProfilePrivateView** — when target has private account without follow approval
- `Application/Navigation/Models/` — Add profile route cases to `AppRoute.swift`
- `Application/Navigation/Services/` — Profile routing resolution in `AppRouter.swift`, `AppCoordinator.swift`
- `Application/DependencyInjection/Assembly/Profiles/` — Create profile DI assembly
- `Application/MainTabs/` — Ensure profile tab integration
- `Domain/Relationships/` — Finalize relationship domain models (follow, friend, block, mute)
- `Domain/Visibility/` — Finalize visibility policy contracts

**New Files to Create:**
- `Features/Profiles/Core/ProfileMode.swift` — Enum with 6 cases:
  ```swift
  enum ProfileMode {
    case owner           // User viewing their own profile
    case public_         // Another user viewing a public profile  
    case blocked         // Viewer is blocked by target
    case private         // Target has private account without follow approval
    case admin           // System admin viewing for moderation
    case unavailable     // Target deleted/suspended/banned
  }
  ```
- `Features/Profiles/Core/ProfileTab.swift` — Enum with canonical tab order (Showcase, Collections, CreatorShop, Moodboard, Posts, Reposts, Likes)
- `Features/Profiles/Core/ProfileRoute.swift` — Internal profile routing targets
- `Features/Profiles/Core/EditProfileSection.swift` — Enum: identity, moodboard, creatorShop

#### Server Tasks

**Module Setup:**
- Create `Modules/Profile/` directory structure (Controllers, DTOs, Services, Models, Migrations, Domain)
- Register profile services in `Bootstrap/registerServices.swift`
- Mount profile routes in `Bootstrap/routes.swift`

**Crucial Detail:** Keep new work to ≤200 LOC per deliverable. Profile skeleton fits this constraint.

---

### Phase 1 — Navigation, Routing & App-Surface Wiring

**Goal:** Make profile a first-class route before feature internals are wired.

#### Client Files to Create/Update

- `Application/Navigation/Models/AppRoute.swift` — Add **edit profile cases only**: `editProfile(userID: UserID)` and `editProfileSection(section: EditProfileSection)`. **Do not add** separate `ownerProfile`, `publicProfile`, or `restrictedProfile` cases — the single existing `profile(userID:)` case is correct. Mode is resolved by `ProfileRouteResolver` at runtime.
- `Application/Navigation/Services/RouteGuard.swift` — Edit/admin access protection
- `Features/Profile/Routing/ProfileRouter.swift` — Feature-local navigation (edit, moodboard, shop entry)
- `Features/Profile/Routing/ProfileRouteResolver.swift` — Resolve (viewer, target) → mode
- `Application/MainTabs/MainTab.swift` — Profile tab integration if needed
- `Application/AppRoot/AppRootView.swift` — Root rendering for profile routes

#### Server Files to Create/Update

- `Modules/Profile/Controllers/ProfileController.swift` — GET endpoints
- `Modules/Profile/Controllers/ProfileEditingController.swift` — PATCH/POST endpoints
- `Bootstrap/routes.swift` — Mount profile routes with auth middleware
- Middleware — Enforce role/admin checks as needed

**Crucial Detail:** This phase is purely routing. No business logic, no projections, no content loading.

---

### Phase 2 — Domain Contracts & Projection Core

**Goal:** Build the projection logic that decides what data a viewer sees.

#### Client Files to Create

- `Features/Profiles/Policies/ProfileFieldVisibilityPolicy.swift` — Visibility decision logic
- `Features/Profiles/Policies/ProfileActionPolicy.swift` — Action availability logic
- `Features/Profiles/Models/ProfileProjection.swift` — Base projection shape
- `Features/Profiles/Models/OwnerProfileProjection.swift` — Owner-specific projection
- `Features/Profiles/Models/PublicProfileProjection.swift` — Public-safe projection
- `Features/Profiles/Models/BlockedProfileProjection.swift` — Viewer is blocked
- `Features/Profiles/Models/PrivateProfileProjection.swift` — Target is private, no approval
- `Features/Profiles/Models/AdminProfileProjection.swift` — Admin + moderation data
- `Features/Profiles/Models/UnavailableProfileProjection.swift` — Target deleted/suspended/banned
- `Features/Profiles/Models/ProfileViewState.swift` — Full render state for UI

**Critical:** `ProfileFieldVisibilityPolicy` is the anti-leak file. Owner-only/private fields are removed here before UI mapping.

#### Server Files to Create

- `Modules/Profile/Domain/ProfileViewContext.swift` — (viewer, target) context
- `Modules/Profile/Domain/ProfileVisibilityPolicy.swift` — Server truth for visibility
- `Modules/Profile/Domain/ProfileActionPolicy.swift` — Server truth for permissions
- `Modules/Profile/Domain/ProfileProjectionAssembler.swift` — **CRITICAL:** Central assembly of profile response
- `Modules/Profile/DTOs/ProfileResponseDTO.swift` — Response contract
- `Modules/Profile/DTOs/OwnerProfileResponseDTO.swift` — Owner-mode response shape
- `Modules/Profile/DTOs/PublicProfileResponseDTO.swift` — Public-mode response shape
- `Modules/Profile/DTOs/AdminProfileResponseDTO.swift` — Admin-mode response shape
- `Modules/Profile/DTOs/RestrictedProfileResponseDTO.swift` — Restricted-mode response shape
- `Modules/Profile/DTOs/ProfileHeaderDTO.swift` — Header payload (name, photo, bio, badges)
- `Modules/Profile/DTOs/ProfileStatsDTO.swift` — Stats payload (owner/admin guarded)
- `Modules/Profile/DTOs/ProfileActionAvailabilityDTO.swift` — Action flags
- `Modules/Profile/Persistence/ProfileRepository.swift` — Protocol: fetch, save, delete (sits between service and Fluent)
- `Modules/Profile/Persistence/FluentProfileRepository.swift` — Fluent implementation of ProfileRepository

**Crucial Detail:** `ProfileProjectionAssembler` is one of the most important server files. It joins user + profile + relationships + moderation state and assembles the correct response shape.

**Timing note:** Phase 2 is fully required before building `GET /profiles/{userID}` (the general endpoint other users hit). It can be deferred if you're only building the owner endpoint — the owner endpoint works without the full assembler because `jwt.sub == userID` is trivially verified by the server. Start Phase 2 when you begin the public profile viewer.

---

### Phase 3 — UI Shell & Component Layer

**Goal:** Build the actual profile surface from state adhering to VIPER architecture.

#### Client Files to Create

**Profile Views (one per viewer mode) — Located in `Features/Profiles/Views/`:**
- `Features/Profiles/Views/ProfileOwnerView/ProfileOwnerView.swift` — Owner viewing own profile with edit capability
- `Features/Profiles/Views/ProfilePublicView/ProfilePublicView.swift` — Public viewing public profile
- `Features/Profiles/Views/ProfileBlockedView/ProfileBlockedView.swift` — Viewer is blocked by target
- `Features/Profiles/Views/ProfilePrivateView/ProfilePrivateView.swift` — Target private account without follow approval
- `Features/Profiles/Views/ProfileAdminView/ProfileAdminView.swift` — Admin moderation view
- `Features/Profiles/Views/ProfileUnavailableView/ProfileUnavailableView.swift` — Target deleted/suspended/banned
- `Features/Profiles/Views/ProfileLoadingSkeletonView.swift` — Loading skeleton state
- `Features/Profiles/Views/EditProfileView.swift` — Edit hub with 3 sections (identity, moodboard, shop)

**Components — Located in `Features/Profiles/Components/`:**
- `Features/Profiles/Components/ProfileHeaderView.swift` — Photo, name, username, bio, badges, joined date
- `Features/Profiles/Components/ProfileActionBarView.swift` — Follow/friend/message/report/block/mute buttons
- `Features/Profiles/Components/ProfileStatsStripView.swift` — Visible stats only
- `Features/Profiles/Components/ProfileTabsView.swift` — Tab strip
- `Features/Profiles/Components/ProfileTopBarView.swift` — Top-right edit icon (owner only) or admin menu
- `Features/Profiles/Components/ProfileEmptyTabStateView.swift` — Empty state
- `Features/Profiles/Components/ProfileErrorStateView.swift` — Retryable error

**Tab Views — Located in `Features/Profiles/ProfileTabs/` (one per tab):**
- `Features/Profiles/ProfileTabs/ShowcaseTab/ShowcaseTabView.swift`
- `Features/Profiles/ProfileTabs/CollectionsTab/CollectionsTabView.swift`
- `Features/Profiles/ProfileTabs/CreatorShopTab/CreatorShopTabView.swift`
- `Features/Profiles/ProfileTabs/MoodboardTab/MoodboardTabView.swift`
- `Features/Profiles/ProfileTabs/PostsTab/PostsTabView.swift`
- `Features/Profiles/ProfileTabs/RepostsTab/RepostsTabView.swift`
- `Features/Profiles/ProfileTabs/LikesTab/LikesTabView.swift`

**Crucial Detail:** Views are declarative and render from state. Business logic does not drift into these files. Each view mode has its own folder for organization and future expansion.

**Architecture note:** Every presenter created in this phase must inherit from `BasePresenter` (`Domain/Base/BasePresenter.swift`). Do not declare presenters as `class MyPresenter: ObservableObject` — use `class MyPresenter: BasePresenter`. The base class already provides `@Published isLoading`, `bannerErrorText`, and shared lifecycle.

---

### Phase 4 — Presenter, Interactor, Service & DI Wiring

**Goal:** Turn the UI shell into a real VIPER feature module.

**Architecture requirements for ALL files in this phase:**
- Every new **presenter** must inherit from `BasePresenter` (`Domain/Base/BasePresenter.swift`)
- Every new **interactor** must inherit from `BaseInteractor` (`Domain/Base/BaseInteractor.swift`)
- `ProfileOwnerInteractor` currently does **not** inherit from `BaseInteractor` — close this gap in this phase

#### Client Files to Create

VIPER files are co-located with their view inside `Views/`, not in a top-level `Services/` folder. The correct location pattern (established by `ProfileOwnerView/`) is:

```
Features/Profiles/Views/ProfileOwnerView/
  ProfileOwnerView.swift
  ProfileOwnerPresenter.swift          ← already exists, inherits BasePresenter ✅
  ProfileOwnerInteractor.swift         ← already exists, missing BaseInteractor inheritance ❌
  ProfileOwnerViewState.swift
  ProfileOwnerRouter.swift
```

Repeat this pattern for each view mode folder. Do not put mode-specific presenters/interactors in `Services/`.

`Services/` at the top of `Features/Profiles/` is reserved for shared cross-mode services only:

- `Features/Profiles/Services/ProfileViewStateMapper.swift` — DTO → safe UI models (critical for visibility enforcement; shared across view modes)
- `Features/Profiles/Services/ProfileService.swift` — Networking layer (client-side; shared across view modes)
- `Features/Profiles/Services/ProfileSnapshotCache.swift` — In-memory actor cache to eliminate blank loading state on view appear; client-side only, backed by a `[UUID: CachedProfile]` dictionary inside an `actor`. **Not** a network cache — see server-side note below.
- `Application/DependencyInjection/Assembly/Profiles/ProfileAssembly.swift` — Construct profile VIPER
- `Application/DependencyInjection/Assembly/Profiles/EditProfileAssembly.swift` — Edit surface wiring
- `Application/DependencyInjection/Assembly/Profiles/ProfileAdminAssembly.swift` — Admin variant
- Update `DependencyContainer.swift` — Register profile services & assemblies

**ProfileSnapshotCache — client vs. server distinction:**
- **Client cache** = `ProfileSnapshotCache.swift`, an `actor` with a `[UUID: CachedSnapshot]` dictionary. Serves data immediately on view appear to eliminate the blank loading state. Feeds the background refresh pattern (see Critical File Review Insights section). Cache identity fields up to 15 min; let the background refresh handle count freshness.
- **Server cache** = goes through `CachePort` (already defined at `Infrastructure/Cache/CachePort.swift`). Use `CacheKey.userProfile(userID)` and `CacheKey.TTL.userProfile`. **Reduce `TTL.userProfile` from its current 3,600 s (1 hour) to 900 s (15 min)** — the 1-hour value predates the S3 signed URL constraint. Identity fields are safe at 15 min; the background refresh handles count staleness.

**AppConfig for profile:** Any new profile-specific config constants (photo upload size limits, signed URL TTL override, etc.) go in a new extension file:
- `Core/Config/AppConfig+Profile.swift` — do not add profile constants to the main `AppConfig.swift`

#### Server Files to Create

- `Modules/Profile/Services/ProfileService.swift` — Primary entry point
- `Modules/Profile/Services/ProfileQueryService.swift` — Fetch underlying profile data
- `Modules/Profile/Services/ProfileProjectionService.swift` — Build projection result
- `Modules/Profile/Services/ProfileEditingService.swift` — Apply edits safely
- `Modules/Profile/Services/ProfileTabService.swift` — Tab-specific content routing
- `Modules/Profile/Persistence/ProfileRepository.swift` — Protocol (if not created in Phase 2)
- `Modules/Profile/Persistence/FluentProfileRepository.swift` — Fluent implementation
- `Core/Config/AppConfig+Profile.swift` — Profile-specific server config constants
- Update `Bootstrap/registerServices.swift` — Register services
- Update `Bootstrap/routes.swift` — Mount controllers

---

### Phase 5 — Relationship Graph & Action System

**Goal:** Finish all viewer-target state profile depends on.

#### Client Files to Create

**Domain Models:**
- `Domain/Relationships/RelationshipState.swift` — High-level viewer-target state container
- `Domain/Relationships/FollowState.swift` — Follow-specific state
- `Domain/Relationships/FriendshipState.swift` — Friend request/acceptance state
- `Domain/Relationships/BlockState.swift` — Block state
- `Domain/Relationships/MuteState.swift` — Mute state
- `Domain/Relationships/RelationshipStatusResolver.swift` — Client-side resolution

**Feature Services:**
- `Features/Profile/Services/ProfileRelationshipActionService.swift` — Execute follow/friend/block/mute/report
- `Features/Profile/Models/RelationshipActionRequest.swift` — Typed action request
- `Features/Profile/Models/RelationshipActionResult.swift` — Result state after mutation
- `Features/Profile/Models/AdminProfileViewData.swift` — Admin-only render data

#### Server Files to Create

- `Modules/Relationships/Controllers/RelationshipController.swift` — Endpoints for mutations
- `Modules/Relationships/DTOs/RelationshipActionDTOs.swift` — Request/response contracts
- `Modules/Relationships/Services/FollowGraphService.swift` — Follow graph reads/writes
- `Modules/Relationships/Services/FriendGraphService.swift` — Friend graph logic
- `Modules/Relationships/Services/BlockMuteService.swift` — Block/mute reads/writes
- `Modules/Relationships/Persistence/FollowRecord.swift` — DB models
- `Modules/Relationships/Persistence/FriendshipRecord.swift`
- `Modules/Relationships/Persistence/BlockRecord.swift`
- `Modules/Relationships/Persistence/MuteRecord.swift`
- `Modules/Relationships/Migrations/CreateRelationshipSchema.swift` — Schema for all relationship tables

#### Critical Detail

Server profile projection must consume relationship truth from these services. Never resolve relationships on the client.

---

### Phase 6 — Tab Loaders & Content Subsystems

**Goal:** Make each tab independently fetchable and fail-safe.

#### Client Files to Create

- `Features/Profile/Services/ProfileTabLoaderProtocol.swift` — Common contract for all loaders
- `Features/Profile/Services/ShowcaseTabLoader.swift` — Load showcase content
- `Features/Profile/Services/CollectionsTabLoader.swift` — Load collections
- `Features/Profile/Services/CreatorShopTabLoader.swift` — Load shop items
- `Features/Profile/Services/MoodboardTabLoader.swift` — Load moodboards
- `Features/Profile/Services/PostsTabLoader.swift` — Load posts
- `Features/Profile/Services/RepostsTabLoader.swift` — Load reposts
- `Features/Profile/Services/LikesTabLoader.swift` — Load likes
- `Features/Profile/Services/ProfileTabCache.swift` — Per-tab cache store
- `Features/Profile/Services/ProfileTabPrefetchPolicy.swift` — Prefetching rules
- `Features/Profile/Models/ProfileTabLoadState.swift` — Loading state per tab
- `Features/Profile/Models/ProfileTabContent.swift` — Content per tab

#### Server Files to Create

- `Modules/Profile/Controllers/ProfileTabController.swift` — Tab-specific fetch endpoints
- `Modules/Profile/DTOs/ProfileTabRequestDTO.swift` — Pagination/filter contract
- `Modules/Profile/DTOs/ProfileTabResponseDTO.swift` — Response contract per tab
- `Modules/Profile/Services/ShowcaseProfileTabService.swift` — Showcase business logic
- `Modules/Profile/Services/CollectionsProfileTabService.swift` — Collections business logic
- `Modules/Profile/Services/CreatorShopProfileTabService.swift` — Shop business logic
- `Modules/Profile/Services/MoodboardProfileTabService.swift` — Moodboard business logic
- `Modules/Profile/Services/PostsProfileTabService.swift` — Posts business logic
- `Modules/Profile/Services/RepostsProfileTabService.swift` — Reposts business logic
- `Modules/Profile/Services/LikesProfileTabService.swift` — Likes business logic

#### Critical Detail

Each tab is independently loadable and independently fail-safe. One tab's loading error does not block the others.

---

### Phase 7 — Edit Profile Gateway, Moodboard Entry & Creator Shop Entry

**Goal:** Complete the owner control hub.

**Architecture requirement:** All new presenters in this phase inherit `BasePresenter`. All new interactors inherit `BaseInteractor`.

#### Client Files to Create

- `Features/Profile/Editing/ProfileEditDraft.swift` — Draft model for unsaved edits
- `Features/Profile/Editing/ProfileEditValidation.swift` — Validation rules
- `Features/Profile/Editing/ProfileEditService.swift` — Client-side edit operations
- `Features/Profile/Editing/ProfileEditRouter.swift` — Route to identity/moodboard/shop
- `Features/Profile/Editing/ProfileEditDiffBuilder.swift` — Build changed-only payloads
- `Features/Profile/Editing/ProfileImagePickerService.swift` — Image picking
- `Features/Profile/Editing/ProfileImageUploadCoordinator.swift` — Upload flow & rollback
- `Features/Profile/Editing/IdentityEditSectionView.swift` — UI for name/bio/photo
- `Features/Profile/Editing/EditMoodboardEntryView.swift` — Entry point to moodboard
- `Features/Profile/Editing/ManageCreatorShopEntryView.swift` — Entry point to shop
- `Features/Profile/Models/ProfileEditState.swift` — Edit UI state
- `Features/Profile/Models/ProfileEditIdentityDraft.swift` — Identity edit draft
- `Features/Profile/Models/ProfileEditSurfaceViewData.swift` — Edit UI data

#### Server Files to Create

- `Modules/Profile/DTOs/UpdateProfileIdentityRequestDTO.swift` — Name/bio/photo edit request
- `Modules/Profile/DTOs/UpdateProfileIdentityResponseDTO.swift`
- `Modules/Profile/DTOs/UpdateProfileTabPreferencesRequestDTO.swift`
- `Modules/Profile/DTOs/UpdateProfileTabPreferencesResponseDTO.swift`
- `Modules/Profile/DTOs/UpdateProfileAvatarRequestDTO.swift`
- `Modules/Profile/DTOs/UpdateProfileAvatarResponseDTO.swift`
- `Modules/Profile/Services/ProfileIdentityEditingService.swift` — Apply identity edits
- `Modules/Profile/Services/ProfileTabPreferenceService.swift` — Store tab preferences
- `Modules/Profile/Services/ProfileMediaService.swift` — Coordinate avatar uploads

#### Critical Detail

Edit profile remains a gateway, not a giant hardcoded switch inside one view. Moodboard and commerce modules own their own editing logic. Profile just provides the entry doors.

---

### Phase 8 — Moderation & Admin Overlay

**Goal:** Finish admin projection and moderation actions.

**Architecture requirement:** All new presenters in this phase inherit `BasePresenter`. All new interactors inherit `BaseInteractor`.

#### Client Files to Create

- `Features/Profile/Components/AdminProfileActionMenu.swift` — 3-dot admin menu
- `Features/Profile/Components/BanUserDurationPicker.swift` — Duration selection UI
- `Features/Profile/Components/BanReasonInputView.swift` — Optional reason entry
- `Features/Profile/Components/ModerationFlagSummaryView.swift` — Moderation metadata
- `Features/Profile/Models/BanDurationOption.swift` — Enum: 24h / 3d / 1w / indefinite
- `Features/Profile/Models/ModerationActionState.swift` — Loading/success/error state
- `Features/Profile/Services/ProfileModerationActionService.swift` — Execute admin actions
- Update `ProfilePresenter.swift`, `ProfileInteractor.swift`, `ProfileViewStateMapper.swift` — Admin state support
- Update `ProfileActionBarView.swift` — Admin-specific UI

#### Server Files to Create

- `Modules/Moderation/Controllers/AdminProfileModerationController.swift` — Ban/unban endpoints
- `Modules/Moderation/DTOs/BanUserRequestDTO.swift`
- `Modules/Moderation/DTOs/BanUserResponseDTO.swift`
- `Modules/Moderation/DTOs/UnbanUserRequestDTO.swift`
- `Modules/Moderation/DTOs/UnbanUserResponseDTO.swift`
- `Modules/Moderation/Services/ModerationService.swift` — Ban enforcement
- `Modules/Moderation/Services/UserBanPolicy.swift` — Ban policy logic
- `Modules/Moderation/Persistence/UserBanRecord.swift` — Persistent ban storage
- `Modules/Moderation/Migrations/CreateUserBanSchema.swift`

#### Server-Side Enforcement

Auth/session enforcement, posting/messaging/feed/profile restrictions, audit emission, optional realtime session invalidation.

---

### Phase 9 — Notifications, Analytics, Caching, Offline & Failure Handling

**Goal:** Close production-grade infrastructure gaps.

#### Background Refresh — Required Implementation

Wire the background refresh pattern into every profile view that shows counts (followers, following, friends, score). The implementation contract:

1. On `onAppear` → serve `ProfileSnapshotCache` immediately (no blank loading state)
2. In parallel → fire `ProfileService.fetchProfile()` in a detached task
3. On response → compare against cache; if changed, update view state smoothly: `.refreshing(old) → .loaded(new)`
4. After any social action (follow, accept friend) → fire a background refresh for the **current user's own profile** so their following/friend count updates immediately

`ProfileRetryCoordinator` handles retry; `ProfileOfflineStateResolver` handles the stale/offline banner. Background refresh is separate from both — it's not a retry, it's a proactive freshness check.

#### Client Files to Create

- `Features/Profile/Services/ProfileTelemetryService.swift` — Emit profile feature events
- `Features/Profile/Services/ProfileNotificationTriggerBridge.swift` — Hook profile actions into notifications
- `Features/Profile/Services/ProfileRetryCoordinator.swift` — Retry coordination for failures
- `Features/Profile/Services/ProfileOfflineStateResolver.swift` — Offline/stale/retrying state
- `Features/Profile/Services/ProfileBackgroundRefreshCoordinator.swift` — Manages background refresh scheduling and post-social-action triggers
- `Features/Profile/Models/ProfileTelemetryMetadata.swift` — Typed event metadata
- `Features/Profile/Models/ProfileBannerState.swift` — Banner/error/success state
- Update API client profile extension
- Update offline queue integration
- Update snapshot caching
- Update banner/error presenter
- Reuse shared image upload/media policy

#### Server Files to Create

- `Modules/Profile/Services/ProfileTelemetryEmitter.swift` — Server-side event emission
- `Modules/Profile/Services/ProfileNotificationEventEmitter.swift` — Trigger profile-related notifications
- Update `Core/LoggingTracking/` — Register profile event names
- Update `Middleware/TrackingMiddleware.swift` — Ensure profile endpoints are traced

#### Events to Register

- `profile_viewed` (viewer role, target, context)
- `profile_edited` (editor, changed fields)
- `follow_clicked`, `friend_request_sent`, `message_opened`, `report_submitted`
- `user_banned`, `user_unbanned`
- One event per tab load (showcase, collections, shop, moodboard, posts, reposts, likes)
- Failure/retry events

---

### Phase 10 — Tests & Completion Gate

**Goal:** Close the slice properly.

#### Client Tests to Create

- `Features/Profiles/Tests/ProfilePresenterTests.swift`
- `Features/Profiles/Tests/ProfileInteractorTests.swift`
- `Features/Profiles/Tests/ProfileViewStateMapperTests.swift`
- `Features/Profiles/Tests/ProfileFieldVisibilityPolicyTests.swift` — **Critical:** Verify no data leaks
- `Features/Profiles/Tests/ProfileActionPolicyTests.swift`
- `Features/Profiles/Tests/ProfileTabLoaderTests.swift`
- `Features/Profiles/Tests/ProfileEditValidationTests.swift`
- `Features/Profiles/Tests/ProfileRouteResolverTests.swift`
- `Features/Profiles/Tests/ProfileOwnerViewUITests.swift`
- `Features/Profiles/Tests/ProfilePublicViewUITests.swift`
- `Features/Profiles/Tests/ProfileBlockedViewUITests.swift`
- `Features/Profiles/Tests/ProfilePrivateViewUITests.swift`
- `Features/Profiles/Tests/ProfileAdminViewUITests.swift`
- `Features/Profiles/Tests/ProfileUnavailableViewUITests.swift`
- `Features/Profiles/Tests/EditProfileUITests.swift`

#### Server Tests to Create

- `Modules/Profile/Tests/ProfileControllerTests.swift`
- `Modules/Profile/Tests/ProfileProjectionServiceTests.swift`
- `Modules/Profile/Tests/ProfileProjectionAssemblerTests.swift` — **Critical:** Verify projection integrity
- `Modules/Profile/Tests/ProfileEditingServiceTests.swift`
- `Modules/Profile/Tests/ProfileTabServiceTests.swift`
- `Modules/Profile/Tests/ModerationServiceTests.swift`
- `Modules/Profile/Tests/RelationshipIntegrationTests.swift`
- `Modules/Profile/Tests/ProfileVisibilityPolicyTests.swift` — **Critical:** Verify no data leaks
- `Modules/Profile/Tests/ProfileIDORTests.swift` — **Critical:** IDOR attack scenarios

**Required IDOR test scenarios (must all pass):**
1. Authenticated UserA requests `GET /profiles/userA` → owner projection returned
2. Authenticated UserA requests `GET /profiles/userB` → public projection returned (never owner)
3. Authenticated UserA requests `PATCH /profiles/userB/identity` → 403 Forbidden
4. Request with no JWT on `GET /profiles/userB` → public projection (no crash, no 500)
5. Request with tampered JWT `sub` → 401 before reaching controller
6. Request with `?mode=owner` query param → param is ignored, public projection returned
7. Authenticated admin requests `GET /profiles/userB` → admin projection (scope check verified)

---

## Phase Execution Checklist

### Phase 0 — Structural Prep
- [ ] `ProfileMode.swift` — owner, public, restricted, admin, unavailable
- [ ] `ProfileTab.swift` — canonical tab order enum
- [ ] `ProfileRoute.swift` — internal routing targets
- [ ] `EditProfileSection.swift` — identity, moodboard, creatorShop
- [ ] Create `Modules/Profile/` directory structure
- [ ] Register profile services in bootstrap
- [ ] Mount profile routes in bootstrap

### Phase 1 — Navigation & Routing
- [ ] Update `AppRoute.swift` — profile cases
- [ ] Update `RouteGuard.swift` — edit/admin protection
- [ ] `ProfileRouter.swift` — feature navigation
- [ ] `ProfileRouteResolver.swift` — resolve viewer mode
- [ ] `ProfileController.swift` — GET endpoints
- [ ] `ProfileEditingController.swift` — PATCH/POST endpoints

### Phase 2 — Projection Core
*(Defer until starting the public profile viewer — owner endpoint works without it)*
- [ ] `ProfileFieldVisibilityPolicy.swift` — **CRITICAL**
- [ ] `ProfileActionPolicy.swift`
- [ ] All projection DTOs (owner, public, restricted, admin)
- [ ] `ProfileProjectionAssembler.swift` — **CRITICAL**
- [ ] `ProfileRepository.swift` protocol + `FluentProfileRepository.swift`
- [ ] `ProfileViewState.swift` — Full UI render state

### Phase 3 — UI Shell
- [ ] `ProfileView.swift` — main composition
- [ ] All component views (header, action bar, stats, tabs, etc.)
- [ ] All tab views (7 total)
- [ ] Loading/restricted/unavailable state views
- [ ] `EditProfileView.swift`

### Phase 4 — VIPER Wiring
- [ ] Per-mode presenters in `Views/<Mode>/` — each inherits `BasePresenter`
- [ ] Per-mode interactors in `Views/<Mode>/` — each inherits `BaseInteractor`
- [ ] Close gap: `ProfileOwnerInteractor` must inherit `BaseInteractor`
- [ ] `ProfileViewStateMapper.swift` (shared, in `Services/`)
- [ ] `ProfileService.swift` (shared, in `Services/`)
- [ ] `ProfileSnapshotCache.swift` — client-side actor cache (15-min identity TTL)
- [ ] Server: `CacheKey.TTL.userProfile` reduced to 900 s (from 3600 s)
- [ ] Server: `AppConfig+Profile.swift` extension created
- [ ] Server: `ProfileRepository.swift` protocol + `FluentProfileRepository.swift`
- [ ] All DI assemblies

### Phase 5 — Relationship Graph
- [ ] All relationship domain models
- [ ] `ProfileRelationshipActionService.swift`
- [ ] All server relationship services & persistence
- [ ] All relationship migrations
- [ ] Profile projection integration with relationships

### Phase 6 — Tab Loaders
- [ ] `ProfileTabLoaderProtocol.swift`
- [ ] 7 tab loader implementations
- [ ] `ProfileTabCache.swift`
- [ ] `ProfileTabPrefetchPolicy.swift`
- [ ] All tab content models
- [ ] All server tab services
- [ ] `ProfileTabController.swift`

### Phase 7 — Edit Gateway
- [ ] All edit profile models and services
- [ ] Image upload coordinator
- [ ] All edit DTOs
- [ ] `ProfileIdentityEditingService.swift`
- [ ] `ProfileTabPreferenceService.swift`
- [ ] `ProfileMediaService.swift`

### Phase 8 — Admin & Moderation
- [ ] All admin UI components
- [ ] `ProfileModerationActionService.swift`
- [ ] `AdminProfileModerationController.swift`
- [ ] All ban/unban DTOs
- [ ] `ModerationService.swift`
- [ ] User ban schema & migrations

### Phase 9 — Observability & Offline
- [ ] `ProfileTelemetryService.swift`
- [ ] `ProfileNotificationTriggerBridge.swift`
- [ ] `ProfileRetryCoordinator.swift`
- [ ] `ProfileOfflineStateResolver.swift`
- [ ] `ProfileBackgroundRefreshCoordinator.swift`
- [ ] Background refresh wired: on view appear + after social actions (follow/accept friend)
- [ ] `ProfileTelemetryEmitter.swift` (server)
- [ ] Register all telemetry events

### Phase 10 — Tests
- [ ] All unit tests (presenter, interactor, services, policies)
- [ ] All UI tests (owner, public, admin modes)
- [ ] All server tests (projection, editing, tabs, moderation)
- [ ] **Critical:** Visibility policy tests with no data leak scenarios
- [ ] **Critical:** Projection assembler integration tests
- [ ] **Critical:** All 7 IDOR test scenarios in `ProfileIDORTests.swift`
- [ ] Edit endpoint rejects `jwtSub != pathUserID` with 403

---

## Completion Gate

This profile slice is not complete until:

**Folder Structure & Architecture:**
- ✅ Profiles folder organized into Views, ProfileTabs, Services, Core, Components
- ✅ Views folder contains 6 separate view implementations (Owner, Public, Blocked, Private, Admin, Unavailable)
- ✅ ProfileTabs folder consolidated all 7 tab views
- ✅ EditCreatorShop and EditMoodBoard folders created as entry points
- ✅ VIPER architecture fully adhered to across all components

**Viewer Mode Separation:**
- ✅ Owner/Public/Blocked/Private/Admin/Unavailable all render correctly
- ✅ Blocked view explicitly handles "viewer blocked by target" scenario
- ✅ Private view explicitly handles "target has private account without follow approval" scenario
- ✅ Friend count and user score **cannot leak** to public/blocked/private viewers
- ✅ No header image assumptions remain anywhere

**Edit Profile & Subsystems:**
- ✅ Edit profile top-right icon is owner-only
- ✅ Edit profile routes to identity, moodboard, and creator shop entry
- ✅ EditCreatorShop and EditMoodBoard are managed by respective subsystems

**Tab System:**
- ✅ All 7 tabs are isolated and independently loadable
- ✅ Tab loading errors don't block other tabs
- ✅ Tabs are organized in ProfileTabs/ with clear separation

**Architecture Conformance:**
- ✅ All presenters inherit `BasePresenter` (none declare `ObservableObject` directly)
- ✅ All interactors inherit `BaseInteractor` (`ProfileOwnerInteractor` gap closed)
- ✅ VIPER files are co-located in `Views/<Mode>/` folders, not in top-level `Services/`
- ✅ Server data access routes through `ProfileRepository` protocol (no direct Fluent calls in services)
- ✅ Profile config constants live in `AppConfig+Profile.swift`, not `AppConfig.swift`

**Caching & Freshness:**
- ✅ Client `ProfileSnapshotCache` is an `actor` with 15-min identity TTL
- ✅ Server `CacheKey.TTL.userProfile` is 900 s (15 min), not the original 3600 s
- ✅ Background refresh fires on every view appear + after every social action
- ✅ Post-social-action refresh updates the acting user's own following/friend counts immediately
- ✅ S3 pre-signed URL lifetime respected — cache TTL never exceeds URL signing window

**Business Logic & Security:**
- ✅ Relationship actions are graph-backed (no client-side mutation)
- ✅ Admin moderation works end-to-end
- ✅ Notifications, analytics, offline behavior are wired
- ✅ Tests verify visibility policy enforcement
- ✅ ProjectionAssembler is the single source of truth for projection logic
- ✅ All 7 IDOR test scenarios pass (see Phase 10)
- ✅ No write endpoint proceeds without `jwtSub == pathUserID` ownership check
- ✅ `ProfileProjectionAssembler` accepts no `mode` parameter from any caller
- ✅ `fashionInterestsJSON` is deserialized server-side before DTO assembly
- ✅ JWT algorithm confirmed as HS256 in all auth middleware configuration

---

## Correct Execution Order

1. **Route + app-surface wiring** (Phase 1)
2. **Profile feature skeleton** (Phase 0)
3. **Projection core** (Phase 2)
4. **UI shell** (Phase 3)
5. **Presenter/interactor/service wiring** (Phase 4)
6. **Relationship graph integration** (Phase 5)
7. **Tab loaders** (Phase 6)
8. **Edit profile gateway** (Phase 7)
9. **Moderation/admin** (Phase 8)
10. **Telemetry/offline/tests** (Phase 9)
11. **Final verification** (Phase 10)

This order ensures:
- Navigation works before features are built
- Projection logic is proven before UI is written
- UI is wired to real services before tabs are added
- All subsystems are tested before the slice is called done

---

## Critical Files to Review Before Implementation Starts

**Architecture:**
- `docs/architecture/module-dependency-graph.md` — Authoritative module dependency graph. Review before adding any inter-module imports.

**Server:**
- `/server/Sources/MusesServer/Bootstrap/configure.swift` — Server initialization pattern
- `/server/Sources/MusesServer/Modules/Auth/Models/User.swift` — Source of truth for user data
- `/server/Sources/MusesServer/Core/Security/JWTManager.swift` — Auth patterns
- `/server/Sources/MusesServer/Middleware/` — Middleware registration pattern
- `/server/Sources/MusesServer/Infrastructure/Cache/CachePort.swift` — Cache protocol + `CacheKey.userProfile()` + `TTL.userProfile` (reduce from 3600 s to 900 s)
- `/server/Sources/MusesServer/Core/Config/AppConfig.swift` — Config namespace (profile additions go in `AppConfig+Profile.swift`, not here)

**iOS:**
- `/ios-app/Muses3/Muses3App.swift` — App entry point
- `/ios-app/Muses3/Application/Navigation/Models/AppRoute.swift` — Routing patterns
- `/ios-app/Muses3/Application/Session/Services/SessionManager.swift` — Session lifecycle
- `/ios-app/Muses3/Features/Authentication/` — Complete VIPER example
- `/ios-app/Muses3/Infrastructure/Networking/Core/APIClient.swift` — HTTP client patterns (working pattern)
- `/ios-app/Muses3/Domain/Base/BasePresenter.swift` — All new presenters must inherit from this
- `/ios-app/Muses3/Domain/Base/BaseInteractor.swift` — All new interactors must inherit from this
- `/ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/` — Reference implementation for mode-specific VIPER co-location

**Dead files (deleted, do not recreate):**
- `ios-app/Muses3/Infrastructure/Networking/Core/{APIRequest,RequestBuilder,ResponseDecoder,HTTPMethod}.swift`
- `ios-app/Muses3/Infrastructure/Networking/Auth/{AuthAPIClient,AuthRequestFactory,AuthResponseMapper}.swift`
- `ios-app/Muses3/Infrastructure/Networking/Auth/Endpoints/` — all 7 endpoint stub files

---

## Implementation Rules (Non-Negotiable)

1. **ProjectionAssembler is the single source of truth.** All visibility/permission logic flows through this service. No ad-hoc checks in controllers.

2. **DTO response shapes encode access control.** If a field shouldn't be visible, it's not in the DTO. Client never sees it.

3. **Relationships are resolved server-side.** Never trust a client claim about follow/friend/block state.

4. **Profile table has user_id FK, not field duplication.** All user identity fields live on the `users` table.

5. **Each tab is independently loadable and independently fail-safe.** Tab loading errors don't block the profile header or other tabs.

6. **Edit profile is a gateway with 3 entry points,** not a giant form. Identity, moodboard, and shop subsystems own their own editing logic.

7. **Encrypted PII pattern:** User table has both raw and encrypted variants. DTOs use the `_encrypted` variant. Client can decrypt if it has the key. Raw fields never leave the server.

8. **Telemetry is registered at implementation time,** not bolted on after. Event catalog is the contract between client and observability pipeline.

9. **Stay under 200 LOC per deliverable.** Small commits, small PRs, fast feedback.

10. **Test the policies.** Visibility policy tests are critical. Use scenarios like: owner viewing own profile, public user viewing another's public profile, blocked user attempting to view, admin overriding restrictions.

11. **IDOR defense is non-negotiable.** The server derives projection mode from `(jwt.sub, targetUserID, relationship state)`. The client never sends a mode and the server never reads one. Any parameter purporting to set the mode is ignored or rejected.

12. **Every write endpoint performs an ownership check first.** `guard jwtSub == pathUserID else { throw Abort(.forbidden) }` is the first line of every profile edit/action controller method, before any other logic.

13. **`fashionInterestsJSON` is a raw JSON string.** Deserialize it in the profile service layer; never pass the raw string to the client.

14. **JWT is HS256, not RS256.** Symmetric HMAC-SHA256. The server secret is the signing and verification key. No public/private key pair exists for JWT.

15. **`User` does not conform to `Content`.** All profile DTOs are separate `Codable` structs. You can never return a raw `User` from a controller — this is enforced at compile time.

16. **`ProfileProjectionAssembler` accepts no `mode` parameter.** Its signature is `assemble(viewerID: UUID?, targetUserID: UUID, db: Database)`. Mode is derived internally.

17. **All presenters inherit `BasePresenter`. All interactors inherit `BaseInteractor`.** Never write `class MyPresenter: ObservableObject` or a plain `final class MyInteractor` — both base classes exist and must be used.

18. **VIPER files are co-located with their view mode.** Presenters, interactors, view state, and routers live in `Views/<ModeName>/`, not in `Services/`. Top-level `Services/` is only for cross-mode shared code (mapper, service, cache).

19. **Background refresh is always on.** Every profile view fires a background network request on appear, parallel to serving cached data. Counts are never stale for more than one background cycle. After any social action, immediately trigger a background refresh of the acting user's own profile.

20. **Cache TTL for identity is 15 minutes maximum,** bounded by S3 pre-signed URL lifetime. Server-side `CacheKey.TTL.userProfile` must be ≤ 900 s. Do not increase it.

21. **Server data access uses `ProfileRepository`.** Services depend on the `ProfileRepository` protocol, not Fluent directly. Follow the `FluentUserRepository` pattern from the Auth module.

22. **Profile config constants go in `AppConfig+Profile.swift`.** Do not add profile constants to the main `AppConfig.swift`. Follow the existing extension pattern.

---

End of Profile System Implementation Plan
