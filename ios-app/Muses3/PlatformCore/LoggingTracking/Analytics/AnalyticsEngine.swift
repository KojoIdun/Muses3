import Foundation

public actor AnalyticsEngine {
    private let filter: PrivacyAwareEventFilter
    private let samplingPolicy: AnalyticsSamplingPolicy
    private let outbox: TelemetryOutboxStoring
    private let logger: AppLogger?
    private let flushScheduler: TelemetryFlushScheduler

    public init(
        filter: PrivacyAwareEventFilter = PrivacyAwareEventFilter(),
        samplingPolicy: AnalyticsSamplingPolicy = AnalyticsSamplingPolicy(),
        outbox: TelemetryOutboxStoring,
        logger: AppLogger? = nil,
        flushInterval: TimeInterval = 30
    ) {
        self.filter = filter
        self.samplingPolicy = samplingPolicy
        self.outbox = outbox
        self.logger = logger
        self.flushScheduler = TelemetryFlushScheduler(interval: flushInterval) { }
    }

    public func start() async {
        await flushScheduler.start()
    }

    public func track(_ event: AnalyticsEvent) async {
        guard filter.allows(event) else {
            await logger?.log(.notice, "Analytics event dropped by privacy filter", context: LogContext(category: .analytics, metadata: ["event": event.name]))
            return
        }

        let sanitized = filter.sanitize(event)
        guard samplingPolicy.shouldSample(event: sanitized) else { return }

        try? await outbox.enqueue(PersistedTelemetryEnvelope(telemetry: sanitized.envelope.telemetry))
    }

    public func flush() async {
        _ = try? await outbox.nextBatch(limit: 50, asOf: Date())
    }

    public func triggerFlush() async {
        await flush()
    }
}
