import Fluent
import Foundation

struct DatabaseAuditWriter: AuditWriter {
    let database: any Database

    func write(_ event: AuditEvent) async throws {
        let metadataJSON = try ObservabilityJSONCoder.encode(event.metadata)
        let record = AuditLogRecord(
            id: event.id,
            occurredAt: event.occurredAt,
            actorType: event.actorID == nil ? "system" : "user",
            actorUserID: event.actorID,
            actorAdminID: nil,
            targetType: event.targetID == nil ? nil : "entity",
            targetID: event.targetID?.uuidString.lowercased(),
            actionName: event.action,
            requestID: event.metadata["request_id"],
            traceID: event.metadata["trace_id"],
            ipHash: nil,
            userAgentHash: nil,
            result: event.metadata["result"] ?? "success",
            reasonCode: event.metadata["reason_code"],
            beforeJSON: nil,
            afterJSON: nil,
            metadataJSON: metadataJSON
        )

        try await record.create(on: database)
    }
}
