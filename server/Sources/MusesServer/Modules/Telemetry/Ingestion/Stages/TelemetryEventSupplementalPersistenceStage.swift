import Crypto
import Foundation
import SQLKit
import Vapor

struct TelemetryEventSupplementalPersistenceStage {
    func persistEventSupplements(
        _ event: IncomingTelemetryEvent,
        on app: Application
    ) async throws {
        try await persistAnalyticsEventFact(for: event, on: app)
        try await persistAnalyticsSessionFact(for: event, on: app, isErrorEvent: false)
        try await persistExperimentAssignmentIfPresent(for: event, on: app)
        try await persistAnalyticsFunnelStepIfPresent(for: event, on: app)
        try await persistRequestSpanIfPresent(for: event.payload, occurredAt: event.occurredAt, on: app)
    }

    private func persistAnalyticsEventFact(for event: IncomingTelemetryEvent, on app: Application) async throws {
        guard let sqlDatabase = app.db as? any SQLDatabase else {
            return
        }

        let propertiesJSON = compactPayloadJSON(event.payload)
        let eventDate = isoDateString(from: event.occurredAt)
        let userID = event.actorID?.uuidString ?? event.payload["user_id"]
        let insert = """
        INSERT INTO analytics_event_fact
            (id, event_id, event_date, event_name, user_id, anonymous_id, session_id, experiment_assignment_id, feature_area, surface, country_code, app_version, os_version, device_class, value_numeric, value_text, properties_json)
        VALUES
            (
                \(sqlLiteral(event.id.uuidString))::uuid,
                \(sqlLiteral(event.id.uuidString))::uuid,
                \(sqlLiteral(eventDate)),
                \(sqlLiteral(event.name)),
                \(nullableUUIDLiteral(userID)),
                \(nullableLiteral(event.payload["anonymous_id"])),
                \(nullableLiteral(event.payload["session_id"])),
                \(nullableUUIDLiteral(event.payload["experiment_assignment_id"])),
                \(sqlLiteral(event.payload["feature_area"] ?? inferredFeatureArea(for: event.name))),
                \(nullableLiteral(event.payload["surface"] ?? event.payload["screen_or_route"] ?? event.payload["route"])),
                \(nullableLiteral(event.payload["country_code"])),
                \(nullableLiteral(event.payload["app_version"])),
                \(nullableLiteral(event.payload["os_version"])),
                \(nullableLiteral(event.payload["device_class"])),
                \(nullableDoubleLiteral(event.payload["value_numeric"] ?? event.payload["duration_ms"])),
                \(nullableLiteral(event.payload["value_text"])),
                \(jsonColumnLiteral(propertiesJSON))
            )
        ON CONFLICT (event_id) DO NOTHING
        """
        try await sqlDatabase.raw("\(unsafeRaw: insert)").run()
    }

    private func persistAnalyticsSessionFact(
        for event: IncomingTelemetryEvent,
        on app: Application,
        isErrorEvent: Bool
    ) async throws {
        guard let sessionID = event.payload["session_id"], sessionID.isEmpty == false else {
            return
        }
        guard let sqlDatabase = app.db as? any SQLDatabase else {
            return
        }

        let anonymousID = event.payload["anonymous_id"] ?? sessionID
        let foregroundIncrement = event.name == "app.lifecycle.foregrounded" ? 1 : 0
        let screenViewIncrement = event.name.contains("screen") || event.name == "navigation.screen_shown" ? 1 : 0
        let errorIncrement = isErrorEvent ? 1 : 0
        let criticalErrorIncrement = isErrorEvent && event.payload["severity"] == "critical" ? 1 : 0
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
                \(foregroundIncrement),
                \(screenViewIncrement),
                \(errorIncrement),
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
            foreground_count = analytics_session_fact.foreground_count + EXCLUDED.foreground_count,
            screen_view_count = analytics_session_fact.screen_view_count + EXCLUDED.screen_view_count,
            error_count = analytics_session_fact.error_count + EXCLUDED.error_count,
            critical_error_count = analytics_session_fact.critical_error_count + EXCLUDED.critical_error_count
        """
        try await sqlDatabase.raw("\(unsafeRaw: insert)").run()
    }

    private func persistExperimentAssignmentIfPresent(for event: IncomingTelemetryEvent, on app: Application) async throws {
        guard let experimentKey = event.payload["experiment_key"],
              let variantKey = event.payload["variant_key"],
              experimentKey.isEmpty == false,
              variantKey.isEmpty == false else {
            return
        }
        guard let sqlDatabase = app.db as? any SQLDatabase else {
            return
        }

        let contextJSON = compactPayloadJSON(event.payload)
        let insert = """
        INSERT INTO analytics_experiment_assignment
            (id, experiment_key, variant_key, user_id, anonymous_id, assigned_at, assignment_context_json)
        VALUES
            (
                \(sqlLiteral(event.id.uuidString))::uuid,
                \(sqlLiteral(experimentKey)),
                \(sqlLiteral(variantKey)),
                \(nullableUUIDLiteral(event.payload["user_id"] ?? event.actorID?.uuidString)),
                \(nullableLiteral(event.payload["anonymous_id"])),
                \(sqlLiteral(event.occurredAt)),
                \(jsonColumnLiteral(contextJSON))
            )
        ON CONFLICT DO NOTHING
        """
        try await sqlDatabase.raw("\(unsafeRaw: insert)").run()
    }

    private func persistAnalyticsFunnelStepIfPresent(for event: IncomingTelemetryEvent, on app: Application) async throws {
        guard let funnelName = event.payload["funnel_name"],
              let funnelRunID = event.payload["funnel_run_id"],
              let sessionID = event.payload["session_id"],
              let stepName = event.payload["funnel_step_name"] ?? event.payload["step_name"],
              funnelName.isEmpty == false,
              funnelRunID.isEmpty == false,
              sessionID.isEmpty == false,
              stepName.isEmpty == false else {
            return
        }
        guard let sqlDatabase = app.db as? any SQLDatabase else {
            return
        }

        let enteredAt = parseDate(event.payload["entered_at"]) ?? event.occurredAt
        let exitedAt = parseDate(event.payload["exited_at"])
        let stepPosition = Int(event.payload["step_position"] ?? "") ?? 0
        let completed = event.payload["completed"]?.lowercased() == "true"

        let insert = """
        INSERT INTO analytics_funnel_step_fact
            (id, funnel_name, funnel_run_id, user_id, anonymous_id, session_id, step_name, step_position, entered_at, exited_at, completed, exit_reason, experiment_assignment_id)
        VALUES
            (
                \(sqlLiteral(event.id.uuidString))::uuid,
                \(sqlLiteral(funnelName)),
                \(sqlLiteral(funnelRunID)),
                \(nullableUUIDLiteral(event.payload["user_id"] ?? event.actorID?.uuidString)),
                \(nullableLiteral(event.payload["anonymous_id"])),
                \(sqlLiteral(sessionID)),
                \(sqlLiteral(stepName)),
                \(stepPosition),
                \(sqlLiteral(enteredAt)),
                \(nullableDateLiteral(exitedAt)),
                \(boolLiteral(completed)),
                \(nullableLiteral(event.payload["exit_reason"])),
                \(nullableUUIDLiteral(event.payload["experiment_assignment_id"]))
            )
        ON CONFLICT DO NOTHING
        """
        try await sqlDatabase.raw("\(unsafeRaw: insert)").run()
    }

    private func persistRequestSpanIfPresent(
        for payload: [String: String],
        occurredAt: Date,
        on app: Application
    ) async throws {
        guard let traceID = payload["trace_id"] ?? payload["traceID"],
              let spanID = payload["span_id"] ?? payload["spanID"],
              traceID.isEmpty == false,
              spanID.isEmpty == false else {
            return
        }
        guard let sqlDatabase = app.db as? any SQLDatabase else {
            return
        }

        let startedAt = parseDate(payload["started_at"]) ?? occurredAt
        let endedAt = parseDate(payload["ended_at"]) ?? occurredAt
        let durationMs = max(0, Int(endedAt.timeIntervalSince(startedAt) * 1000))
        let metadataJSON = compactPayloadJSON(payload)
        let insert = """
        INSERT INTO request_trace_span_fact
            (id, trace_id, span_id, parent_span_id, span_type, span_name, started_at, ended_at, duration_ms, status, route, request_id, actor_user_id, metadata_json)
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
                \(nullableLiteral(payload["route"] ?? payload["screen_or_route"])),
                \(nullableLiteral(payload["request_id"] ?? payload["requestID"])),
                \(nullableUUIDLiteral(payload["user_id"])),
                \(jsonColumnLiteral(metadataJSON))
            )
        ON CONFLICT (trace_id, span_id) DO UPDATE SET
            parent_span_id = COALESCE(EXCLUDED.parent_span_id, request_trace_span_fact.parent_span_id),
            span_type = EXCLUDED.span_type,
            span_name = EXCLUDED.span_name,
            started_at = LEAST(request_trace_span_fact.started_at, EXCLUDED.started_at),
            ended_at = GREATEST(request_trace_span_fact.ended_at, EXCLUDED.ended_at),
            duration_ms = GREATEST(request_trace_span_fact.duration_ms, EXCLUDED.duration_ms),
            status = EXCLUDED.status,
            route = COALESCE(EXCLUDED.route, request_trace_span_fact.route),
            request_id = COALESCE(EXCLUDED.request_id, request_trace_span_fact.request_id),
            actor_user_id = COALESCE(request_trace_span_fact.actor_user_id, EXCLUDED.actor_user_id),
            metadata_json = COALESCE(EXCLUDED.metadata_json, request_trace_span_fact.metadata_json)
        """
        try await sqlDatabase.raw("\(unsafeRaw: insert)").run()
    }

    private func requestSpanRowID(traceID: String, spanID: String) -> UUID {
        stableUUID(namespace: "request-span", value: "\(traceID):\(spanID)")
    }

    private func stableUUID(namespace: String, value: String) -> UUID {
        let input = "\(namespace):\(value)"
        let hash = Insecure.MD5.hash(data: Data(input.utf8))
        let bytes = Array(hash)
        return UUID(uuid: (
            bytes[0], bytes[1], bytes[2], bytes[3],
            bytes[4], bytes[5], bytes[6], bytes[7],
            bytes[8], bytes[9], bytes[10], bytes[11],
            bytes[12], bytes[13], bytes[14], bytes[15]
        ))
    }

    private func nullableDateLiteral(_ value: Date?) -> String {
        guard let value else { return "NULL" }
        return sqlLiteral(value)
    }

    private func inferredFeatureArea(for eventName: String) -> String {
        let prefixes: [(String, String)] = [
            ("auth.", "authentication"),
            ("authentication.", "authentication"),
            ("feed.", "feed"),
            ("profile.", "profile"),
            ("messaging.", "messaging"),
            ("search.", "search"),
            ("notification.", "notifications"),
        ]
        for (prefix, featureArea) in prefixes where eventName.hasPrefix(prefix) {
            return featureArea
        }
        return "platform"
    }

    private func compactPayloadJSON(_ payload: [String: String]) -> String? {
        guard JSONSerialization.isValidJSONObject(payload),
              let data = try? JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys]),
              let jsonString = String(data: data, encoding: .utf8) else {
            return nil
        }
        return jsonString
    }

    private func isoDateString(from date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .iso8601)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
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

    private func nullableDoubleLiteral(_ value: String?) -> String {
        guard let value else { return "NULL" }
        guard let parsed = Double(value) else { return "NULL" }
        return String(parsed)
    }

    private func nullableUUIDLiteral(_ value: String?) -> String {
        guard let value, UUID(uuidString: value) != nil else { return "NULL" }
        return "\(sqlLiteral(value))::uuid"
    }

    private func boolLiteral(_ value: Bool) -> String {
        value ? "TRUE" : "FALSE"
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
}
