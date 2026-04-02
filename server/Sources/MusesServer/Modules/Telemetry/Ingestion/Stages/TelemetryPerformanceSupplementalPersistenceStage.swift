import Crypto
import Foundation
import SQLKit
import Vapor

struct TelemetryPerformanceSupplementalPersistenceStage {
    struct PersistRequest: Sendable {
        let metric: PerformanceMetric
        let eventID: UUID
        let occurredAt: Date
    }

    func persistPerformanceSupplements(
        _ request: PersistRequest,
        on app: Application
    ) async throws {
        try await persistPerformanceMetric(request.metric, eventID: request.eventID, occurredAt: request.occurredAt, on: app)
        try await persistRequestSpanIfPresent(for: request.metric.payload, occurredAt: request.occurredAt, on: app)
    }

    private func persistPerformanceMetric(
        _ metric: PerformanceMetric,
        eventID: UUID,
        occurredAt: Date,
        on app: Application
    ) async throws {
        guard let sqlDatabase = app.db as? any SQLDatabase else {
            return
        }

        let dimensionsJSON = compactPayloadJSON(metric.payload)
        let sourceRuntime = TelemetryIngressSupport.runtimeValue(
            for: metric.payload,
            explicitSourceRuntime: nil,
            fallback: "performance"
        )
        let insert = """
        INSERT INTO performance_metric_stream
            (id, metric_name, source_runtime, occurred_at, user_id, session_id, request_id, trace_id, metric_value, metric_unit, feature_area, dimensions_json)
        VALUES
            (
                \(sqlLiteral(eventID.uuidString))::uuid,
                \(sqlLiteral(metric.name)),
                \(sqlLiteral(sourceRuntime)),
                \(sqlLiteral(occurredAt)),
                \(nullableUUIDLiteral(metric.payload["user_id"])),
                \(nullableLiteral(metric.payload["session_id"])),
                \(nullableLiteral(metric.payload["request_id"])),
                \(nullableLiteral(metric.payload["trace_id"])),
                \(Double(metric.durationMs)),
                'milliseconds',
                \(sqlLiteral(metric.payload["feature_area"] ?? inferredFeatureArea(for: metric.name))),
                \(jsonColumnLiteral(dimensionsJSON))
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

    private func requestSpanRowID(traceID: String, spanID: String) -> UUID {
        stableUUID(namespace: "request-span", value: "\(traceID):\(spanID)")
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

    private func jsonColumnLiteral(_ jsonString: String?) -> String {
        guard let jsonString else {
            return "NULL"
        }
        return "\(sqlLiteral(jsonString))::jsonb"
    }

    private func nullableUUIDLiteral(_ value: String?) -> String {
        guard let value, UUID(uuidString: value) != nil else {
            return "NULL"
        }
        return "\(sqlLiteral(value))::uuid"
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

    private func inferredFeatureArea(for eventName: String) -> String {
        switch eventName.split(separator: ".").first?.lowercased() {
        case "auth", "authentication":
            return "authentication"
        case "feed":
            return "feed"
        case "explore", "search":
            return "explore_search"
        case "messaging", "message":
            return "messaging"
        case "commerce", "purchase", "payment":
            return "commerce"
        case "notification", "notifications":
            return "notifications"
        case "profile", "profiles":
            return "profiles_social_graph"
        default:
            return "platform_core"
        }
    }
}
