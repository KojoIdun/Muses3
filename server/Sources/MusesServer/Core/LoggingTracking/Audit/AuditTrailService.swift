import Foundation

struct AuditTrailService {
    let writer: any AuditWriter

    func record(action: String, correlation: CorrelationContext, metadata: [String: String] = [:]) async throws {
        let event = AuditEvent(id: UUID(), action: action, occurredAt: Date(), actorID: correlation.actorID, actorType: correlation.actorType, requestID: correlation.requestID, traceID: correlation.traceID, metadata: metadata)
        try await writer.append(event)
    }
}
