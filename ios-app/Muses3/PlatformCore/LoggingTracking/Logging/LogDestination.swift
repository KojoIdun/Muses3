import Foundation

public protocol LogWritingDestination: Sendable {
    func write(_ event: LogEvent) async
}

public actor ConsoleLogDestination: LogWritingDestination {
    private let formatter: RedactedLogFormatter

    public init(formatter: RedactedLogFormatter = RedactedLogFormatter()) {
        self.formatter = formatter
    }

    public func write(_ event: LogEvent) async {
        print(formatter.string(from: event))
    }
}

public actor LocalStoreLogDestination: LogWritingDestination {
    private let formatter: RedactedLogFormatter
    private let outbox: TelemetryOutboxStoring

    public init(outbox: TelemetryOutboxStoring, formatter: RedactedLogFormatter = RedactedLogFormatter()) {
        self.outbox = outbox
        self.formatter = formatter
    }

    public func write(_ event: LogEvent) async {
        let sanitized = formatter.sanitize(event)
        let envelope = PersistedTelemetryEnvelope(telemetry: sanitized.telemetryEnvelope)
        try? await outbox.enqueue(envelope)
    }
}

public actor UploadQueueLogDestination: LogWritingDestination {
    private let formatter: RedactedLogFormatter
    private let outbox: TelemetryOutboxStoring

    public init(outbox: TelemetryOutboxStoring, formatter: RedactedLogFormatter = RedactedLogFormatter()) {
        self.outbox = outbox
        self.formatter = formatter
    }

    public func write(_ event: LogEvent) async {
        let sanitized = formatter.sanitize(event)
        let envelope = PersistedTelemetryEnvelope(telemetry: sanitized.telemetryEnvelope)
        try? await outbox.enqueue(envelope)
    }
}
