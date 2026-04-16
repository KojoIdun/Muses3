import Fluent
import Foundation
import SQLKit

extension DatabaseTelemetryOperationsReporter {

    func topErrorFingerprints(limit: Int = 20) async throws -> [TelemetryErrorFingerprintSummary] {
        try await loadRows("""
        SELECT
            id AS "fingerprintID",
            fingerprint,
            current_status AS "currentStatus",
            severity,
            title,
            owning_team AS "owningTeam",
            runbook_url AS "runbookURL",
            runbook_owner AS "runbookOwner",
            latest_error_code AS "latestErrorCode",
            latest_message_sanitized AS "latestMessageSanitized",
            regression_count AS "regressionCount",
            first_seen_at AS "firstSeenAt",
            last_seen_at AS "lastSeenAt"
        FROM error_fingerprint
        ORDER BY
            CASE current_status
                WHEN 'open' THEN 0
                WHEN 'acknowledged' THEN 1
                WHEN 'monitoring' THEN 2
                WHEN 'resolved' THEN 3
                WHEN 'ignored' THEN 4
                ELSE 5
            END ASC,
            CASE severity
                WHEN 'critical' THEN 0
                WHEN 'error' THEN 1
                WHEN 'warning' THEN 2
                ELSE 3
            END ASC,
            regression_count DESC,
            last_seen_at DESC
        LIMIT \(max(1, limit))
        """, as: TelemetryErrorFingerprintSummary.self)
    }

    func updateErrorFingerprintStatus(id: UUID, status: String, changedBy: String) async throws -> TelemetryErrorFingerprintStatusUpdate? {
        guard let sqlDatabase = database as? any SQLDatabase else {
            return nil
        }

        let update = """
        UPDATE error_fingerprint
        SET current_status = \(sqlLiteral(status))
        WHERE id = \(sqlLiteral(id.uuidString))::uuid
        RETURNING id AS "fingerprintID", current_status AS "currentStatus", \(sqlLiteral(changedBy)) AS "changedBy"
        """
        return try await sqlDatabase.raw("\(unsafeRaw: update)").first(decoding: TelemetryErrorFingerprintStatusUpdate.self)
    }

    func userErrorCases(limit: Int = 20) async throws -> [TelemetryUserErrorCaseSummary] {
        try await loadRows("""
        SELECT
            id AS "caseID",
            user_id AS "userID",
            primary_fingerprint_id AS "primaryFingerprintID",
            opened_at AS "openedAt",
            last_seen_at AS "lastSeenAt",
            status,
            support_ticket_id AS "supportTicketID",
            summary,
            resolution_notes AS "resolutionNotes"
        FROM user_error_case
        ORDER BY
            CASE status
                WHEN 'open' THEN 0
                WHEN 'investigating' THEN 1
                WHEN 'monitoring' THEN 2
                WHEN 'resolved' THEN 3
                ELSE 4
            END ASC,
            last_seen_at DESC,
            opened_at DESC
        LIMIT \(max(1, limit))
        """, as: TelemetryUserErrorCaseSummary.self)
    }

    func resolveUserErrorCase(id: UUID, supportTicketID: String?, resolutionNotes: String?) async throws -> TelemetryUserErrorCaseResolution? {
        guard let sqlDatabase = database as? any SQLDatabase else {
            return nil
        }

        let update = """
        UPDATE user_error_case
        SET status = 'resolved',
            support_ticket_id = \(nullableLiteral(supportTicketID)),
            resolution_notes = \(nullableLiteral(resolutionNotes))
        WHERE id = \(sqlLiteral(id.uuidString))::uuid
        RETURNING id AS "caseID", status, support_ticket_id AS "supportTicketID", resolution_notes AS "resolutionNotes"
        """
        return try await sqlDatabase.raw("\(unsafeRaw: update)").first(decoding: TelemetryUserErrorCaseResolution.self)
    }

    func eventCatalogEntries(limit: Int = 100) async throws -> [TelemetryEventCatalogEntrySummary] {
        try await loadRows("""
        SELECT
            event_name AS "eventName",
            event_family AS "eventFamily",
            owning_team AS "owningTeam",
            feature_area AS "featureArea",
            schema_version AS "schemaVersion",
            privacy_class AS "privacyClass",
            retention_policy AS "retentionPolicy",
            sampling_policy AS "samplingPolicy",
            status
        FROM event_catalog
        ORDER BY feature_area ASC, event_name ASC, schema_version DESC
        LIMIT \(max(1, limit))
        """, as: TelemetryEventCatalogEntrySummary.self)
    }

    func errorCodeCatalogEntries(limit: Int = 100) async throws -> [TelemetryErrorCodeCatalogEntrySummary] {
        try await loadRows("""
        SELECT
            error_code AS "errorCode",
            error_category AS "errorCategory",
            severity_default AS "severityDefault",
            retryable_default AS "retryableDefault",
            user_visible_default AS "userVisibleDefault",
            runbook_url AS "runbookURL",
            runbook_owner AS "runbookOwner",
            owner_team AS "ownerTeam"
        FROM error_code_catalog
        ORDER BY owner_team ASC, error_code ASC
        LIMIT \(max(1, limit))
        """, as: TelemetryErrorCodeCatalogEntrySummary.self)
    }
}
