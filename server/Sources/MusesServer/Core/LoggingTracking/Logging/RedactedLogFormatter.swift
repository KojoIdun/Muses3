import Foundation // Needed for dictionary transformations on metadata values.

struct RedactedLogFormatter: Sendable {
    private let sensitiveKeys: Set<String> = ["authorization", "password", "token", "email", "phone", "cookie", "set-cookie"]

    func redact(_ value: String, for key: String) -> String {
        sensitiveKeys.contains(key.lowercased()) ? "[REDACTED]" : value
    }

    func redact(metadata: [String: String]) -> [String: String] {
        var redacted: [String: String] = [:]

        for (key, value) in metadata {
            if sensitiveKeys.contains(key.lowercased()) {
                redacted[key] = "[REDACTED]"
            } else {
                redacted[key] = value
            }
        }

        return redacted
    }
}
