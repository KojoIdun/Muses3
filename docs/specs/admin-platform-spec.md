# Muses Admin Platform Specification (v1)

- **Status:** Proposed
- **Owner:** Backend + Platform
- **Last Updated:** 2026-03-30
- **Scope:** Admin backend APIs, real-time analytics, moderation controls, global notifications, app-view overlays, RBAC/audit/security hardening.

---

## 1) Background and Current State

Today the server bootstrap registers only `AuthController` and `TelemetryController`, so admin capabilities are not yet first-class route groups.

The telemetry module already exposes rich operations routes (`summary`, `release-health`, `dashboard`, alerts, fingerprints, abuse signals, audit/request traces, performance metrics, analytics facts). That existing telemetry substrate should be reused to power admin analytics and operational insights instead of creating a disconnected reporting path.

The moderation service already records audit actions via `AuditTrailService`, which gives us a concrete audit pattern to standardize across all admin write operations.

---

## 2) Product Goals

1. Provide a secure internal **admin backend** for operations, moderation, support, and trust & safety teams.
2. Provide a **real-time analytics dashboard API** for high-level app health and segment-level activity.
3. Provide an **admin app-view** of the core app surfaces (feed/profile/thread/group) that resembles normal UX but includes admin overlays.
4. Enable direct enforcement actions from post/profile/user context:
   - ban/suspend users,
   - remove content,
   - delete accounts (soft/hard with strict controls).
5. Enable **global app notification campaigns** with real-time send/delivery visibility.
6. Enable a controlled admin tool to **force push any existing post to the top of the global feed** for all users.
7. Enforce strict security: RBAC, MFA, immutable audit logs, dual controls for high-risk actions.

### Non-goals (v1)

- Replacing full external BI tooling.
- Building a full customer support CRM.
- Building policy-model training interfaces.

---

## 3) Personas and Access Model

### 3.1 Roles

- **Admin Viewer**: read-only analytics + app-view.
- **Moderator**: content actions + user restrictions.
- **Support Admin**: account assistance and appeal operations.
- **Ops Admin**: notification campaigns and operational controls.
- **Super Admin**: irreversible and platform-critical actions.

### 3.2 Permission Scopes

- `analytics.read`
- `app_view.read`
- `moderation.content.remove`
- `moderation.user.ban`
- `moderation.user.suspend`
- `user.delete.soft`
- `user.delete.hard`
- `notification.campaign.create`
- `notification.campaign.send`
- `feed.global.force_push`
- `audit.read`
- `admin.permission.manage`

### 3.3 RBAC Matrix

| Scope | Viewer | Moderator | Support | Ops | Super |
|---|---:|---:|---:|---:|---:|
| `analytics.read` | ✅ | ✅ | ✅ | ✅ | ✅ |
| `app_view.read` | ✅ | ✅ | ✅ | ✅ | ✅ |
| `moderation.content.remove` | ❌ | ✅ | ❌ | ❌ | ✅ |
| `moderation.user.ban` | ❌ | ✅ | ❌ | ❌ | ✅ |
| `moderation.user.suspend` | ❌ | ✅ | ✅ | ❌ | ✅ |
| `user.delete.soft` | ❌ | ❌ | ✅ | ❌ | ✅ |
| `user.delete.hard` | ❌ | ❌ | ❌ | ❌ | ✅ |
| `notification.campaign.create` | ❌ | ❌ | ❌ | ✅ | ✅ |
| `notification.campaign.send` | ❌ | ❌ | ❌ | ✅ | ✅ |
| `feed.global.force_push` | ❌ | ❌ | ❌ | ✅ | ✅ |
| `audit.read` | ✅ | ✅ | ✅ | ✅ | ✅ |
| `admin.permission.manage` | ❌ | ❌ | ❌ | ❌ | ✅ |

---

## 4) Information Architecture (Admin UI/Backend View)

Top-level nav domains:

1. Overview
2. Real-time Analytics
3. Populations
4. Moderation Queue
5. Users
6. Notifications
7. Feed Control
8. App View
9. Audit Trail
10. Incidents

### 4.1 Overview Dashboard

- Active users (1m/5m/1h)
- posts/min, comments/min, DMs/min
- moderation queue depth
- notification throughput and failure rate
- API error rate and p95 latency
- high-severity alert feed

### 4.2 Population/Subpopulation View

Dimensions:
- country/region
- language
- account type
- platform/client version
- cohort age

Capabilities:
- compare window-over-window
- detect spikes/drops
- drill from population → subpopulation → account samples (permission gated)

### 4.3 App View (admin projection)

A mostly normal feed/profile representation with an `adminOverlay` block:
- report count
- risk tier
- policy flags
- enforcement summary
- anomaly markers

This keeps product representation familiar while surfacing moderation context.

---

## 5) Route Topology and Endpoint Catalog

## 5.1 Route Groups

- `/admin/analytics/*`
- `/admin/moderation/*`
- `/admin/users/*`
- `/admin/notifications/*`
- `/admin/app-view/*`
- `/admin/audit/*`

## 5.2 Analytics Endpoints

### `GET /admin/analytics/overview`
Query:
- `window`: `5m | 15m | 1h | 24h` (default `1h`)

Response:
```json
{
  "generated_at": "2026-03-30T12:00:00Z",
  "window": "1h",
  "kpis": {
    "active_users": 12840,
    "posts_per_min": 152,
    "comments_per_min": 403,
    "dms_per_min": 2201,
    "moderation_queue_open": 94,
    "api_error_rate": 0.013,
    "p95_latency_ms": 420
  },
  "alerts": []
}
```

### `GET /admin/analytics/populations`
Query:
- `dimension`: `country|language|account_type|platform|cohort`
- `window`
- `limit` (default 50)

### `GET /admin/analytics/subpopulations`
Query:
- `segment_id`
- `window`
- `compare_to`: `prev_window|7d_avg|28d_avg`

### `GET /admin/analytics/funnels/{name}`

### `GET /admin/analytics/retention`

### `GET /admin/analytics/stream` (SSE)
Event types:
- `kpi_update`
- `population_shift`
- `moderation_alert`
- `notification_delivery_update`
- `incident_state_change`

## 5.3 Moderation Endpoints

### `POST /admin/moderation/posts/{postId}/remove`
### `POST /admin/moderation/comments/{commentId}/remove`
### `POST /admin/moderation/posts/{postId}/ban-author`
### `POST /admin/moderation/profiles/{userId}/ban`
### `POST /admin/moderation/users/{userId}/suspend`
### `POST /admin/moderation/users/{userId}/unsuspend`
### `GET /admin/moderation/queue`
### `GET /admin/moderation/users/{userId}/history`

Write-body requirement:
```json
{
  "reason_code": "spam",
  "notes": "contains phishing link",
  "evidence_ids": ["uuid"],
  "idempotency_key": "uuid"
}
```

## 5.4 User Lifecycle Endpoints

### `GET /admin/users/{userId}`
### `POST /admin/users/{userId}/restrict`
### `POST /admin/users/{userId}/unrestrict`
### `POST /admin/users/{userId}/delete` (soft)
### `POST /admin/users/{userId}/hard-delete` (super-admin + step-up auth)
### `POST /admin/users/{userId}/revoke-sessions`

## 5.5 Notification Campaign Endpoints

### `POST /admin/notifications/campaigns` (draft)
### `PATCH /admin/notifications/campaigns/{campaignId}`
### `POST /admin/notifications/campaigns/{campaignId}/preview`
### `POST /admin/notifications/campaigns/{campaignId}/schedule`
### `POST /admin/notifications/campaigns/{campaignId}/send-now`
### `POST /admin/notifications/campaigns/{campaignId}/cancel`
### `GET /admin/notifications/campaigns/{campaignId}/status`
### `GET /admin/notifications/campaigns/{campaignId}/delivery-stream` (SSE)

Audience rules:
- include segments
- exclude segments
- frequency caps
- timezone-aware scheduling

## 5.6 App-View Endpoints

### `GET /admin/app-view/feed`
### `GET /admin/app-view/posts/{postId}`
### `GET /admin/app-view/profiles/{userId}`
### `GET /admin/app-view/threads/{threadId}`
### `GET /admin/app-view/groups/{groupId}`

Response contract pattern:
```json
{
  "entity": {},
  "adminOverlay": {
    "report_count": 27,
    "risk_tier": "high",
    "policy_flags": ["spam_cluster_linked"],
    "active_restrictions": 2
  }
}
```

## 5.7 Global Feed Control Endpoints

### `POST /admin/feed/global/force-push`

Force-pushes any post to the top of everyone's global feed regardless of original post time.

Request body:
```json
{
  "post_id": "uuid",
  "reason_code": "platform_announcement",
  "notes": "Spring launch post visibility boost",
  "idempotency_key": "uuid"
}
```

Behavior:
- Force-push reorders the post to position 1 at execution time and records a ranking override event.
- The action is **not a sticky pin** and does not create a persistent top-of-feed lock.
- After push, normal feed ranking resumes and newer/stronger-ranked posts can overtake.
- Post visibility rules still apply (deleted/takedown/private-ineligible content cannot be force-pushed).

### `GET /admin/feed/global/force-push-history`

Returns force-push events with actor, target post, reason, request/trace IDs, and resulting rank snapshot metadata.

---

## 6) Data Model Additions

Add these tables/entities:

- `admin_account`
- `admin_role_assignment`
- `admin_permission_grant`
- `admin_action_log`
- `admin_notification_campaign`
- `admin_notification_audience_rule`
- `admin_notification_send`
- `admin_global_feed_force_push_event`
- `admin_realtime_kpi_rollup_1m`
- `admin_population_rollup_5m`
- `admin_segment_registry`
- `admin_incident_annotation`

Indexing guidance:
- all log/event tables on `(created_at DESC)`
- enforcement history on `(user_id, created_at DESC)`
- campaign operations on `(campaign_id, status)`
- feed force-push events on `(created_at DESC, post_id)`
- rollups on `(dimension, window_start)`

Retention guidance:
- admin action logs: long retention + legal hold compatibility
- rollups: 30–180 days
- raw telemetry stream: policy-defined archival

---

## 7) Real-Time Architecture

1. Clients/server/workers emit canonical telemetry and business events.
2. Ingestion writes canonical stream and attempts.
3. Aggregation workers compute low-latency rollups.
4. Admin analytics endpoints read rollups + current operational state.
5. SSE publisher emits deltas to connected admin sessions.

Transport recommendation:
- **SSE first** (low complexity, strong fit for dashboard streams)
- introduce WebSocket only if/when bidirectional control channels are needed.

---

## 8) Security, Safety, and Compliance

1. Staff SSO + MFA mandatory.
2. Step-up auth for high-risk actions (`hard-delete`, mass sends, mass enforcement).
3. Least-privilege RBAC enforced in middleware and handler layers.
4. Immutable action logging with actor, target, reason, before/after, request/trace IDs.
5. Reason code required for all destructive writes.
6. Idempotency key required for all write endpoints.
7. Dual approval required for irreversible/high-blast-radius actions.
8. Field-level PII redaction in admin read models.
9. Alerting for anomalous admin behavior (off-hours mass actions, unusual access volume).
10. Force-push guardrails:
   - cooldown per post (default: one force-push per 24h),
   - cooldown per actor/team scope to prevent ranking abuse,
   - dual-approval above configured daily force-push threshold,
   - block force-push for policy-takedown/deleted content.

---

## 9) Error Contract and Status Codes

Error envelope:
```json
{
  "error": {
    "code": "ADMIN_PERMISSION_DENIED",
    "message": "Missing permission moderation.user.ban",
    "request_id": "req_...",
    "trace_id": "trc_..."
  }
}
```

Standard error codes:
- `ADMIN_AUTH_REQUIRED`
- `ADMIN_PERMISSION_DENIED`
- `ADMIN_STEP_UP_REQUIRED`
- `ADMIN_RATE_LIMITED`
- `TARGET_NOT_FOUND`
- `INVALID_REASON_CODE`
- `IDEMPOTENCY_CONFLICT`
- `CAMPAIGN_STATE_INVALID`
- `FORCE_PUSH_LIMIT_EXCEEDED`
- `FORCE_PUSH_TARGET_INELIGIBLE`

---

## 10) SLOs and Operational Metrics

- Dashboard stream freshness: <= 10s
- Snapshot endpoint p95 latency: <= 800ms
- Moderation write p95 latency: <= 500ms
- Campaign send acknowledgement: <= 5s
- Audit write reliability: 100% successful persistence

Track:
- admin action volume by role/scope
- permission denial rates
- destructive action counts
- notification delivery success/failure rates
- moderation queue SLA breaches
- force-push impressions/click-through
- ranking override saturation (% sessions impacted by force-push events)

---

## 11) Implementation Plan by Sprint

### Sprint 1 — Foundation
- Admin schema and RBAC middleware
- Admin route registration and controller scaffolds
- Admin action log persistence

### Sprint 2 — Analytics MVP
- `overview`, `populations`, `subpopulations`
- rollup workers + SSE stream

### Sprint 3 — Moderation and User Lifecycle
- content/user actions + queue/history
- soft delete and session revoke
- strict audit integration

### Sprint 4 — Notifications
- campaign CRUD/schedule/send/cancel
- live delivery status stream

### Sprint 5 — Feed Control + App View
- global force-push API and feed-ranker integration
- feed/profile/thread/group projections + admin overlays

### Sprint 6 — Hardening
- dual approvals, step-up auth, abuse-detection alerts
- load/perf tuning and runbook finalization

---

## 12) Definition of Done (v1)

- RBAC guards all `/admin/*` endpoints.
- Every admin write path is audited with structured before/after context.
- Real-time analytics stream operational in production.
- Moderation actions executable directly from content/profile/user context.
- Global notification campaigns can be created/sent/observed end-to-end.
- Global feed force-push tool can push any eligible historical post to rank #1 at execution time with full audit trail.
- App-view surfaces include admin overlays for core entities.
- On-call runbooks + incident and rollback procedures published.

---

## 13) OpenAPI Starter Skeleton (appendix)

```yaml
openapi: 3.1.0
info:
  title: Muses Admin API
  version: 1.0.0
paths:
  /admin/analytics/overview:
    get:
      operationId: getAdminOverview
      parameters:
        - in: query
          name: window
          schema:
            type: string
            enum: [5m, 15m, 1h, 24h]
      responses:
        '200':
          description: OK
  /admin/analytics/stream:
    get:
      operationId: streamAdminAnalytics
      responses:
        '200':
          description: text/event-stream
  /admin/moderation/posts/{postId}/remove:
    post:
      operationId: removePostAsAdmin
      parameters:
        - in: path
          name: postId
          required: true
          schema: { type: string }
      responses:
        '200': { description: OK }
  /admin/users/{userId}/delete:
    post:
      operationId: softDeleteUserAsAdmin
      parameters:
        - in: path
          name: userId
          required: true
          schema: { type: string }
      responses:
        '200': { description: OK }
  /admin/notifications/campaigns/{campaignId}/send-now:
    post:
      operationId: sendNotificationCampaignNow
      parameters:
        - in: path
          name: campaignId
          required: true
          schema: { type: string }
      responses:
        '200': { description: OK }
  /admin/feed/global/force-push:
    post:
      operationId: forcePushGlobalFeedPost
      responses:
        '200': { description: OK }
  /admin/feed/global/force-push-history:
    get:
      operationId: listGlobalFeedForcePushHistory
      responses:
        '200': { description: OK }
```
