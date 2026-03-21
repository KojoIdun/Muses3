import Foundation

struct AuthenticationFeatureTelemetry: Sendable {
    private let telemetry: InfrastructureTelemetry

    init(telemetry: InfrastructureTelemetry) {
        self.telemetry = telemetry
    }

    func presenterScreenEntered(flow: String, screen: String) {
        emit("presenter.screen_entered", type: .screenView, metadata: ["flow": flow, "screen": screen], outcome: "entered")
    }

    func presenterCTATapped(flow: String, screen: String, cta: String) {
        emit("presenter.cta_tapped", metadata: ["flow": flow, "screen": screen, "cta": cta], outcome: "tapped")
    }

    func presenterValidationFailed(flow: String, screen: String, field: String, reason: String) {
        emit("presenter.validation_failed", severity: .notice, metadata: ["flow": flow, "screen": screen, "field": field, "reason": reason], outcome: "validation_failed")
    }

    func presenterStateTransitionChanged(flow: String, screen: String, from: String, to: String) {
        emit("presenter.state_transition_changed", severity: .notice, metadata: ["flow": flow, "screen": screen, "from": from, "to": to], outcome: "transitioned")
    }

    func presenterUserVisibleErrorShown(flow: String, screen: String, reason: String) {
        emit("presenter.user_visible_error_shown", severity: .warning, metadata: ["flow": flow, "screen": screen, "reason": reason], outcome: "shown")
    }

    func interactorOperationStarted(flow: String, operation: String, metadata: [String: String] = [:]) {
        emit("interactor.operation_started", metadata: metadata.merging(["flow": flow, "operation": operation], uniquingKeysWith: { _, new in new }), outcome: "started")
    }

    func interactorOperationSucceeded(flow: String, operation: String, metadata: [String: String] = [:]) {
        emit("interactor.operation_succeeded", metadata: metadata.merging(["flow": flow, "operation": operation], uniquingKeysWith: { _, new in new }), outcome: "success")
    }

    func interactorOperationFailed(flow: String, operation: String, reason: String, metadata: [String: String] = [:]) {
        emit("interactor.operation_failed", severity: .warning, metadata: metadata.merging(["flow": flow, "operation": operation, "reason": reason], uniquingKeysWith: { _, new in new }), outcome: "failure")
    }

    func interactorRetryScheduled(flow: String, operation: String, retryInSeconds: Int, metadata: [String: String] = [:]) {
        emit("interactor.retry_scheduled", severity: .notice, metadata: metadata.merging(["flow": flow, "operation": operation, "retry_in_seconds": String(retryInSeconds)], uniquingKeysWith: { _, new in new }), outcome: "scheduled")
    }

    func interactorOfflineFallbackEntered(flow: String, operation: String, fallback: String, metadata: [String: String] = [:]) {
        emit("interactor.offline_fallback_entered", severity: .notice, metadata: metadata.merging(["flow": flow, "operation": operation, "fallback": fallback], uniquingKeysWith: { _, new in new }), outcome: "entered")
    }

    private func emit(
        _ name: String,
        type: AnalyticsEventType = .userAction,
        severity: TelemetrySeverity = .info,
        metadata: [String: String],
        outcome: String
    ) {
        Task {
            await telemetry.track("authentication.\(name)", type: type, featureArea: .authentication, severity: severity, metadata: metadata, outcome: outcome)
        }
    }
}

extension AuthenticationFeatureTelemetry {
    static func login(_ telemetry: InfrastructureTelemetry) -> AuthenticationFeatureTelemetry { AuthenticationFeatureTelemetry(telemetry: telemetry) }
    static func signup(_ telemetry: InfrastructureTelemetry) -> AuthenticationFeatureTelemetry { AuthenticationFeatureTelemetry(telemetry: telemetry) }
    static func emailVerification(_ telemetry: InfrastructureTelemetry) -> AuthenticationFeatureTelemetry { AuthenticationFeatureTelemetry(telemetry: telemetry) }
    static func phoneVerification(_ telemetry: InfrastructureTelemetry) -> AuthenticationFeatureTelemetry { AuthenticationFeatureTelemetry(telemetry: telemetry) }
    static func verificationMethodSelection(_ telemetry: InfrastructureTelemetry) -> AuthenticationFeatureTelemetry { AuthenticationFeatureTelemetry(telemetry: telemetry) }
}
