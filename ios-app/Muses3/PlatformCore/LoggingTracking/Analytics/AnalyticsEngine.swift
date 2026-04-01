import Foundation

public actor AnalyticsEngine {
    private let filter: PrivacyAwareEventFilter
    private let samplingPolicy: AnalyticsSamplingPolicy
    private let outbox: TelemetryOutboxStoring
    private let deliverer: TelemetryBatchDelivering
    private let deliveryDiagnostics: any ObservabilityDeliveryDiagnosing
    private let logger: AppLogger?
    private let deliveryConfiguration: TelemetryDeliveryConfiguration
    private var flushScheduler: TelemetryFlushScheduler?
    private var hasLoggedSnapshotFailure = false

    public init(
        filter: PrivacyAwareEventFilter = PrivacyAwareEventFilter(),
        samplingPolicy: AnalyticsSamplingPolicy = AnalyticsSamplingPolicy(),
        outbox: TelemetryOutboxStoring,
        deliverer: TelemetryBatchDelivering = NoOpTelemetryBatchDeliverer(),
        deliveryDiagnostics: any ObservabilityDeliveryDiagnosing = NoOpObservabilityDeliveryDiagnostics(),
        logger: AppLogger? = nil,
        deliveryConfiguration: TelemetryDeliveryConfiguration = .default
    ) {
        self.filter = filter
        self.samplingPolicy = samplingPolicy
        self.outbox = outbox
        self.deliverer = deliverer
        self.deliveryDiagnostics = deliveryDiagnostics
        self.logger = logger
        self.deliveryConfiguration = deliveryConfiguration
    }

    public func start() async {
        if flushScheduler == nil {
            flushScheduler = TelemetryFlushScheduler(interval: deliveryConfiguration.flushInterval) { [weak self] in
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

    public func flush(maxBatches: Int? = nil, batchSize: Int? = nil) async {
        let resolvedMaxBatches = max(1, maxBatches ?? deliveryConfiguration.maxBatchesPerFlush)
        let resolvedBatchSize = max(1, batchSize ?? deliveryConfiguration.batchSize)

        for _ in 0..<resolvedMaxBatches {
            let asOf = Date()
            await recordQueueSnapshot(asOf: asOf)

            let batch: [PersistedTelemetryEnvelope]
            do {
                batch = try await outbox.nextBatch(limit: resolvedBatchSize, asOf: asOf)
            } catch {
                await logger?.log(.error, "Telemetry outbox read failed", context: LogContext(category: .analytics, metadata: ["reason": String(describing: error)]))
                return
            }

            guard batch.isEmpty == false else { return }

            let oldestAgeSeconds = batch
                .map(\.createdAt)
                .min()
                .map { Date().timeIntervalSince($0) }
            await deliveryDiagnostics.recordTelemetryQueueSnapshot(
                pendingCount: batch.count,
                oldestAgeSeconds: oldestAgeSeconds
            )

            do {
                await deliveryDiagnostics.recordTelemetryFlushStarted(batchSize: batch.count)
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

                await deliveryDiagnostics.recordTelemetryFlushSucceeded(
                    batchSize: batch.count,
                    deliveredCount: result.deliveredIDs.count,
                    failedCount: result.failedIDsByReason.count
                )
            } catch {
                let nextAttemptAt = nextRetryDate(for: batch)
                let reason = String(describing: error)
                try? await outbox.recordDeliveryFailure(
                    ids: batch.map(\.id),
                    reason: reason,
                    nextAttemptAt: nextAttemptAt
                )
                await deliveryDiagnostics.recordTelemetryFlushFailed(batchSize: batch.count, reason: reason)
                await logger?.log(.error, "Telemetry batch delivery failed", context: LogContext(category: .analytics, metadata: ["reason": reason, "batch_size": String(batch.count)]))
                return
            }
        }
    }

    public func triggerFlush() async {
        await flush()
    }

    private func nextRetryDate(for batch: [PersistedTelemetryEnvelope]) -> Date {
        let attemptCount = batch.map(\.attemptCount).max() ?? 0
        let backoffSeconds = min(pow(2.0, Double(attemptCount + 1)), deliveryConfiguration.maxBackoffSeconds)
        return Date().addingTimeInterval(backoffSeconds)
    }

    private func recordQueueSnapshot(asOf: Date) async {
        do {
            let snapshot = try await outbox.snapshot()
            let oldestAgeSeconds = snapshot.oldestPendingCreatedAt.map { asOf.timeIntervalSince($0) }
            await deliveryDiagnostics.recordTelemetryQueueSnapshot(
                pendingCount: snapshot.pendingCount,
                oldestAgeSeconds: oldestAgeSeconds
            )
            if hasLoggedSnapshotFailure {
                await logger?.log(.info, "Telemetry outbox snapshot diagnostics recovered", context: LogContext(category: .analytics))
            }
            hasLoggedSnapshotFailure = false
        } catch {
            if hasLoggedSnapshotFailure == false {
                await logger?.log(
                    .warning,
                    "Telemetry outbox snapshot failed; continuing flush without snapshot diagnostics",
                    context: LogContext(category: .analytics, metadata: ["reason": String(describing: error)])
                )
                hasLoggedSnapshotFailure = true
            }
        }
    }
}
