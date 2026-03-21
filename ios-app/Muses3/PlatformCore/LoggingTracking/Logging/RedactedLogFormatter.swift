import Foundation

public nonisolated struct RedactedLogFormatter: Sendable {
    private let redactor: SecretRedactor
    private let dateFormatter: ISO8601DateFormatter

    public init(redactor: SecretRedactor = SecretRedactor()) {
        self.redactor = redactor
        self.dateFormatter = ISO8601DateFormatter()
        self.dateFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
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
        let metadata = event.context.metadata
            .sorted { $0.key < $1.key }
            .map { "\($0.key)=\($0.value)" }
            .joined(separator: " ")

        let messageParts = [
            dateFormatter.string(from: event.timestamp),
            "[\(event.severity.rawValue.uppercased())]",
            "[\(event.context.category.rawValue)]",
            event.message,
            metadata
        ].filter { $0.isEmpty == false }

        return messageParts.joined(separator: " ")
    }
}
