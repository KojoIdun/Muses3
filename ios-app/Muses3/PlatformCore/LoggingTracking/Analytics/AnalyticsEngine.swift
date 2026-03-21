import Foundation

public actor AnalyticsEngine {
    private let filter: PrivacyAwareEventFilter
    private let samplingPolicy: AnalyticsSamplingPolicy
    private let outbox: TelemetryOutboxStoring
    private let deliverer: TelemetryBatchDelivering
    private let logger: AppLogger?
    private let flushInterval: TimeInterval
    private var flushScheduler: TelemetryFlushScheduler?

    public init(
        filter: PrivacyAwareEventFilter = PrivacyAwareEventFilter(),
        samplingPolicy: AnalyticsSamplingPolicy = AnalyticsSamplingPolicy(),
        outbox: TelemetryOutboxStoring,
        deliverer: TelemetryBatchDelivering = NoOpTelemetryBatchDeliverer(),
        logger: AppLogger? = nil,
        flushInterval: TimeInterval = 30
    ) {
        self.filter = filter
        self.samplingPolicy = samplingPolicy
        self.outbox = outbox
        self.deliverer = deliverer
        self.logger = logger
        self.flushInterval = flushInterval
    }

    public func start() async {
        if flushScheduler == nil {
            flushScheduler = TelemetryFlushScheduler(interval: flushInterval) { [weak self] in
                await self?.flush()
            }
        }
        await flushScheduler?.start()
    }

    public func track(_ event: AnalyticsEvent) async {
        guard ObservabilityCatalog.contains(eventName: event.name) else {
            await logger?.log(.notice, "Analytics event dropped by observability catalog", context: LogContext(category: .analytics, metadata: ["event": event.name]))
            return
        }

        guard filter.allows(event) else {
            await logger?.log(.notice, "Analytics event dropped by privacy filter", context: LogContext(category: .analytics, metadata: ["event": event.name]))
            return
        }

        let sanitized = filter.sanitize(event)
        guard samplingPolicy.shouldSample(event: sanitized) else { return }

        try? await outbox.enqueue(PersistedTelemetryEnvelope(telemetry: sanitized.envelope.telemetry))
    }

    public func flush(maxBatches: Int = 5, batchSize: Int = 50) async {
        guard maxBatches > 0, batchSize > 0 else { return }

        for _ in 0..<maxBatches {
            let batch: [PersistedTelemetryEnvelope]
            do {
                batch = try await outbox.nextBatch(limit: batchSize, asOf: Date())
            } catch {
                await logger?.log(.error, "Telemetry outbox read failed", context: LogContext(category: .analytics, metadata: ["reason": String(describing: error)]))
                return
            }

            guard batch.isEmpty == false else { return }

            do {
                let result = try await deliverer.deliver(batch)

                if result.deliveredIDs.isEmpty == false {
                    try await outbox.markDelivered(ids: result.deliveredIDs)
                }

                if result.failedIDsByReason.isEmpty == false {
                    let nextAttemptAt = nextRetryDate(for: batch)
                    let groupedFailures = Dictionary(grouping: result.failedIDsByReason, by: \.value)
                    for (reason, failures) in groupedFailures {
                        try await outbox.recordDeliveryFailure(
                            ids: failures.map(\.key),
                            reason: reason,
                            nextAttemptAt: nextAttemptAt
                        )
                    }
                }
            } catch {
                let nextAttemptAt = nextRetryDate(for: batch)
                try? await outbox.recordDeliveryFailure(
                    ids: batch.map(\.id),
                    reason: String(describing: error),
                    nextAttemptAt: nextAttemptAt
                )
                await logger?.log(.error, "Telemetry batch delivery failed", context: LogContext(category: .analytics, metadata: ["reason": String(describing: error), "batch_size": String(batch.count)]))
                return
            }
        }
    }

    public func triggerFlush() async {
        await flush()
    }

    private func nextRetryDate(for batch: [PersistedTelemetryEnvelope]) -> Date {
        let attemptCount = batch.map(\.attemptCount).max() ?? 0
        let backoffSeconds = min(pow(2.0, Double(attemptCount + 1)), 300)
        return Date().addingTimeInterval(backoffSeconds)
    }
}
