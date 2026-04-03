import Fluent
import Foundation
import Vapor

enum ComplianceEvidenceService {
    static func gather(req: Request) async throws -> ComplianceEvidenceResponseDTO {
        let now = Date()

        let roleCount = try await Role.query(on: req.db).count()
        let permissionCount = try await Permission.query(on: req.db).count()
        let userRoleCount = try await UserRole.query(on: req.db).count()
        let sessionCount = try await Session.query(on: req.db).count()
        let activeSessionCount = try await Session.query(on: req.db)
            .filter(\.$expiresAt > now)
            .filter(\.$revokedAt == nil)
            .count()
        let incidentCount = try await Incident.query(on: req.db).count()
        let deploymentCount = try await DeploymentRecord.query(on: req.db).count()

        let maxConcurrentSessions = max(1, Environment.get("MAX_CONCURRENT_SESSIONS").flatMap(Int.init) ?? 5)
        let encryptionKeyConfigured = ComplianceMonitorService.isEncryptionKeyConfigured(Environment.get("FIELD_ENCRYPTION_KEY_BASE64"))
        let retentionSchedulerEnabled = ComplianceMonitorService.isRetentionSchedulerEnabled(Environment.get("OBSERVABILITY_RETENTION_SCHEDULER_ENABLED"))

        let evidenceItems: [ComplianceEvidenceItemDTO] = [
            ComplianceEvidenceItemDTO(
                control: "CC7.SecurityHeaders",
                state: "implemented",
                observedAt: now,
                evidence: [
                    "middleware": "SecurityHeadersMiddleware",
                    "headers": "HSTS,CSP,X-Frame-Options,X-Content-Type-Options,Referrer-Policy"
                ]
            ),
            ComplianceEvidenceItemDTO(
                control: "CC6.RBAC",
                state: (roleCount > 0 && permissionCount > 0) ? "implemented" : "degraded",
                observedAt: now,
                evidence: [
                    "roles_count": String(roleCount),
                    "permissions_count": String(permissionCount),
                    "user_roles_count": String(userRoleCount),
                    "mode": Environment.get("RBAC_ENFORCEMENT_MODE") ?? "enforce"
                ]
            ),
            ComplianceEvidenceItemDTO(
                control: "CC6.SessionHardening",
                state: "implemented",
                observedAt: now,
                evidence: [
                    "max_concurrent_sessions": String(maxConcurrentSessions),
                    "total_sessions": String(sessionCount),
                    "active_sessions": String(activeSessionCount)
                ]
            ),
            ComplianceEvidenceItemDTO(
                control: "C1.FieldEncryption",
                state: encryptionKeyConfigured ? "implemented" : "degraded",
                observedAt: now,
                evidence: [
                    "key_configured": String(encryptionKeyConfigured),
                    "key_env": "FIELD_ENCRYPTION_KEY_BASE64"
                ]
            ),
            ComplianceEvidenceItemDTO(
                control: "CC5.Retention",
                state: retentionSchedulerEnabled ? "implemented" : "degraded",
                observedAt: now,
                evidence: [
                    "scheduler_enabled": String(retentionSchedulerEnabled),
                    "interval_hours": Environment.get("OBSERVABILITY_RETENTION_INTERVAL_HOURS") ?? "24",
                    "retention_days": Environment.get("OBSERVABILITY_RETENTION_DAYS") ?? "30"
                ]
            ),
            ComplianceEvidenceItemDTO(
                control: "A1.HealthMonitoring",
                state: "implemented",
                observedAt: now,
                evidence: [
                    "liveness_endpoint": "GET /health",
                    "readiness_endpoint": "GET /readiness"
                ]
            ),
            ComplianceEvidenceItemDTO(
                control: "CC7.IncidentResponseModule",
                state: "implemented",
                observedAt: now,
                evidence: [
                    "incidents_count": String(incidentCount),
                    "endpoint": "POST /incidents"
                ]
            ),
            ComplianceEvidenceItemDTO(
                control: "CC8.ChangeManagementModule",
                state: "implemented",
                observedAt: now,
                evidence: [
                    "deployments_count": String(deploymentCount),
                    "endpoint": "POST /deployments"
                ]
            )
        ]

        return ComplianceEvidenceResponseDTO(
            generatedAt: now,
            environment: req.application.environment.name,
            items: evidenceItems
        )
    }
}
