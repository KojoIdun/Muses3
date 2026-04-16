import Fluent
import Foundation
import SQLKit

extension DatabaseTelemetryOperationsReporter {

    func securityIncidents(limit: Int = 20) async throws -> [TelemetrySecurityIncidentSummary] {
        try await loadRows("""
        SELECT
            id AS "incidentID",
            created_at AS "createdAt",
            incident_type AS "incidentType",
            severity,
            status,
            primary_user_id AS "primaryUserID",
            linked_audit_log_id AS "linkedAuditLogID",
            linked_error_fingerprint AS "linkedErrorFingerprint",
            summary,
            resolved_at AS "resolvedAt"
        FROM security_incident
        ORDER BY
            CASE status
                WHEN 'open' THEN 0
                WHEN 'investigating' THEN 1
                WHEN 'monitoring' THEN 2
                WHEN 'resolved' THEN 3
                ELSE 4
            END ASC,
            CASE severity
                WHEN 'critical' THEN 0
                WHEN 'error' THEN 1
                WHEN 'warning' THEN 2
                ELSE 3
            END ASC,
            created_at DESC
        LIMIT \(max(1, limit))
        """, as: TelemetrySecurityIncidentSummary.self)
    }

    func resolveSecurityIncident(id: UUID, resolvedBy: String, resolutionNote: String?) async throws -> TelemetrySecurityIncidentResolution? {
        guard let sqlDatabase = database as? any SQLDatabase else {
            return nil
        }

        let resolvedAt = now()
        let update = """
        UPDATE security_incident
        SET status = 'resolved',
            resolved_at = \(sqlLiteral(resolvedAt))
        WHERE id = \(sqlLiteral(id.uuidString))::uuid
        RETURNING id AS "incidentID", status, resolved_at AS "resolvedAt", \(sqlLiteral(resolvedBy)) AS "resolvedBy", \(nullableLiteral(resolutionNote)) AS "resolutionNote"
        """

        guard let resolution = try await sqlDatabase.raw("\(unsafeRaw: update)").first(decoding: TelemetrySecurityIncidentResolution.self) else {
            return nil
        }

        let timelineInsert = """
        INSERT INTO incident_timeline_event
            (id, incident_id, event_at, event_type, actor, details_json)
        VALUES
            (\(sqlLiteral(UUID().uuidString))::uuid, \(sqlLiteral(id.uuidString))::uuid, \(sqlLiteral(resolvedAt)), 'resolved', \(sqlLiteral(resolvedBy)), \(jsonLiteral(["resolution_note": resolutionNote ?? "", "status": "resolved"])))
        """
        try await sqlDatabase.raw("\(unsafeRaw: timelineInsert)").run()
        return resolution
    }

    func abuseSignals(limit: Int = 100) async throws -> [TelemetryAbuseSignalSummary] {
        try await loadRows("""
        SELECT
            id AS "signalID",
            occurred_at AS "occurredAt",
            signal_type AS "signalType",
            user_id AS "userID",
            session_id AS "sessionID",
            device_id AS "deviceID",
            request_id AS "requestID",
            risk_score AS "riskScore",
            action_taken AS "actionTaken"
        FROM abuse_signal_event
        ORDER BY risk_score DESC, occurred_at DESC
        LIMIT \(max(1, limit))
        """, as: TelemetryAbuseSignalSummary.self)
    }

    func recordAbuseSignalAction(id: UUID, actionTaken: String) async throws -> TelemetryAbuseSignalActionUpdate? {
        guard let sqlDatabase = database as? any SQLDatabase else {
            return nil
        }

        let update = """
        UPDATE abuse_signal_event
        SET action_taken = \(sqlLiteral(actionTaken))
        WHERE id = \(sqlLiteral(id.uuidString))::uuid
        RETURNING id AS "signalID", action_taken AS "actionTaken"
        """
        return try await sqlDatabase.raw("\(unsafeRaw: update)").first(decoding: TelemetryAbuseSignalActionUpdate.self)
    }
}
