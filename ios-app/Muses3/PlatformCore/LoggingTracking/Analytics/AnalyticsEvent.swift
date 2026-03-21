import Foundation

public nonisolated struct AnalyticsEvent: Codable, Sendable {
    public let id: UUID
    public let name: String
    public let type: AnalyticsEventType
    public let severity: TelemetrySeverity
    public let payload: AnalyticsPayload
    public let context: AnalyticsContext
    public let occurredAt: Date
    public let funnel: String?
    public let step: String?
    public let outcome: String?

    public init(
        id: UUID = UUID(),
        name: String,
        type: AnalyticsEventType,
        severity: TelemetrySeverity = .info,
        payload: AnalyticsPayload = AnalyticsPayload(),
        context: AnalyticsContext,
        occurredAt: Date = Date(),
        funnel: String? = nil,
        step: String? = nil,
        outcome: String? = nil
    ) {
        self.id = id
        self.name = name
        self.type = type
        self.severity = severity
        self.payload = payload
        self.context = context
        self.occurredAt = occurredAt
        self.funnel = funnel
        self.step = step
        self.outcome = outcome
    }

    public var envelope: AnalyticsEventEnvelope {
        AnalyticsEventEnvelope(
            telemetry: TelemetryEventEnvelope(
                eventName: name,
                eventId: id,
                occurredAt: occurredAt,
                featureArea: context.featureArea,
                privacyClassification: context.privacyClassification,
                severity: severity,
                correlation: context.correlation,
                metadata: context.metadata.merging(payload.attributes, uniquingKeysWith: { _, new in new })
            ),
            funnel: funnel,
            step: step,
            outcome: outcome
        )
    }
}
