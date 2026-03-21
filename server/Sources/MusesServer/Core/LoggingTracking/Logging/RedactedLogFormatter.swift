import Foundation // Needed for dictionary transformations on metadata values.

struct RedactedLogFormatter {
    private let sensitiveKeys: Set<String> = [
        "password",
        "token",
        "authorization",
        "secret",
        "verification_code",
        "otp"
    ]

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
