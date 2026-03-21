import Foundation

struct SharedFeatureTelemetry: Sendable {
    struct Namespace: Sendable {
        let presenterScreenEntered: String
        let presenterCTATapped: String
        let presenterValidationFailed: String
        let presenterStateTransitionChanged: String
        let presenterUserVisibleErrorShown: String
        let interactorOperationStarted: String
        let interactorOperationSucceeded: String
        let interactorOperationFailed: String
        let interactorRetryScheduled: String
        let interactorOfflineFallbackEntered: String
    }

    private let telemetry: InfrastructureTelemetry
    private let featureArea: FeatureArea
    private let namespace: Namespace

    init(telemetry: InfrastructureTelemetry, featureArea: FeatureArea, namespace: Namespace) {
        self.telemetry = telemetry
        self.featureArea = featureArea
        self.namespace = namespace
    }

    func presenterScreenEntered(flow: String, screen: String) {
        emit(namespace.presenterScreenEntered, type: .screenView, metadata: ["flow": flow, "screen": screen], outcome: "entered")
    }

    func presenterCTATapped(flow: String, screen: String, cta: String) {
        emit(namespace.presenterCTATapped, metadata: ["flow": flow, "screen": screen, "cta": cta], outcome: "tapped")
    }

    func presenterValidationFailed(flow: String, screen: String, field: String, reason: String) {
        emit(namespace.presenterValidationFailed, severity: .notice, metadata: ["flow": flow, "screen": screen, "field": field, "reason": reason], outcome: "validation_failed")
    }

    func presenterStateTransitionChanged(flow: String, screen: String, from: String, to: String) {
        emit(namespace.presenterStateTransitionChanged, severity: .notice, metadata: ["flow": flow, "screen": screen, "from": from, "to": to], outcome: "transitioned")
    }

    func presenterUserVisibleErrorShown(flow: String, screen: String, reason: String) {
        emit(namespace.presenterUserVisibleErrorShown, severity: .warning, metadata: ["flow": flow, "screen": screen, "reason": reason], outcome: "shown")
    }

    func interactorOperationStarted(flow: String, operation: String, metadata: [String: String] = [:]) {
        emit(namespace.interactorOperationStarted, metadata: metadata.merging(["flow": flow, "operation": operation], uniquingKeysWith: { _, new in new }), outcome: "started")
    }

    func interactorOperationSucceeded(flow: String, operation: String, metadata: [String: String] = [:]) {
        emit(namespace.interactorOperationSucceeded, metadata: metadata.merging(["flow": flow, "operation": operation], uniquingKeysWith: { _, new in new }), outcome: "success")
    }

    func interactorOperationFailed(flow: String, operation: String, reason: String, metadata: [String: String] = [:]) {
        emit(namespace.interactorOperationFailed, severity: .warning, metadata: metadata.merging(["flow": flow, "operation": operation, "reason": reason], uniquingKeysWith: { _, new in new }), outcome: "failure")
    }

    func interactorRetryScheduled(flow: String, operation: String, retryInSeconds: Int, metadata: [String: String] = [:]) {
        emit(namespace.interactorRetryScheduled, severity: .notice, metadata: metadata.merging(["flow": flow, "operation": operation, "retry_in_seconds": String(retryInSeconds)], uniquingKeysWith: { _, new in new }), outcome: "scheduled")
    }

    func interactorOfflineFallbackEntered(flow: String, operation: String, fallback: String, metadata: [String: String] = [:]) {
        emit(namespace.interactorOfflineFallbackEntered, severity: .notice, metadata: metadata.merging(["flow": flow, "operation": operation, "fallback": fallback], uniquingKeysWith: { _, new in new }), outcome: "entered")
    }

    private func emit(
        _ name: String,
        type: AnalyticsEventType = .userAction,
        severity: TelemetrySeverity = .info,
        metadata: [String: String],
        outcome: String
    ) {
        Task {
            await telemetry.track(name, type: type, featureArea: featureArea, severity: severity, metadata: metadata, outcome: outcome)
        }
    }
}
