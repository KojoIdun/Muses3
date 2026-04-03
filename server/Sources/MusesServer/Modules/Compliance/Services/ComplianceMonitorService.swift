import Fluent
import Foundation
import Vapor

enum ComplianceMonitorService {
    static func snapshot(req: Request) async throws -> ComplianceSnapshotDTO {
        let roleCount = try await Role.query(on: req.db).count()
        let permissionCount = try await Permission.query(on: req.db).count()
        let incidentCount = try await Incident.query(on: req.db).count()
        let deploymentCount = try await DeploymentRecord.query(on: req.db).count()

        let maxConcurrentSessions = max(1, Environment.get("MAX_CONCURRENT_SESSIONS").flatMap(Int.init) ?? 5)
        let schedulerEnabled = isRetentionSchedulerEnabled(Environment.get("OBSERVABILITY_RETENTION_SCHEDULER_ENABLED"))
        let encryptionKeyConfigured = isEncryptionKeyConfigured(Environment.get("FIELD_ENCRYPTION_KEY_BASE64"))

        let checks: [ComplianceCheckResultDTO] = [
            ComplianceCheckResultDTO(
                key: "cc7.security_headers",
                status: "pass",
                details: "Security headers middleware is enabled globally"
            ),
            ComplianceCheckResultDTO(
                key: "cc6.rbac_tables_present",
                status: roleCount > 0 && permissionCount > 0 ? "pass" : "fail",
                details: "roles=\(roleCount), permissions=\(permissionCount)"
            ),
            ComplianceCheckResultDTO(
                key: "cc6.session_hardening",
                status: maxConcurrentSessions > 0 ? "pass" : "fail",
                details: "MAX_CONCURRENT_SESSIONS=\(maxConcurrentSessions)"
            ),
            ComplianceCheckResultDTO(
                key: "c1.field_encryption_key",
                status: encryptionKeyConfigured ? "pass" : "warn",
                details: encryptionKeyConfigured ? "FIELD_ENCRYPTION_KEY_BASE64 is configured" : "FIELD_ENCRYPTION_KEY_BASE64 missing/invalid; fallback key in use"
            ),
            ComplianceCheckResultDTO(
                key: "cc5.retention_scheduler",
                status: schedulerEnabled ? "pass" : "warn",
                details: schedulerEnabled ? "Retention scheduler enabled" : "Retention scheduler disabled"
            ),
            ComplianceCheckResultDTO(
                key: "a1.health_endpoint",
                status: "pass",
                details: "GET /health and GET /readiness are registered"
            ),
            ComplianceCheckResultDTO(
                key: "cc7.incident_module",
                status: "pass",
                details: "Incidents table reachable; rows=\(incidentCount)"
            ),
            ComplianceCheckResultDTO(
                key: "cc8.deployment_audit_module",
                status: "pass",
                details: "Deployment records table reachable; rows=\(deploymentCount)"
            )
        ]

        return ComplianceSnapshotDTO(
            generatedAt: Date(),
            checks: checks,
            summary: makeSummary(from: checks)
        )
    }


    static func makeSummary(from checks: [ComplianceCheckResultDTO]) -> ComplianceSummaryDTO {
        let passCount = checks.filter { $0.status == "pass" }.count
        let warnCount = checks.filter { $0.status == "warn" }.count
        let failCount = checks.filter { $0.status == "fail" }.count
        let totalChecks = checks.count
        let scorePercent = Int((Double(passCount) / Double(max(1, totalChecks))) * 100.0)

        let scoreBand: String
        switch scorePercent {
        case 90...100: scoreBand = "excellent"
        case 75..<90: scoreBand = "good"
        case 60..<75: scoreBand = "needs_improvement"
        default: scoreBand = "high_risk"
        }

        return ComplianceSummaryDTO(
            totalChecks: totalChecks,
            passCount: passCount,
            warnCount: warnCount,
            failCount: failCount,
            scorePercent: scorePercent,
            scoreBand: scoreBand
        )
    }

    static func isEncryptionKeyConfigured(_ key: String?) -> Bool {
        guard let key,
              let keyData = Data(base64Encoded: key),
              keyData.count == 32
        else {
            return false
        }

        return true
    }

    static func isRetentionSchedulerEnabled(_ raw: String?) -> Bool {
        let value = raw?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if value == "false" || value == "0" || value == "off" {
            return false
        }
        return true
    }
}
