import Crypto
import Foundation

enum TelemetryIngestionSQLSupport {
    private static let isoDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .iso8601)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    private static func makeISO8601WithFractionalSecondsFormatter() -> ISO8601DateFormatter {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }

    private static func makeISO8601WithoutFractionalSecondsFormatter() -> ISO8601DateFormatter {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }

    struct RequestSpanEnvelope: Sendable {
        let traceID: String
        let spanID: String
        let parentSpanID: String?
        let spanType: String
        let name: String
        let startedAt: Date
        let endedAt: Date
        let durationMs: Int
        let status: String
        let metadataJSON: String?

        var rowID: UUID {
            TelemetryIngestionSQLSupport.stableUUID(
                namespace: "request-span",
                value: "\(traceID):\(spanID)"
            )
        }
    }

    static func compactPayloadJSON(_ payload: [String: String]) -> String? {
        guard payload.isEmpty == false,
              JSONSerialization.isValidJSONObject(payload),
              let data = try? JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys]),
              let jsonString = String(data: data, encoding: .utf8) else {
            return nil
        }
        return jsonString
    }

    static func parseDate(_ value: String?) -> Date? {
        guard let value, value.isEmpty == false else {
            return nil
        }

        if let parsed = makeISO8601WithFractionalSecondsFormatter().date(from: value) {
            return parsed
        }

        return makeISO8601WithoutFractionalSecondsFormatter().date(from: value)
    }

    static func isoDateString(from date: Date) -> String {
        isoDateFormatter.string(from: date)
    }

    static func stableUUID(namespace: String, value: String) -> UUID {
        let raw = "\(namespace):\(value)"
        let hash = Array(Insecure.MD5.hash(data: Data(raw.utf8)))
        return UUID(uuid: (
            hash[0], hash[1], hash[2], hash[3],
            hash[4], hash[5], hash[6], hash[7],
            hash[8], hash[9], hash[10], hash[11],
            hash[12], hash[13], hash[14], hash[15]
        ))
    }

    static func requestSpanEnvelope(
        from payload: [String: String],
        occurredAt: Date,
        defaultName: String = "telemetry"
    ) -> RequestSpanEnvelope? {
        guard let traceID = nonEmpty(payload["trace_id"] ?? payload["traceID"]),
              let spanID = nonEmpty(payload["span_id"] ?? payload["spanID"]) else {
            return nil
        }

        let fallbackDurationMs = intValue(payload["duration_ms"]) ?? intValue(payload["db_duration_ms"]) ?? 0
        let endedAt = parseDate(payload["ended_at"]) ?? occurredAt
        let startedAt = parseDate(payload["started_at"]) ?? endedAt.addingTimeInterval(-Double(fallbackDurationMs) / 1000)
        let resolvedDurationMs = max(0, intValue(payload["duration_ms"]) ?? Int(endedAt.timeIntervalSince(startedAt) * 1000))

        let spanName = payload["span_name"]
            ?? payload["operation"]
            ?? payload["route"]
            ?? payload["screen_or_route"]
            ?? defaultName

        return RequestSpanEnvelope(
            traceID: traceID,
            spanID: spanID,
            parentSpanID: nonEmpty(payload["parent_span_id"]),
            spanType: payload["span_type"] ?? "application",
            name: spanName,
            startedAt: startedAt,
            endedAt: endedAt,
            durationMs: resolvedDurationMs,
            status: payload["status"] ?? payload["span_status"] ?? "ok",
            metadataJSON: compactPayloadJSON(payload)
        )
    }

    static func sqlLiteral(_ value: String) -> String {
        "'\(value.replacingOccurrences(of: "'", with: "''"))'"
    }

    static func sqlLiteral(_ value: Date) -> String {
        sqlLiteral(ISO8601DateFormatter().string(from: value))
    }

    static func nullableLiteral(_ value: String?) -> String {
        guard let value else {
            return "NULL"
        }
        return sqlLiteral(value)
    }

    static func nullableDateLiteral(_ value: Date?) -> String {
        guard let value else {
            return "NULL"
        }
        return sqlLiteral(value)
    }

    static func nullableUUIDLiteral(_ value: String?) -> String {
        guard let value, UUID(uuidString: value) != nil else {
            return "NULL"
        }
        return "\(sqlLiteral(value))::uuid"
    }

    static func nullableDoubleLiteral(_ value: String?) -> String {
        guard let value, let parsed = Double(value) else {
            return "NULL"
        }
        return String(parsed)
    }

    static func nullableIntLiteral(_ value: String?) -> String {
        guard let value, let parsed = Int(value) else {
            return "NULL"
        }
        return String(parsed)
    }

    static func intLiteral(_ value: String) -> String {
        String(Int(value) ?? 0)
    }

    static func boolLiteral(_ value: Bool) -> String {
        value ? "TRUE" : "FALSE"
    }

    static func jsonColumnLiteral(_ jsonString: String?) -> String {
        guard let jsonString else {
            return "NULL"
        }
        return "\(sqlLiteral(jsonString))::jsonb"
    }

    static func inferredFeatureArea(for eventName: String) -> String {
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

    static func inferredEventFactFeatureArea(for eventName: String) -> String {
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

    private static func nonEmpty(_ value: String?) -> String? {
        guard let value, value.isEmpty == false else {
            return nil
        }
        return value
    }

    private static func intValue(_ value: String?) -> Int? {
        guard let value else {
            return nil
        }
        return Int(value)
    }
}
