import Foundation

struct TelemetryEnrichmentStage {
    func enrichErrorEvent(_ event: IncomingTelemetryEvent) -> IncomingTelemetryEvent {
        let enrichedPayload = TelemetryIngressSupport.enrichedErrorPayload(for: event)
        return IncomingTelemetryEvent(
            id: event.id,
            name: event.name,
            occurredAt: event.occurredAt,
            payload: enrichedPayload,
            requestID: event.requestID,
            traceID: event.traceID,
            actorID: event.actorID,
            sourceRuntime: event.sourceRuntime
        )
    }
}
