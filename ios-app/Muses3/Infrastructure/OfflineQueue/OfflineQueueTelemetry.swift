import Foundation

public actor OfflineQueueTelemetry {
    private let telemetry: InfrastructureTelemetry

    public init(telemetry: InfrastructureTelemetry) {
        self.telemetry = telemetry
    }

    public func operationQueued(operation: String, featureArea: FeatureArea) async {
        await telemetry.track("offline_queue.operation.queued", featureArea: featureArea, metadata: ["operation": operation], outcome: "queued")
    }

    public func replayStarted(operation: String, featureArea: FeatureArea) async {
        await telemetry.track("offline_queue.replay.started", featureArea: featureArea, metadata: ["operation": operation], outcome: "started")
    }

    public func replaySucceeded(operation: String, featureArea: FeatureArea) async {
        await telemetry.track("offline_queue.replay.succeeded", featureArea: featureArea, metadata: ["operation": operation], outcome: "success")
    }

    public func replayFailed(operation: String, featureArea: FeatureArea, error: Error) async -> AppError {
        let appError = AppErrorClassifier().classify(error, correlation: .requestScoped())
        await telemetry.track("offline_queue.replay.failed", featureArea: featureArea, severity: appError.severity, correlation: appError.correlation, metadata: appError.metadata.merging(["operation": operation], uniquingKeysWith: { _, new in new }), outcome: "failure")
        return appError
    }

    public func deadLettered(operation: String, featureArea: FeatureArea, reason: String) async {
        let correlation = CorrelationContext.requestScoped()
        await telemetry.track("offline_queue.dead_lettered", featureArea: featureArea, severity: .error, correlation: correlation, metadata: ["operation": operation, "reason": reason], outcome: "dead_lettered")
    }
}
