import Foundation

public nonisolated struct SecretRedactor: Sendable {
    public static let redactionToken = "<redacted>"

    private let sensitiveKeys: Set<String>
    private let replacementToken: String

    public init(
        sensitiveKeys: Set<String> = [
            "authorization", "password", "token", "access_token", "refresh_token",
            "email", "phone", "user_id", "device_id", "session_id", "trace_id",
            "request_id", "id_token", "secret", "cookie", "set-cookie"
        ],
        replacementToken: String = SecretRedactor.redactionToken
    ) {
        self.sensitiveKeys = Set(sensitiveKeys.map { $0.lowercased() })
        self.replacementToken = replacementToken
    }

    public func redact(_ value: String) -> String {
        guard value.isEmpty == false else { return value }

        if looksLikeEmail(value) || looksLikeBearerToken(value) || looksLikeLongIdentifier(value) {
            return replacementToken
        }

        return maskDigits(in: value)
    }

    public func redact(metadata: [String: String]) -> [String: String] {
        metadata.reduce(into: [:]) { partialResult, pair in
            let key = pair.key.lowercased()
            partialResult[pair.key] = sensitiveKeys.contains(key) ? replacementToken : redact(pair.value)
        }
    }

    public func redact(correlation: CorrelationContext) -> CorrelationContext {
        CorrelationContext(
            requestId: correlation.requestId.map(redact),
            traceId: correlation.traceId.map(redact),
            sessionId: correlation.sessionId.map(redact),
            deviceId: correlation.deviceId.map(redact),
            userId: correlation.userId.map(redact)
        )
    }

    private func looksLikeEmail(_ value: String) -> Bool {
        value.contains("@") && value.contains(".")
    }

    private func looksLikeBearerToken(_ value: String) -> Bool {
        let lowercase = value.lowercased()
        return lowercase.contains("bearer ") || lowercase.contains("basic ")
    }

    private func looksLikeLongIdentifier(_ value: String) -> Bool {
        value.count >= 24 && value.range(of: "^[A-Za-z0-9_\\-\\.=]+$", options: .regularExpression) != nil
    }

    private func maskDigits(in value: String) -> String {
        let digits = value.filter(\.isNumber)
        guard digits.count >= 6 else { return value }
        return replacementToken
    }
}
