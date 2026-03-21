import Foundation

public enum AuthenticationTelemetryName: Sendable {
    case presenterScreenEntered
    case presenterCTATapped
    case presenterValidationFailed
    case presenterStateTransitionChanged
    case presenterUserVisibleErrorShown
    case interactorOperationStarted
    case interactorOperationSucceeded
    case interactorOperationFailed
    case interactorRetryScheduled
    case interactorOfflineFallbackEntered

    var catalogName: String {
        switch self {
        case .presenterScreenEntered: ObservabilityCatalog.Authentication.presenterScreenEntered
        case .presenterCTATapped: ObservabilityCatalog.Authentication.presenterCTATapped
        case .presenterValidationFailed: ObservabilityCatalog.Authentication.presenterValidationFailed
        case .presenterStateTransitionChanged: ObservabilityCatalog.Authentication.presenterStateTransitionChanged
        case .presenterUserVisibleErrorShown: ObservabilityCatalog.Authentication.presenterUserVisibleErrorShown
        case .interactorOperationStarted: ObservabilityCatalog.Authentication.interactorOperationStarted
        case .interactorOperationSucceeded: ObservabilityCatalog.Authentication.interactorOperationSucceeded
        case .interactorOperationFailed: ObservabilityCatalog.Authentication.interactorOperationFailed
        case .interactorRetryScheduled: ObservabilityCatalog.Authentication.interactorRetryScheduled
        case .interactorOfflineFallbackEntered: ObservabilityCatalog.Authentication.interactorOfflineFallbackEntered
        }
    }
}

public enum SessionTelemetryName: Sendable {
    case restored
    case refreshStarted
    case refreshSucceeded
    case refreshFailed
    case logout
    case forcedSignout

    var catalogName: String {
        switch self {
        case .restored: ObservabilityCatalog.Session.restored
        case .refreshStarted: ObservabilityCatalog.Session.refreshStarted
        case .refreshSucceeded: ObservabilityCatalog.Session.refreshSucceeded
        case .refreshFailed: ObservabilityCatalog.Session.refreshFailed
        case .logout: ObservabilityCatalog.Session.logout
        case .forcedSignout: ObservabilityCatalog.Session.forcedSignout
        }
    }
}

public nonisolated struct InfrastructureTelemetry: Sendable {
    private let analytics: AnalyticsEngine
    private let diagnostics: DiagnosticsCenter

    public init(analytics: AnalyticsEngine, diagnostics: DiagnosticsCenter) {
        self.analytics = analytics
        self.diagnostics = diagnostics
    }

    public func captureRequestAudit(_ audit: RequestAudit) async {
        await diagnostics.captureRequestAudit(audit)
    }

    public func trackAuthentication(
        _ name: AuthenticationTelemetryName,
        type: AnalyticsEventType = .userAction,
        severity: TelemetrySeverity = .info,
        correlation: CorrelationContext = CorrelationContext(),
        metadata: [String: String] = [:],
        outcome: String? = nil
    ) async {
        await track(
            name.catalogName,
            type: type,
            featureArea: .authentication,
            severity: severity,
            correlation: correlation,
            metadata: metadata,
            outcome: outcome
        )
    }

    public func trackSession(
        _ name: SessionTelemetryName,
        severity: TelemetrySeverity = .info,
        correlation: CorrelationContext = CorrelationContext(),
        metadata: [String: String] = [:],
        outcome: String? = nil
    ) async {
        await track(
            name.catalogName,
            type: .stateTransition,
            featureArea: .authentication,
            severity: severity,
            correlation: correlation,
            metadata: metadata,
            outcome: outcome
        )
    }

    public func track(
        _ name: String,
        type: AnalyticsEventType = .userAction,
        featureArea: FeatureArea,
        severity: TelemetrySeverity = .info,
        correlation: CorrelationContext = CorrelationContext(),
        metadata: [String: String] = [:],
        outcome: String? = nil
    ) async {
        if ObservabilityCatalog.contains(eventName: name) == false {
            await diagnostics.captureBreadcrumb(
                category: "observability_catalog",
                message: "uncataloged_event_name",
                metadata: [
                    "event_name": name,
                    "feature_area": featureArea.rawValue
                ]
            )
        }

        let event = AnalyticsEvent(
            name: name,
            type: type,
            severity: severity,
            payload: AnalyticsPayload(attributes: metadata.merging(["severity": severity.rawValue], uniquingKeysWith: { _, new in new })),
            context: AnalyticsContext(
                featureArea: featureArea,
                correlation: correlation,
                privacyClassification: .internalOnly,
                metadata: metadata
            ),
            outcome: outcome
        )
        await analytics.track(event)
        await diagnostics.captureBreadcrumb(category: "telemetry", message: name, metadata: metadata)
    }
}

public nonisolated extension CorrelationContext {
    static func requestScoped(
        requestId: String = UUID().uuidString,
        traceId: String = UUID().uuidString,
        sessionId: String? = nil,
        deviceId: String? = nil,
        userId: String? = nil
    ) -> CorrelationContext {
        CorrelationContext(requestId: requestId, traceId: traceId, sessionId: sessionId, deviceId: deviceId, userId: userId)
    }
}

public nonisolated protocol AppErrorConvertible: Error {
    func asAppError(correlation: CorrelationContext) -> AppError
}
