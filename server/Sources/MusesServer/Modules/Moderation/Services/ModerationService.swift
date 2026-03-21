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
        try await req.application.auditService.record(
            AuditDescriptor(
                action: action,
                targetType: targetType,
                targetID: targetID,
                result: result,
                actorUserID: actorID,
                actorType: actorID == nil ? "staff" : "user",
                reasonCode: reasonCode,
                before: before.map(AuditRedaction.sanitize),
                after: after.map(AuditRedaction.sanitize),
                metadata: metadata.merging(["module": "moderation"]) { _, new in new }
            ),
            on: req
        )
    }
}
