# SOC 2 Phase 1 Operations Runbook

## 1) RBAC Rollout

### Modes
- `RBAC_ENFORCEMENT_MODE=enforce` (default): deny unauthorized requests.
- `RBAC_ENFORCEMENT_MODE=audit`: allow requests but log policy violations.

### Rollout sequence
1. Start in `audit` mode for production soak.
2. Review `rbac.audit.*` warning logs for 48-72 hours.
3. Fix missing role assignments/permission mappings.
4. Switch to `enforce` mode.

## 2) Session Security

### Concurrent session policy
- `MAX_CONCURRENT_SESSIONS` controls max active sessions per user.
- Oldest active sessions are revoked when limit is exceeded.

### Session management endpoints
- List sessions: `GET /auth/sessions`
- Revoke one session: `POST /auth/sessions/revoke`
- Revoke all sessions: `POST /auth/sessions/revoke-all`
- Effect: revocation marks sessions with `revoked_at` and reason.

### Session audit evidence
- Table: `session_audit`
- Event types emitted: `session.issued`, `session.authenticated`, `session.revoked.concurrent_limit`, `session.revoked.user_request`.

## 3) Incident Response Operations

### Create incident
- Endpoint: `POST /incidents`
- Required permission: `incident.manage`
- Allowed severities: `low|medium|high|critical`

### Status transitions
- Endpoint: `PATCH /incidents/:incidentID/status`
- Allowed statuses: `open|acknowledged|resolved`
- `acknowledged` sets `acknowledged_at`
- `resolved` sets `resolved_at` (and `acknowledged_at` if absent)

### Incident/Deployment listing filters
- `GET /incidents` supports `status`, `severity`, `page`, `perPage`.
- `GET /incidents/open` returns only open incidents with optional severity + pagination.
- `GET /deployments` supports `environment`, `versionPrefix`, `page`, `perPage`.
- `GET /deployments/recent` returns recent deployments (default top 5, max 25).

### Integrity verification
- `GET /incidents/:incidentID/verify-integrity` validates stored incident hash against canonical payload hash.
- `GET /deployments/:deploymentID/verify-integrity` validates stored deployment hash against canonical payload hash.
- Hashing uses SHA-256 over canonical field order.

## 4) Deployment Audit Trail

### Record deployment
- Endpoint: `POST /deployments`
- Required permission: `deployment.manage`
- Captures version, environment, actor, notes, and timestamp.

## 5) API edge protections

### Global rate limiting
- Middleware: `GlobalRateLimitMiddleware`
- Controls: `GLOBAL_RATE_LIMIT_PER_WINDOW`, `GLOBAL_RATE_LIMIT_WINDOW_SECONDS`
- Emits headers: `X-RateLimit-Remaining`, `X-RateLimit-Reset`

### CORS
- Middleware: `CORSMiddleware`
- Controls: `CORS_ALLOW_ORIGIN`, `CORS_ALLOW_METHODS`, `CORS_ALLOW_HEADERS`

## 6) Health and Readiness

- `GET /health`: liveness (`{"status":"ok"}`).
- `GET /readiness`: dependency readiness summary (database and key table checks).

## 6) Compliance + Retention

### Compliance snapshot
- Endpoint: `GET /compliance/status`
- Required permission: `compliance.view`
- Returns per-control checks plus summary score (`pass/warn/fail`, score percent, score band).

### Control evidence export
- Endpoint: `GET /compliance/evidence`
- Required permission: `compliance.view`
- Returns point-in-time evidence payload for implemented Phase 1 controls.

### Retention run
- Endpoint: `POST /compliance/retention/run`
- Dry-run endpoint: `POST /compliance/retention/dry-run`
- Retention days: `OBSERVABILITY_RETENTION_DAYS` (default 30)
- Deletes stale request traces, audit logs, and error events.

### Scheduler controls
- `OBSERVABILITY_RETENTION_SCHEDULER_ENABLED` (default enabled)
- `OBSERVABILITY_RETENTION_INTERVAL_HOURS` (default 24)
- Scheduler starts on app boot and stops on shutdown.
