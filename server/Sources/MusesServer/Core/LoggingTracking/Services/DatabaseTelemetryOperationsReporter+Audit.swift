import Fluent
import Foundation
import SQLKit

extension DatabaseTelemetryOperationsReporter {

    func recentAuditLogs(limit: Int = 100) async throws -> [TelemetryAuditLogSummary] {
        try await loadRows("""
        SELECT
            id AS "auditLogID",
            occurred_at AS "occurredAt",
            actor_type AS "actorType",
            actor_user_id AS "actorUserID",
            actor_admin_id AS "actorAdminID",
            target_type AS "targetType",
            target_id AS "targetID",
            action_name AS "actionName",
            request_id AS "requestID",
            trace_id AS "traceID",
            result,
            reason_code AS "reasonCode"
        FROM audit_log
        ORDER BY occurred_at DESC
        LIMIT \(max(1, limit))
        """, as: TelemetryAuditLogSummary.self)
    }

    func recentRequestTraces(limit: Int = 100) async throws -> [TelemetryRequestTraceSummary] {
        try await loadRows("""
        SELECT
            request_id AS "requestID",
            trace_id AS "traceID",
            route_name AS "routeName",
            method,
            user_id AS "userID",
            status_code AS "statusCode",
            started_at AS "startedAt",
            ended_at AS "endedAt",
            duration_ms AS "durationMs",
            db_duration_ms AS "dbDurationMs",
            cache_duration_ms AS "cacheDurationMs",
            external_io_duration_ms AS "externalIODurationMs",
            rate_limited AS "rateLimited",
            error_fingerprint AS "errorFingerprint"
        FROM request_trace
        ORDER BY started_at DESC
        LIMIT \(max(1, limit))
        """, as: TelemetryRequestTraceSummary.self)
    }

    func recentRequestSpans(limit: Int = 100) async throws -> [TelemetryRequestSpanSummary] {
        try await loadRows("""
        SELECT
            id AS "spanID",
            trace_id AS "traceID",
            span_id AS "requestSpanID",
            parent_span_id AS "parentSpanID",
            span_type AS "spanType",
            name,
            started_at AS "startedAt",
            ended_at AS "endedAt",
            duration_ms AS "durationMs",
            status,
            metadata_json::text AS "metadataJSON"
        FROM request_span
        ORDER BY started_at DESC, id DESC
        LIMIT \(max(1, limit))
        """, as: TelemetryRequestSpanSummary.self)
    }

    func recentClientCrashReports(limit: Int = 100) async throws -> [TelemetryClientCrashReportSummary] {
        try await loadRows("""
        SELECT
            client_crash_report.id AS "crashReportID",
            client_crash_report.error_event_id AS "errorEventID",
            error_event.occurred_at AS "occurredAt",
            error_event.received_at AS "receivedAt",
            error_event.error_code AS "errorCode",
            error_event.severity AS severity,
            error_event.app_version AS "appVersion",
            error_event.build_number AS "buildNumber",
            client_crash_report.crash_type AS "crashType",
            client_crash_report.signal_name AS "signalName",
            client_crash_report.thread_name AS "threadName",
            client_crash_report.stacktrace_sanitized AS "stacktraceSanitized",
            client_crash_report.binary_images_json::text AS "binaryImagesJSON",
            client_crash_report.last_breadcrumb_at AS "lastBreadcrumbAt",
            client_crash_report.app_uptime_ms AS "appUptimeMs",
            error_event.fingerprint AS fingerprint,
            COALESCE(error_event.metadata_json::jsonb->>'runbook_owner', '') AS "runbookOwner",
            COALESCE(error_event.metadata_json::jsonb->>'owning_team', '') AS "owningTeam"
        FROM client_crash_report
        INNER JOIN error_event ON error_event.id = client_crash_report.error_event_id
        ORDER BY error_event.occurred_at DESC, error_event.received_at DESC
        LIMIT \(max(1, limit))
        """, as: TelemetryClientCrashReportSummary.self)
    }

    func incidentTimeline(incidentID: UUID, limit: Int = 100) async throws -> [TelemetryIncidentTimelineEventSummary] {
        try await loadRows("""
        SELECT
            id AS "timelineEventID",
            incident_id AS "incidentID",
            event_at AS "eventAt",
            event_type AS "eventType",
            actor,
            details_json::text AS "detailsJSON"
        FROM incident_timeline_event
        WHERE incident_id = \(sqlLiteral(incidentID.uuidString))::uuid
        ORDER BY event_at DESC, id DESC
        LIMIT \(max(1, limit))
        """, as: TelemetryIncidentTimelineEventSummary.self)
    }

    func recentClientDiagnosticSnapshots(limit: Int = 100) async throws -> [TelemetryClientDiagnosticSnapshotSummary] {
        try await loadRows("""
        SELECT
            id AS "snapshotID",
            user_id AS "userID",
            session_id AS "sessionID",
            device_id AS "deviceID",
            captured_at AS "capturedAt",
            app_version AS "appVersion",
            build_number AS "buildNumber",
            os_version AS "osVersion",
            network_type AS "networkType",
            battery_state AS "batteryState",
            thermal_state AS "thermalState",
            memory_warning_count AS "memoryWarningCount",
            offline_queue_depth AS "offlineQueueDepth",
            feature_flags_json::text AS "featureFlagsJSON",
            snapshot_json::text AS "snapshotJSON"
        FROM client_diagnostic_snapshot
        ORDER BY captured_at DESC, id DESC
        LIMIT \(max(1, limit))
        """, as: TelemetryClientDiagnosticSnapshotSummary.self)
    }
}
