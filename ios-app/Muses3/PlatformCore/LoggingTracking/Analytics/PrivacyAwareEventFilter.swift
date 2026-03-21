import Combine
import Foundation

public nonisolated struct PrivacyAwareEventFilter: Sendable {
    private let redactor: SecretRedactor

    public init(redactor: SecretRedactor = SecretRedactor()) {
        self.redactor = redactor
    }

    public func sanitize(_ event: AnalyticsEvent) -> AnalyticsEvent {
        AnalyticsEvent(
            id: event.id,
            name: event.name,
            type: event.type,
            severity: event.severity,
            payload: AnalyticsPayload(attributes: redactor.redact(metadata: event.payload.attributes)),
            context: AnalyticsContext(
                featureArea: event.context.featureArea,
                correlation: redactor.redact(correlation: event.context.correlation),
                privacyClassification: event.context.privacyClassification,
                metadata: redactor.redact(metadata: event.context.metadata)
            ),
            occurredAt: event.occurredAt,
            funnel: event.funnel,
            step: event.step,
            outcome: event.outcome
        )
    }

    public func allows(_ event: AnalyticsEvent) -> Bool {
        event.context.privacyClassification != .highlySensitive
    }
}
