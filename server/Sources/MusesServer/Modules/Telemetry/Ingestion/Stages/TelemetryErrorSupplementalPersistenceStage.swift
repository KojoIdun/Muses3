import Crypto
import Foundation
import SQLKit
import Vapor

struct TelemetryErrorSupplementalPersistenceStage {
    func persistErrorSupplements(
        _ event: IncomingTelemetryEvent,
        on app: Application
    ) async throws {
        try await persistClientCrashReportIfPresent(for: event, on: app)
        try await persistErrorOccurrenceContextIfPresent(for: event, on: app)
        try await persistClientDiagnosticSnapshotIfPresent(for: event, on: app)
        try await persistAnalyticsSessionFact(for: event, on: app)
        try await persistRequestSpanIfPresent(for: event.payload, occurredAt: event.occurredAt, on: app)
        try await updateReleaseErrorBudgetIfNeeded(for: event, on: app)

        let fingerprintID = try await upsertErrorFingerprint(for: event, on: app)
        try await updateErrorFingerprintImpactDaily(for: event, fingerprintID: fingerprintID, on: app)
        try await upsertUserErrorCaseIfNeeded(for: event, fingerprintID: fingerprintID, on: app)
        try await upsertSecurityIncidentIfNeeded(for: event, on: app)
    }

    private func persistClientCrashReportIfPresent(for event: IncomingTelemetryEvent, on app: Application) async throws {
        guard TelemetryIngressSupport.isClientCrashReport(event) else {
            return
        }
        guard let sqlDatabase = app.db as? any SQLDatabase else {
            return
        }

        let stacktrace = event.payload["stacktrace_sanitized"]
            ?? event.payload["stacktrace"]
            ?? event.payload["stack_top"]
            ?? event.payload["top_frame"]
            ?? event.payload["message"]
            ?? event.name
        let lastBreadcrumbAt = parseDate(event.payload["last_breadcrumb_at"]) ?? event.occurredAt
        let binaryImagesJSON = TelemetryIngressSupport.compactJSONObjectString(for: event.payload["binary_images_json"])

        let insert = """
        INSERT INTO client_crash_report
            (id, error_event_id, crash_type, signal_name, thread_name, stacktrace_sanitized, binary_images_json, last_breadcrumb_at, app_uptime_ms)
        VALUES
            (
                \(sqlLiteral(event.id.uuidString))::uuid,
                \(sqlLiteral(event.id.uuidString))::uuid,
                \(sqlLiteral(event.payload["crash_type"] ?? event.payload["exception_type"] ?? "client_crash")),
                \(nullableLiteral(event.payload["signal_name"])),
                \(nullableLiteral(event.payload["thread_name"])),
                \(sqlLiteral(stacktrace)),
                \(jsonColumnLiteral(binaryImagesJSON)),
                \(sqlLiteral(lastBreadcrumbAt)),
                \(nullableIntLiteral(event.payload["app_uptime_ms"]))
            )
        ON CONFLICT (error_event_id) DO UPDATE SET
            crash_type = EXCLUDED.crash_type,
            signal_name = EXCLUDED.signal_name,
            thread_name = EXCLUDED.thread_name,
            stacktrace_sanitized = EXCLUDED.stacktrace_sanitized,
            binary_images_json = EXCLUDED.binary_images_json,
            last_breadcrumb_at = EXCLUDED.last_breadcrumb_at,
            app_uptime_ms = EXCLUDED.app_uptime_ms
        """
        try await sqlDatabase.raw("\(unsafeRaw: insert)").run()
    }

    private func persistAnalyticsSessionFact(for event: IncomingTelemetryEvent, on app: Application) async throws {
        guard let sessionID = event.payload["session_id"], sessionID.isEmpty == false else {
            return
        }
        guard let sqlDatabase = app.db as? any SQLDatabase else {
            return
        }

        let anonymousID = event.payload["anonymous_id"] ?? sessionID
        let criticalErrorIncrement = event.payload["severity"] == "critical" ? 1 : 0
        let platform = TelemetryIngressSupport.inferredRuntime(for: event)
        let insert = """
        INSERT INTO analytics_session_fact
            (id, session_id, user_id, anonymous_id, started_at, ended_at, duration_ms, app_version, platform, network_profile, crashed, foreground_count, screen_view_count, error_count, critical_error_count)
        VALUES
            (
                \(sqlLiteral(sessionID)),
                \(sqlLiteral(sessionID)),
                \(nullableUUIDLiteral(event.payload["user_id"] ?? event.actorID?.uuidString)),
                \(sqlLiteral(anonymousID)),
                \(sqlLiteral(event.occurredAt)),
                \(sqlLiteral(event.occurredAt)),
                0,
                \(nullableLiteral(event.payload["app_version"])),
                \(sqlLiteral(platform)),
                \(nullableLiteral(event.payload["network_type"])),
                \(boolLiteral(TelemetryIngressSupport.isClientCrashReport(event))),
                0,
                0,
                1,
                \(criticalErrorIncrement)
            )
        ON CONFLICT (session_id) DO UPDATE SET
            user_id = COALESCE(analytics_session_fact.user_id, EXCLUDED.user_id),
            ended_at = GREATEST(analytics_session_fact.ended_at, EXCLUDED.ended_at),
            duration_ms = GREATEST(
                analytics_session_fact.duration_ms,
                CAST(EXTRACT(EPOCH FROM (GREATEST(analytics_session_fact.ended_at, EXCLUDED.ended_at) - LEAST(analytics_session_fact.started_at, EXCLUDED.started_at))) * 1000 AS INTEGER)
            ),
            app_version = COALESCE(EXCLUDED.app_version, analytics_session_fact.app_version),
            network_profile = COALESCE(EXCLUDED.network_profile, analytics_session_fact.network_profile),
            crashed = analytics_session_fact.crashed OR EXCLUDED.crashed,
            error_count = analytics_session_fact.error_count + EXCLUDED.error_count,
            critical_error_count = analytics_session_fact.critical_error_count + EXCLUDED.critical_error_count
        """
        try await sqlDatabase.raw("\(unsafeRaw: insert)").run()
    }

    private func persistRequestSpanIfPresent(
        for payload: [String: String],
        occurredAt: Date,
        on app: Application
    ) async throws {
        guard let traceID = payload["trace_id"],
              let spanID = payload["span_id"],
              traceID.isEmpty == false,
              spanID.isEmpty == false else {
            return
        }
        guard let sqlDatabase = app.db as? any SQLDatabase else {
            return
        }

        let metadataJSON = compactPayloadJSON(payload)
        let durationMs = Int(payload["duration_ms"] ?? "") ?? Int(payload["db_duration_ms"] ?? "") ?? 0
        let endedAt = parseDate(payload["ended_at"]) ?? occurredAt
        let startedAt = parseDate(payload["started_at"]) ?? endedAt.addingTimeInterval(-Double(durationMs) / 1000)
        let insert = """
        INSERT INTO request_span
            (id, trace_id, span_id, parent_span_id, span_type, name, started_at, ended_at, duration_ms, status, metadata_json)
        VALUES
            (
                \(sqlLiteral(requestSpanRowID(traceID: traceID, spanID: spanID).uuidString))::uuid,
                \(sqlLiteral(traceID)),
                \(sqlLiteral(spanID)),
                \(nullableLiteral(payload["parent_span_id"])),
                \(sqlLiteral(payload["span_type"] ?? "application")),
                \(sqlLiteral(payload["span_name"] ?? payload["operation"] ?? payload["route"] ?? payload["screen_or_route"] ?? "telemetry")),
                \(sqlLiteral(startedAt)),
                \(sqlLiteral(endedAt)),
                \(durationMs),
                \(sqlLiteral(payload["status"] ?? payload["span_status"] ?? "ok")),
                \(jsonColumnLiteral(metadataJSON))
            )
        ON CONFLICT (trace_id, span_id) DO UPDATE SET
            parent_span_id = EXCLUDED.parent_span_id,
            span_type = EXCLUDED.span_type,
            name = EXCLUDED.name,
            started_at = LEAST(request_span.started_at, EXCLUDED.started_at),
            ended_at = GREATEST(request_span.ended_at, EXCLUDED.ended_at),
            duration_ms = GREATEST(request_span.duration_ms, EXCLUDED.duration_ms),
            status = EXCLUDED.status,
            metadata_json = EXCLUDED.metadata_json
        """
        try await sqlDatabase.raw("\(unsafeRaw: insert)").run()
    }

    private func updateReleaseErrorBudgetIfNeeded(for event: IncomingTelemetryEvent, on app: Application) async throws {
        guard let sqlDatabase = app.db as? any SQLDatabase else {
            return
        }

        let runtime = TelemetryIngressSupport.inferredRuntime(for: event)
        let releaseVersion = event.payload["app_version"] ?? event.payload["server_release"] ?? "unknown"
        let dayBucket = isoDateString(from: event.occurredAt)
        let criticalIncrement = event.payload["severity"] == "critical" ? 1 : 0
        let sessionOrRequestSeed = ((event.payload["session_id"] != nil) || (event.payload["request_id"] != nil)) ? 1 : 0
        let insert = """
        INSERT INTO release_error_budget_daily
            (id, day_bucket, runtime, release_version, requests_or_sessions, error_events, critical_error_events, budget_target, budget_consumed, budget_remaining)
        VALUES
            (
                \(sqlLiteral(releaseBudgetRowID(dayBucket: dayBucket, runtime: runtime, releaseVersion: releaseVersion).uuidString))::uuid,
                \(sqlLiteral(dayBucket)),
                \(sqlLiteral(runtime)),
                \(sqlLiteral(releaseVersion)),
                \(sessionOrRequestSeed),
                1,
                \(criticalIncrement),
                0.01,
                \(criticalIncrement > 0 ? 1.0 : 0.1),
                \(criticalIncrement > 0 ? 0.0 : 0.9)
            )
        ON CONFLICT (day_bucket, runtime, release_version) DO UPDATE SET
            requests_or_sessions = GREATEST(release_error_budget_daily.requests_or_sessions, EXCLUDED.requests_or_sessions),
            error_events = release_error_budget_daily.error_events + 1,
            critical_error_events = release_error_budget_daily.critical_error_events + EXCLUDED.critical_error_events,
            budget_consumed = LEAST(
                1.0,
                (release_error_budget_daily.error_events + 1)::double precision
                / GREATEST(1, GREATEST(release_error_budget_daily.requests_or_sessions, EXCLUDED.requests_or_sessions))::double precision
                / 0.01
            ),
            budget_remaining = GREATEST(
                0.0,
                1.0 - LEAST(
                    1.0,
                    (release_error_budget_daily.error_events + 1)::double precision
                    / GREATEST(1, GREATEST(release_error_budget_daily.requests_or_sessions, EXCLUDED.requests_or_sessions))::double precision
                    / 0.01
                )
            )
        """
        try await sqlDatabase.raw("\(unsafeRaw: insert)").run()
    }

    private func upsertErrorFingerprint(for event: IncomingTelemetryEvent, on app: Application) async throws -> UUID? {
        guard let fingerprint = event.payload["error_fingerprint"], fingerprint.isEmpty == false else {
            return nil
        }
        guard let sqlDatabase = app.db as? any SQLDatabase else {
            return nil
        }

        let fingerprintID = stableUUID(namespace: "error-fingerprint", value: fingerprint)
        let title = event.payload["title"]
            ?? event.payload["error_title"]
            ?? event.payload["error_code"]
            ?? event.name
        let insert = """
        INSERT INTO error_fingerprint
            (id, fingerprint, first_seen_at, last_seen_at, current_status, severity, title, owning_team, runbook_url, runbook_owner, latest_error_code, latest_message_sanitized, regression_count)
        VALUES
            (
                \(sqlLiteral(fingerprintID.uuidString))::uuid,
                \(sqlLiteral(fingerprint)),
                \(sqlLiteral(event.occurredAt)),
                \(sqlLiteral(event.occurredAt)),
                'open',
                \(sqlLiteral(event.payload["severity"] ?? "error")),
                \(sqlLiteral(title)),
                \(sqlLiteral(event.payload["owning_team"] ?? "platform")),
                \(nullableLiteral(event.payload["runbook_url"])),
                \(sqlLiteral(event.payload["runbook_owner"] ?? "platform-oncall")),
                \(sqlLiteral(event.payload["error_code"] ?? event.name)),
                \(sqlLiteral(event.payload["message"] ?? event.payload["stacktrace_sanitized"] ?? event.name)),
                1
            )
        ON CONFLICT (fingerprint) DO UPDATE SET
            last_seen_at = GREATEST(error_fingerprint.last_seen_at, EXCLUDED.last_seen_at),
            severity = EXCLUDED.severity,
            title = EXCLUDED.title,
            owning_team = EXCLUDED.owning_team,
            runbook_url = EXCLUDED.runbook_url,
            runbook_owner = EXCLUDED.runbook_owner,
            latest_error_code = EXCLUDED.latest_error_code,
            latest_message_sanitized = EXCLUDED.latest_message_sanitized,
            regression_count = error_fingerprint.regression_count + 1
        """
        try await sqlDatabase.raw("\(unsafeRaw: insert)").run()
        return fingerprintID
    }

    private func updateErrorFingerprintImpactDaily(
        for event: IncomingTelemetryEvent,
        fingerprintID: UUID?,
        on app: Application
    ) async throws {
        guard let fingerprintID, let sqlDatabase = app.db as? any SQLDatabase else {
            return
        }

        let dayBucket = isoDateString(from: event.occurredAt)
        let userIncrement = event.payload["user_id"] != nil || event.actorID != nil ? 1 : 0
        let sessionIncrement = event.payload["session_id"] != nil ? 1 : 0
        let requestIncrement = event.payload["request_id"] != nil ? 1 : 0
        let crashIncrement = TelemetryIngressSupport.isClientCrashReport(event) ? 1 : 0
        let criticalIncrement = event.payload["severity"] == "critical" ? 1 : 0
        let insert = """
        INSERT INTO error_fingerprint_impact_daily
            (id, fingerprint_id, day_bucket, occurrence_count, affected_users, affected_sessions, affected_requests, crash_count, critical_count)
        VALUES
            (
                \(sqlLiteral(stableUUID(namespace: "error-fingerprint-impact", value: "\(fingerprintID.uuidString):\(dayBucket)").uuidString))::uuid,
                \(sqlLiteral(fingerprintID.uuidString))::uuid,
                \(sqlLiteral(dayBucket)),
                1,
                \(userIncrement),
                \(sessionIncrement),
                \(requestIncrement),
                \(crashIncrement),
                \(criticalIncrement)
            )
        ON CONFLICT (fingerprint_id, day_bucket) DO UPDATE SET
            occurrence_count = error_fingerprint_impact_daily.occurrence_count + 1,
            affected_users = error_fingerprint_impact_daily.affected_users + EXCLUDED.affected_users,
            affected_sessions = error_fingerprint_impact_daily.affected_sessions + EXCLUDED.affected_sessions,
            affected_requests = error_fingerprint_impact_daily.affected_requests + EXCLUDED.affected_requests,
            crash_count = error_fingerprint_impact_daily.crash_count + EXCLUDED.crash_count,
            critical_count = error_fingerprint_impact_daily.critical_count + EXCLUDED.critical_count
        """
        try await sqlDatabase.raw("\(unsafeRaw: insert)").run()
    }

    private func upsertUserErrorCaseIfNeeded(
        for event: IncomingTelemetryEvent,
        fingerprintID: UUID?,
        on app: Application
    ) async throws {
        guard let fingerprintID,
              let userIDValue = event.payload["user_id"] ?? event.actorID?.uuidString,
              UUID(uuidString: userIDValue) != nil,
              let sqlDatabase = app.db as? any SQLDatabase else {
            return
        }

        let caseID = stableUUID(namespace: "user-error-case", value: "\(userIDValue):\(fingerprintID.uuidString)")
        let summary = event.payload["message"] ?? event.payload["error_code"] ?? event.name
        let insert = """
        INSERT INTO user_error_case
            (id, user_id, primary_fingerprint_id, opened_at, last_seen_at, status, support_ticket_id, summary, resolution_notes)
        VALUES
            (
                \(sqlLiteral(caseID.uuidString))::uuid,
                \(sqlLiteral(userIDValue))::uuid,
                \(sqlLiteral(fingerprintID.uuidString))::uuid,
                \(sqlLiteral(event.occurredAt)),
                \(sqlLiteral(event.occurredAt)),
                'open',
                NULL,
                \(sqlLiteral(summary)),
                NULL
            )
        ON CONFLICT (id) DO UPDATE SET
            last_seen_at = GREATEST(user_error_case.last_seen_at, EXCLUDED.last_seen_at),
            summary = EXCLUDED.summary,
            status = CASE WHEN user_error_case.status = 'resolved' THEN 'monitoring' ELSE user_error_case.status END
        """
        try await sqlDatabase.raw("\(unsafeRaw: insert)").run()
    }

    private func upsertSecurityIncidentIfNeeded(for event: IncomingTelemetryEvent, on app: Application) async throws {
        guard shouldEscalateToSecurityIncident(event) else {
            return
        }
        guard let sqlDatabase = app.db as? any SQLDatabase else {
            return
        }

        let fingerprint = event.payload["error_fingerprint"] ?? event.payload["error_code"] ?? event.name
        let incidentID = stableUUID(namespace: "security-incident", value: fingerprint)
        let severity = event.payload["severity"] ?? "error"
        let summary = event.payload["message"] ?? event.payload["error_code"] ?? event.name
        let insert = """
        INSERT INTO security_incident
            (id, created_at, incident_type, severity, status, primary_user_id, linked_audit_log_id, linked_error_fingerprint, summary, details_json, resolved_at)
        VALUES
            (
                \(sqlLiteral(incidentID.uuidString))::uuid,
                \(sqlLiteral(event.occurredAt)),
                \(sqlLiteral(event.payload["error_category"] ?? "security")),
                \(sqlLiteral(severity)),
                'open',
                \(nullableUUIDLiteral(event.payload["user_id"] ?? event.actorID?.uuidString)),
                NULL,
                \(sqlLiteral(fingerprint)),
                \(sqlLiteral(summary)),
                \(jsonColumnLiteral(compactPayloadJSON(event.payload))),
                NULL
            )
        ON CONFLICT (id) DO UPDATE SET
            severity = EXCLUDED.severity,
            status = CASE WHEN security_incident.status = 'resolved' THEN 'monitoring' ELSE security_incident.status END,
            summary = EXCLUDED.summary,
            details_json = EXCLUDED.details_json
        """
        try await sqlDatabase.raw("\(unsafeRaw: insert)").run()

        let timelineInsert = """
        INSERT INTO incident_timeline_event
            (id, incident_id, event_at, event_type, actor, details_json)
        VALUES
            (
                \(sqlLiteral(stableUUID(namespace: "incident-timeline", value: "\(incidentID.uuidString):\(event.id.uuidString)").uuidString))::uuid,
                \(sqlLiteral(incidentID.uuidString))::uuid,
                \(sqlLiteral(event.occurredAt)),
                'error_observed',
                \(sqlLiteral(TelemetryIngressSupport.inferredRuntime(for: event))),
                \(jsonColumnLiteral(compactPayloadJSON([
                    "event_id": event.id.uuidString,
                    "error_code": event.payload["error_code"] ?? event.name,
                    "severity": severity,
                    "fingerprint": fingerprint
                ])))
            )
        ON CONFLICT DO NOTHING
        """
        try await sqlDatabase.raw("\(unsafeRaw: timelineInsert)").run()
    }

    private func persistErrorOccurrenceContextIfPresent(for event: IncomingTelemetryEvent, on app: Application) async throws {
        guard let sqlDatabase = app.db as? any SQLDatabase else {
            return
        }

        let breadcrumbJSON = TelemetryIngressSupport.compactJSONObjectString(for: event.payload["breadcrumbs_json"])
        let requestContextJSON = TelemetryIngressSupport.compactJSONObjectString(for: event.payload["request_context_json"])
        let deviceContextJSON = TelemetryIngressSupport.compactJSONObjectString(for: event.payload["device_context_json"])
        let featureFlagContextJSON = TelemetryIngressSupport.compactJSONObjectString(for: event.payload["feature_flags_json"])
        let localStateSnapshotJSON = TelemetryIngressSupport.compactJSONObjectString(for: event.payload["local_state_snapshot_json"])
        let stacktrace = event.payload["stacktrace_sanitized"] ?? event.payload["stacktrace"] ?? event.payload["stack_top"] ?? event.payload["top_frame"]

        guard breadcrumbJSON != nil
            || requestContextJSON != nil
            || deviceContextJSON != nil
            || featureFlagContextJSON != nil
            || localStateSnapshotJSON != nil
            || stacktrace != nil else {
            return
        }

        let insert = """
        INSERT INTO error_occurrence_context
            (id, error_event_id, breadcrumb_json, request_context_json, device_context_json, feature_flag_context_json, stacktrace_sanitized, local_state_snapshot_json)
        VALUES
            (
                \(sqlLiteral(event.id.uuidString))::uuid,
                \(sqlLiteral(event.id.uuidString))::uuid,
                \(jsonColumnLiteral(breadcrumbJSON)),
                \(jsonColumnLiteral(requestContextJSON)),
                \(jsonColumnLiteral(deviceContextJSON)),
                \(jsonColumnLiteral(featureFlagContextJSON)),
                \(nullableLiteral(stacktrace)),
                \(jsonColumnLiteral(localStateSnapshotJSON))
            )
        ON CONFLICT (error_event_id) DO UPDATE SET
            breadcrumb_json = EXCLUDED.breadcrumb_json,
            request_context_json = EXCLUDED.request_context_json,
            device_context_json = EXCLUDED.device_context_json,
            feature_flag_context_json = EXCLUDED.feature_flag_context_json,
            stacktrace_sanitized = EXCLUDED.stacktrace_sanitized,
            local_state_snapshot_json = EXCLUDED.local_state_snapshot_json
        """
        try await sqlDatabase.raw("\(unsafeRaw: insert)").run()
    }

    private func persistClientDiagnosticSnapshotIfPresent(for event: IncomingTelemetryEvent, on app: Application) async throws {
        guard TelemetryIngressSupport.isClientDiagnosticSnapshot(event) else {
            return
        }
        guard let sqlDatabase = app.db as? any SQLDatabase else {
            return
        }

        let snapshotID = UUID()
        let featureFlagsJSON = TelemetryIngressSupport.compactJSONObjectString(for: event.payload["feature_flags_json"])
        let snapshotJSON = TelemetryIngressSupport.compactJSONObjectString(for: event.payload["snapshot_json"])
        let capturedAt = parseDate(event.payload["captured_at"]) ?? event.occurredAt
        let insert = """
        INSERT INTO client_diagnostic_snapshot
            (id, user_id, session_id, device_id, captured_at, app_version, build_number, os_version, network_type, battery_state, thermal_state, memory_warning_count, offline_queue_depth, feature_flags_json, snapshot_json)
        VALUES
            (
                \(sqlLiteral(snapshotID.uuidString))::uuid,
                \(nullableUUIDLiteral(event.payload["user_id"] ?? event.actorID?.uuidString)),
                \(nullableLiteral(event.payload["session_id"])),
                \(sqlLiteral(event.payload["device_id"] ?? event.payload["installation_id"] ?? "unknown-device")),
                \(sqlLiteral(capturedAt)),
                \(nullableLiteral(event.payload["app_version"])),
                \(nullableLiteral(event.payload["build_number"])),
                \(nullableLiteral(event.payload["os_version"])),
                \(nullableLiteral(event.payload["network_type"])),
                \(nullableLiteral(event.payload["battery_state"])),
                \(nullableLiteral(event.payload["thermal_state"])),
                \(intLiteral(event.payload["memory_warning_count"] ?? "0")),
                \(intLiteral(event.payload["offline_queue_depth"] ?? "0")),
                \(jsonColumnLiteral(featureFlagsJSON)),
                \(jsonColumnLiteral(snapshotJSON))
            )
        """
        try await sqlDatabase.raw("\(unsafeRaw: insert)").run()
    }

    private func shouldEscalateToSecurityIncident(_ event: IncomingTelemetryEvent) -> Bool {
        let category = event.payload["error_category"]?.lowercased() ?? ""
        let code = event.payload["error_code"]?.lowercased() ?? ""
        let message = event.payload["message"]?.lowercased() ?? ""
        if category.contains("security") || category.contains("moderation") || category.contains("policy") {
            return true
        }
        if code.contains("blocked") || code.contains("abuse") || code.contains("auth_verification_failed") {
            return true
        }
        return message.contains("blocked") || message.contains("suspicious") || message.contains("abuse")
    }

    private func requestSpanRowID(traceID: String, spanID: String) -> UUID {
        stableUUID(namespace: "request-span", value: "\(traceID):\(spanID)")
    }

    private func releaseBudgetRowID(dayBucket: String, runtime: String, releaseVersion: String) -> UUID {
        stableUUID(namespace: "release-budget", value: "\(dayBucket):\(runtime):\(releaseVersion)")
    }

    private func stableUUID(namespace: String, value: String) -> UUID {
        let data = Data("\(namespace):\(value)".utf8)
        let hash = Array(Insecure.MD5.hash(data: data))
        let bytes: [UInt8] = Array(hash.prefix(16))
        return UUID(uuid: (
            bytes[0], bytes[1], bytes[2], bytes[3],
            bytes[4], bytes[5], bytes[6], bytes[7],
            bytes[8], bytes[9], bytes[10], bytes[11],
            bytes[12], bytes[13], bytes[14], bytes[15]
        ))
    }

    private func parseDate(_ value: String?) -> Date? {
        guard let value, value.isEmpty == false else { return nil }

        let iso8601Formatter = ISO8601DateFormatter()
        iso8601Formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = iso8601Formatter.date(from: value) {
            return date
        }

        let fallbackFormatter = ISO8601DateFormatter()
        fallbackFormatter.formatOptions = [.withInternetDateTime]
        return fallbackFormatter.date(from: value)
    }

    private func jsonColumnLiteral(_ jsonString: String?) -> String {
        guard let jsonString else {
            return "NULL"
        }
        return "\(sqlLiteral(jsonString))::jsonb"
    }

    private func nullableIntLiteral(_ value: String?) -> String {
        guard let value, let intValue = Int(value) else {
            return "NULL"
        }
        return String(intValue)
    }

    private func intLiteral(_ value: String) -> String {
        String(Int(value) ?? 0)
    }

    private func nullableUUIDLiteral(_ value: String?) -> String {
        guard let value, UUID(uuidString: value) != nil else {
            return "NULL"
        }
        return "\(sqlLiteral(value))::uuid"
    }

    private func boolLiteral(_ value: Bool) -> String {
        value ? "true" : "false"
    }

    private func sqlLiteral(_ value: String) -> String {
        "'\(value.replacingOccurrences(of: "'", with: "''"))'"
    }

    private func sqlLiteral(_ value: Date) -> String {
        sqlLiteral(ISO8601DateFormatter().string(from: value))
    }

    private func nullableLiteral(_ value: String?) -> String {
        guard let value else { return "NULL" }
        return sqlLiteral(value)
    }

    private func compactPayloadJSON(_ payload: [String: String]) -> String? {
        guard payload.isEmpty == false,
              let data = try? JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys]),
              let json = String(data: data, encoding: .utf8) else {
            return nil
        }
        return json
    }

    private func isoDateString(from date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .iso8601)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
}
