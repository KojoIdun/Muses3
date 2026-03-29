import Foundation

public nonisolated struct RedactedLogFormatter: Sendable {
    private let redactor: SecretRedactor

    public init(redactor: SecretRedactor = SecretRedactor()) {
        self.redactor = redactor
    }

    public func sanitize(_ event: LogEvent) -> LogEvent {
        let redactedContext = LogContext(
            featureArea: event.context.featureArea,
            category: event.context.category,
            privacyClassification: event.context.privacyClassification,
            correlation: redactor.redact(correlation: event.context.correlation),
            metadata: redactor.redact(metadata: event.context.metadata),
            fileIdentity: event.context.fileIdentity
        )

        return LogEvent(
            id: event.id,
            timestamp: event.timestamp,
            severity: event.severity,
            message: redactor.redact(event.message),
            context: redactedContext
        )
    }

    public func string(from event: LogEvent) -> String {
        let event = sanitize(event)
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let metadata = event.context.metadata
            .sorted { $0.key < $1.key }
            .map { "\($0.key)=\($0.value)" }
            .joined(separator: " ")

        let messageParts = [
            formatter.string(from: event.timestamp),
            "[\(event.severity.rawValue.uppercased())]",
            "[\(event.context.category.rawValue)]",
            event.message,
            metadata
        ].filter { $0.isEmpty == false }

        return messageParts.joined(separator: " ")
    }
}
