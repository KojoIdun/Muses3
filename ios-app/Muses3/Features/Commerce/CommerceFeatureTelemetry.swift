import Foundation

struct CommerceFeatureTelemetry: Sendable {
    private let telemetry: SharedFeatureTelemetry

    init(telemetry: InfrastructureTelemetry) {
        self.telemetry = SharedFeatureTelemetry(
            telemetry: telemetry,
            featureArea: .commerce,
            namespace: SharedFeatureTelemetry.Namespace(
                presenterScreenEntered: ObservabilityCatalog.Commerce.presenterScreenEntered,
                presenterCTATapped: ObservabilityCatalog.Commerce.presenterCTATapped,
                presenterValidationFailed: ObservabilityCatalog.Commerce.presenterValidationFailed,
                presenterStateTransitionChanged: ObservabilityCatalog.Commerce.presenterStateTransitionChanged,
                presenterUserVisibleErrorShown: ObservabilityCatalog.Commerce.presenterUserVisibleErrorShown,
                interactorOperationStarted: ObservabilityCatalog.Commerce.interactorOperationStarted,
                interactorOperationSucceeded: ObservabilityCatalog.Commerce.interactorOperationSucceeded,
                interactorOperationFailed: ObservabilityCatalog.Commerce.interactorOperationFailed,
                interactorRetryScheduled: ObservabilityCatalog.Commerce.interactorRetryScheduled,
                interactorOfflineFallbackEntered: ObservabilityCatalog.Commerce.interactorOfflineFallbackEntered
            )
        )
    }

    func presenterScreenEntered(flow: String, screen: String) { telemetry.presenterScreenEntered(flow: flow, screen: screen) }
    func presenterCTATapped(flow: String, screen: String, cta: String) { telemetry.presenterCTATapped(flow: flow, screen: screen, cta: cta) }
    func presenterValidationFailed(flow: String, screen: String, field: String, reason: String) { telemetry.presenterValidationFailed(flow: flow, screen: screen, field: field, reason: reason) }
    func presenterStateTransitionChanged(flow: String, screen: String, from: String, to: String) { telemetry.presenterStateTransitionChanged(flow: flow, screen: screen, from: from, to: to) }
    func presenterUserVisibleErrorShown(flow: String, screen: String, reason: String) { telemetry.presenterUserVisibleErrorShown(flow: flow, screen: screen, reason: reason) }
    func interactorOperationStarted(flow: String, operation: String, metadata: [String: String] = [:]) { telemetry.interactorOperationStarted(flow: flow, operation: operation, metadata: metadata) }
    func interactorOperationSucceeded(flow: String, operation: String, metadata: [String: String] = [:]) { telemetry.interactorOperationSucceeded(flow: flow, operation: operation, metadata: metadata) }
    func interactorOperationFailed(flow: String, operation: String, reason: String, metadata: [String: String] = [:]) { telemetry.interactorOperationFailed(flow: flow, operation: operation, reason: reason, metadata: metadata) }
    func interactorRetryScheduled(flow: String, operation: String, retryInSeconds: Int, metadata: [String: String] = [:]) { telemetry.interactorRetryScheduled(flow: flow, operation: operation, retryInSeconds: retryInSeconds, metadata: metadata) }
    func interactorOfflineFallbackEntered(flow: String, operation: String, fallback: String, metadata: [String: String] = [:]) { telemetry.interactorOfflineFallbackEntered(flow: flow, operation: operation, fallback: fallback, metadata: metadata) }
}
