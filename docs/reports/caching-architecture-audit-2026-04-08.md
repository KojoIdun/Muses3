# Caching Architecture Audit (Production Readiness)

Date: 2026-04-08  
Scope scanned: `server/Sources/MusesServer` + routing/bootstrap wiring

## Executive summary

- The currently wired production API surface is concentrated in Auth, Telemetry, Health, Operations, and Compliance; these are the first places where caching should be introduced for scale and cost control.
- Global and auth throttling are currently in-memory actor stores, which will break consistency under multi-instance deployment and should be moved to Redis-backed distributed counters.
- RBAC permission checks and operations/compliance summaries are highly cacheable and should be moved to read-through Redis keys with explicit invalidation hooks.
- Telemetry operations endpoints are analytics-heavy and should use short-TTL response caching + pre-aggregated materializations for dashboard workloads.
- Large product areas exist as scaffolds (empty module files): Feed, Messaging, Explore, Search, Groups, Notifications, Commerce, Profiles, Leaderboard, Moodboard, Settings. These should be designed with cache contracts up front (key taxonomy, TTL classes, invalidation events, anti-stampede strategy).

---

## What is currently live (and therefore must be prioritized)

### Live route registration

`routes.swift` currently registers:
- `AuthController`
- `TelemetryController`
- `healthRoutes`
- `operationsRoutes`
- `complianceRoutes`

Everything else is present in tree but not yet wired into startup routes.

### Data-heavy paths in live modules

1. **Auth flow**
   - Frequent user lookups by username/email/phone in login and verification paths.
   - Frequent short-window reads/writes of verification and session records.
   - High read-amplification risk once MAU grows.

2. **Operations + Compliance + Health**
   - Repeated count/list queries suitable for short TTL caching.
   - Especially expensive when admin dashboards poll frequently.

3. **Telemetry ingestion and operations views**
   - High write volume on ingestion.
   - High read complexity on operations summary/dashboard/reporting routes.
   - Clear need for materialized aggregation and cache stratification.

---

## Caching required now (for currently implemented flows)

## 1) Authentication + session domain

### 1.1 Login identity lookup cache
- **Where:** login lookups by username/email/phone.
- **Cache:** `auth:user_by_identifier:{normalized_identifier}` → `user_id` (+ essential verification flags snapshot).
- **TTL:** 2–10 minutes.
- **Invalidation:** user credential/profile identifier update, account merge, account deletion.
- **Why:** avoids repeated index scans and 3-path fallback lookups.

### 1.2 Session token validation cache
- **Where:** session auth middleware and session security checks.
- **Cache:** `auth:session:{token_hash}` → `{user_id, expires_at, revoked_at, last_seen_bucket}`.
- **TTL:** min(session remaining lifetime, 15 min).
- **Invalidation:** logout/revoke/session rotation.
- **Why:** hot-path middleware should not hit SQL on every request.

### 1.3 Verification cooldown/state cache
- **Where:** verification resend + completion flows.
- **Cache:** `auth:verification:cooldown:{user_id}:{channel}` and `auth:verification:active:{user_id}:{channel}`.
- **TTL:** until `resend_after` / `expires_at`.
- **Invalidation:** new challenge issuance, successful verification, max-attempt lockout reset.
- **Why:** protects DB and providers under retry storms.

### 1.4 Username reservation fast-path cache
- **Where:** signup username availability/reservation.
- **Cache:** `auth:username:reserved:{normalized_username}` → `{draft_id, expires_at}`.
- **TTL:** reservation lifetime.
- **Invalidation:** draft completion/cancel/expiry.
- **Why:** avoids repeated draft/user collision queries at signup scale.

---

## 2) Authorization (RBAC)

### 2.1 Permission decision cache
- **Where:** RBAC permission join query.
- **Cache:** `rbac:perm:{user_id}:{permission_key}` → bool.
- **TTL:** 1–5 minutes.
- **Invalidation:** any `user_roles` or `role_permissions` mutation (pub/sub fanout).
- **Why:** this check sits in request path; joins are expensive at high QPS.

### 2.2 Role membership cache
- **Where:** role assignment checks.
- **Cache:** `rbac:user_roles:{user_id}` → small role list.
- **TTL:** 5–15 minutes.
- **Invalidation:** on role assignment/revocation.

---

## 3) Rate limiting (must be distributed)

### 3.1 Global rate limit store
- **Current issue:** in-memory actor store per process.
- **Required:** Redis token bucket / sliding window with atomic Lua or `INCR + EXPIRE` pattern.
- **Keys:** `ratelimit:global:{subject}:{window_start}`.
- **TTL:** window + safety margin.
- **Why:** consistent enforcement across horizontally scaled nodes.

### 3.2 Auth-specific limiter store
- **Current issue:** in-memory timestamps actor.
- **Required:** Redis sorted-set or bucketed counters keyed by identifier + IP/device fingerprint.
- **Keys:** `ratelimit:auth:{subject}`.
- **Why:** prevents bypass by hopping instances.

---

## 4) Operations, health, compliance dashboards

### 4.1 Health/readiness aggregate cache
- **Where:** readiness endpoint counts.
- **Cache:** `ops:readiness:counts`.
- **TTL:** 5–20 seconds.
- **Invalidation:** optional event-based bump on writes; otherwise TTL only.
- **Why:** protects DB from aggressive probes.

### 4.2 Incident/deployment list cache
- **Where:** paginated operations queries with filters.
- **Cache key template:**
  `ops:incidents:list:{status}:{severity}:{page}:{per_page}` and
  `ops:deployments:list:{environment}:{version_prefix}:{page}:{per_page}`.
- **TTL:** 15–60 seconds.
- **Invalidation:** incident/deployment create/update status.
- **Why:** admin UIs frequently refetch the same pages.

### 4.3 Compliance status/evidence cache
- **Where:** compliance snapshot/evidence endpoints.
- **Cache:** `compliance:status` and `compliance:evidence`.
- **TTL:** 30–120 seconds.
- **Invalidation:** writes to roles/permissions/sessions/incidents/deployments.
- **Why:** these are mostly aggregate reads.

---

## 5) Telemetry (highest scale risk)

### 5.1 Catalog metadata cache
- **Where:** telemetry catalog endpoints.
- **Cache:** in-memory immutable singleton + Redis edge cache for API response.
- **TTL:** long (hours) with versioned key (`catalog_version` in key).

### 5.2 Operations summary/dashboard caches
- **Where:** telemetry operations summary, dashboard, release-health, and list endpoints.
- **Cache:**
  - API response cache (Redis): 5–30 seconds.
  - Pre-aggregated table/materialized view cache refresh workers: 30–120 seconds.
- **Why:** prevents repeated expensive SQL aggregation fanout.

### 5.3 Ingestion dedupe/idempotency cache
- **Where:** event/error/performance ingestion using client event IDs.
- **Cache:** `telemetry:ingest:dedupe:{event_id}`.
- **TTL:** 24–72 hours.
- **Why:** protects against client retry duplicates and queue replay.

### 5.4 Alert evaluation cache
- **Where:** evaluate alerts route and trigger lookups.
- **Cache:** `telemetry:alerts:eval:{window}`.
- **TTL:** 10–30 seconds.
- **Invalidation:** alert-rule change, manual trigger acknowledge/update.

---

## Inferred caching requirements for not-yet-implemented modules

These modules are scaffolded but empty; design cache contracts before first implementation.

## A) Feed
- **Likely patterns:** home feed fanout, ranking, pagination, personalization.
- **Required caches:**
  - `feed:home:{user_id}:{cursor}` short TTL (10–60s)
  - `feed:candidate_pool:{user_id}` (30–120s)
  - `feed:post:{post_id}` object cache (minutes)
- **Invalidation:** post create/edit/delete, follow graph change, moderation action.
- **Critical pattern:** write-through + async fanout jobs + stampede protection.

## B) Messaging / realtime presence
- **Likely patterns:** thread lists, unread counters, latest message preview, online state.
- **Required caches:**
  - `dm:thread_list:{user_id}`
  - `dm:unread_count:{user_id}`
  - `dm:thread:{thread_id}:recent`
  - `presence:user:{user_id}` (very short TTL heartbeat)
- **Critical pattern:** Redis pub/sub + ephemeral presence keys.

## C) Search + Explore
- **Likely patterns:** query result pages, facets, trending blocks.
- **Required caches:**
  - `search:q:{normalized_query}:{filters_hash}:{page}` (30–120s)
  - `explore:trending:{region}:{cohort}` (30–300s)
- **Invalidation:** index refresh/version bump; include `index_version` in key.
- **Critical pattern:** stale-while-revalidate to prevent thundering herd.

## D) Groups + notifications
- **Likely patterns:** membership lists, activity feeds, notification inbox unread states.
- **Required caches:**
  - `groups:member_ids:{group_id}`
  - `groups:list:{user_id}`
  - `notif:inbox:{user_id}:{cursor}`
  - `notif:unread:{user_id}`
- **Invalidation:** membership mutation, notification write/read.

## E) Commerce (creator stores, orders)
- **Likely patterns:** catalog browsing, creator storefronts, order status timelines.
- **Required caches:**
  - `store:creator:{creator_id}:catalog`
  - `store:global:featured`
  - `order:status:{order_id}`
- **Critical caution:** never cache payment authorization decisions without strict idempotency + bounded TTL.

## F) Profiles + leaderboard + moodboard + settings
- **Profiles:** public profile projection and link cards (ETag + 60–300s cache).
- **Leaderboard:** rank pages and snapshots via scheduled recompute + object cache.
- **Moodboard:** board metadata + media URL variants; CDN/object cache for static assets.
- **Settings:** mostly small per-user row cache with immediate write invalidation.

---

## Cross-cutting cache implementation policy (needed before launch)

1. **Cache layers**
   - L1: per-process memory (micro TTL, tiny objects).
   - L2: Redis distributed cache.
   - L3: CDN/HTTP caching for public GET surfaces.

2. **Key taxonomy and versioning**
   - Prefix by domain (`auth:`, `rbac:`, `telemetry:`, etc.).
   - Include schema version segment in every key to avoid mass deletes during migrations.

3. **Invalidation model**
   - Prefer event-driven invalidation (publish on write) + short TTL fallback.
   - Define invalidation ownership per write path (controller/service).

4. **Stampede prevention**
   - Single-flight locking per key.
   - Jittered TTL.
   - Stale-while-revalidate for dashboards/search/feed.

5. **Correctness safeguards**
   - Never cache secrets/raw tokens/PII plaintext.
   - Cache token hash references, not token plaintext.
   - Observe cache hit/miss/error metrics per key family.

6. **Observability requirements**
   - Emit per-request cache telemetry: `cache.hit`, `cache.miss`, `cache.stale_served`, `cache.fill_ms`, `cache.invalidate`.
   - Add cache tags to request traces for later cost/perf analysis.

---

## Suggested rollout order (low risk → high impact)

1. Replace global/auth in-memory rate limit stores with Redis distributed counters.
2. Add RBAC permission cache + invalidation hooks.
3. Add short-TTL cache for operations/compliance/readiness aggregates.
4. Add auth lookup/session/verification caches.
5. Build telemetry operations pre-aggregation + response cache.
6. Implement module cache contracts before wiring Feed/Messaging/Search/Explore/Commerce routes.

---

## Concrete implementation checklist

- [ ] Add `CacheClient` protocol + Redis implementation + no-op fallback.
- [ ] Add centralized key builder and TTL policy map.
- [ ] Add invalidation event bus (in-process + Redis pub/sub bridge).
- [ ] Replace `GlobalRateLimiter` and `AuthRateLimitStore` storage backends.
- [ ] Add RBAC decision caching in `RBACService`.
- [ ] Add response cache middleware for selected GET routes.
- [ ] Add telemetry cache metrics to request trace payloads.
- [ ] Add load tests specifically validating cache hit-rate and p95 reductions.
