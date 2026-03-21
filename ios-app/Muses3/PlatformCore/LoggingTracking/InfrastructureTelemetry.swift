import Foundation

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
