import Foundation

struct RedactedLogFormatter: Sendable {
    private let sensitiveKeys: Set<String> = ["authorization", "password", "token", "email", "phone", "cookie", "set-cookie"]

    func redact(_ value: String, for key: String) -> String {
        sensitiveKeys.contains(key.lowercased()) ? "[REDACTED]" : value
    }

    func redact(metadata: [String: String]) -> [String: String] {
        metadata.reduce(into: [:]) { partial, item in
            partial[item.key] = redact(item.value, for: item.key)
        }
    }
}
