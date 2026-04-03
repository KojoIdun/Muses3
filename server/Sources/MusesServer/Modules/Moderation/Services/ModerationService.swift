import Foundation
import Vapor

struct ModerationService {
    static func recordAction(
        actorID: UUID?,
        targetType: String,
        targetID: String,
        action: String,
        result: String,
        reasonCode: String? = nil,
        before: [String: String]? = nil,
        after: [String: String]? = nil,
        metadata: [String: String] = [:],
        req: Request
    ) async throws {
        var eventMetadata = metadata.merging([
            "module": "moderation",
            "target_type": targetType,
            "target_id": targetID,
            "result": result,
            "actor_type": actorID == nil ? "staff" : "user",
            "request_id": req.correlationContext.requestID,
            "trace_id": req.correlationContext.traceID,
            "source": req.correlationContext.source
        ]) { _, new in new }
        if let reasonCode {
            eventMetadata["reason_code"] = reasonCode
        }
        if let before {
            for (key, value) in sanitize(before) {
                eventMetadata["before_\(key)"] = value
            }
        }
        if let after {
            for (key, value) in sanitize(after) {
                eventMetadata["after_\(key)"] = value
            }
        }

        try await req.application.auditService.record(
            AuditEvent(
                id: UUID(),
                action: action,
                occurredAt: Date(),
                actorID: actorID,
                targetID: UUID(uuidString: targetID),
                metadata: eventMetadata
            )
        )
    }

    private static func sanitize(_ values: [String: String]) -> [String: String] {
        values.reduce(into: [:]) { partialResult, item in
            let key = item.key.lowercased()
            if key.contains("password")
                || key.contains("token")
                || key.contains("secret")
                || key.contains("code")
                || key.contains("email")
                || key.contains("phone")
                || key.contains("destination")
                || key.contains("identifier")
            {
                partialResult[item.key] = "[redacted]"
            } else {
                partialResult[item.key] = item.value
            }
        }
    }
}
