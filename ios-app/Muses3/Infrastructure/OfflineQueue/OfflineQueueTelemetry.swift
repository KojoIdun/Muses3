import Foundation

public actor OfflineQueueTelemetry {
    private let telemetry: InfrastructureTelemetry

    public init(telemetry: InfrastructureTelemetry) {
        self.telemetry = telemetry
    }

    public func operationQueued(operation: String, featureArea: FeatureArea) async {
        await telemetry.track(ObservabilityCatalog.OfflineQueue.operationQueued, featureArea: featureArea, metadata: ["operation": operation], outcome: "queued")
    }

    public func replayStarted(operation: String, featureArea: FeatureArea, attemptCount: Int) async {
        await telemetry.track(
            ObservabilityCatalog.OfflineQueue.replayStarted,
            featureArea: featureArea,
            metadata: [
                "operation": operation,
                "attempt_count": String(attemptCount)
            ],
            outcome: "started"
        )
    }

    public func replaySucceeded(operation: String, featureArea: FeatureArea) async {
        await telemetry.track(ObservabilityCatalog.OfflineQueue.replaySucceeded, featureArea: featureArea, metadata: ["operation": operation], outcome: "success")
    }

    public func replayFailed(operation: String, featureArea: FeatureArea, attemptCount: Int, error: Error) async -> AppError {
        let appError = AppErrorClassifier().classify(error, correlation: .requestScoped())
        await telemetry.track(
            ObservabilityCatalog.OfflineQueue.replayFailed,
            featureArea: featureArea,
            severity: appError.severity,
            correlation: appError.correlation,
            metadata: appError.metadata.merging(
                [
                    "operation": operation,
                    "attempt_count": String(attemptCount)
                ],
                uniquingKeysWith: { _, new in new }
            ),
            outcome: "failure"
        )
        return appError
    }

    public func retryScheduled(operation: String, featureArea: FeatureArea, attemptCount: Int, retryAt: Date) async {
        await telemetry.track(
            ObservabilityCatalog.OfflineQueue.replayFailed,
            featureArea: featureArea,
            severity: .notice,
            metadata: [
                "operation": operation,
                "attempt_count": String(attemptCount),
                "retry_at_epoch_ms": String(Int(retryAt.timeIntervalSince1970 * 1000))
            ],
            outcome: "scheduled"
        )
    }

    public func deadLettered(operation: String, featureArea: FeatureArea, attemptCount: Int, reason: String) async {
        let correlation = CorrelationContext.requestScoped()
        await telemetry.track(
            ObservabilityCatalog.OfflineQueue.deadLettered,
            featureArea: featureArea,
            severity: .error,
            correlation: correlation,
            metadata: [
                "operation": operation,
                "attempt_count": String(attemptCount),
                "reason": reason
            ],
            outcome: "dead_lettered"
        )
    }
}
