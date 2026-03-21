import Foundation

public nonisolated struct LogEvent: Codable, Sendable {
    public let id: UUID
    public let timestamp: Date
    public let severity: LogSeverity
    public let message: String
    public let context: LogContext

    public init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        severity: LogSeverity,
        message: String,
        context: LogContext
    ) {
        self.id = id
        self.timestamp = timestamp
        self.severity = severity
        self.message = message
        self.context = context
    }

    public var telemetryEnvelope: TelemetryEventEnvelope {
        TelemetryEventEnvelope(
            eventName: "log.\(context.category.rawValue)",
            eventId: id,
            occurredAt: timestamp,
            featureArea: context.featureArea,
            privacyClassification: context.privacyClassification,
            severity: severity,
            correlation: context.correlation,
            metadata: context.metadata.merging([
                "message": message,
                "file": context.fileIdentity.file,
                "function": context.fileIdentity.function,
                "line": String(context.fileIdentity.line)
            ], uniquingKeysWith: { current, _ in current })
        )
    }
}
