import Foundation
import Vapor

struct PurchaseService {
    static func recordAction(
        actorID: UUID,
        orderID: String,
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
                targetType: "order",
                targetID: orderID,
                result: result,
                actorUserID: actorID,
                actorType: "user",
                reasonCode: reasonCode,
                before: before.map(AuditRedaction.sanitize),
                after: after.map(AuditRedaction.sanitize),
                metadata: metadata.merging(["module": "commerce"]) { _, new in new }
            ),
            on: req
        )
    }
}
