import Foundation

public actor OfflineQueueTelemetry {
    private let telemetry: InfrastructureTelemetry

    public init(telemetry: InfrastructureTelemetry) {
        self.telemetry = telemetry
    }

    public func operationQueued(operation: String, featureArea: FeatureArea) async {
        await telemetry.track(ObservabilityCatalog.OfflineQueue.operationQueued, featureArea: featureArea, metadata: ["operation": operation], outcome: "queued")
    }

    public func replayStarted(operation: String, featureArea: FeatureArea) async {
        await telemetry.track(ObservabilityCatalog.OfflineQueue.replayStarted, featureArea: featureArea, metadata: ["operation": operation], outcome: "started")
    }

    public func replaySucceeded(operation: String, featureArea: FeatureArea) async {
        await telemetry.track(ObservabilityCatalog.OfflineQueue.replaySucceeded, featureArea: featureArea, metadata: ["operation": operation], outcome: "success")
    }

    public func replayFailed(operation: String, featureArea: FeatureArea, error: Error) async -> AppError {
        let appError = AppErrorClassifier().classify(error, correlation: .requestScoped())
        await telemetry.track(ObservabilityCatalog.OfflineQueue.replayFailed, featureArea: featureArea, severity: appError.severity, correlation: appError.correlation, metadata: appError.metadata.merging(["operation": operation], uniquingKeysWith: { _, new in new }), outcome: "failure")
        return appError
    }

    public func deadLettered(operation: String, featureArea: FeatureArea, reason: String) async {
        let correlation = CorrelationContext.requestScoped()
        await telemetry.track(ObservabilityCatalog.OfflineQueue.deadLettered, featureArea: featureArea, severity: .error, correlation: correlation, metadata: ["operation": operation, "reason": reason], outcome: "dead_lettered")
    }
}
