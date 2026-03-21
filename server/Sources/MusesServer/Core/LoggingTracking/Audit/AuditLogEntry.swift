import Foundation
import Fluent

final class AuditLogEntry: Model, @unchecked Sendable {
    static let schema = "audit_log"

    @ID(key: .id)
    var id: UUID?

    @Field(key: "occurred_at")
    var occurredAt: Date

    @Field(key: "actor_type")
    var actorType: String

    @OptionalField(key: "actor_user_id")
    var actorUserID: UUID?

    @OptionalField(key: "actor_admin_id")
    var actorAdminID: UUID?

    @Field(key: "target_type")
    var targetType: String

    @Field(key: "target_id")
    var targetID: String

    @Field(key: "action_name")
    var actionName: String

    @OptionalField(key: "request_id")
    var requestID: String?

    @OptionalField(key: "trace_id")
    var traceID: String?

    @OptionalField(key: "ip_hash")
    var ipHash: String?

    @OptionalField(key: "user_agent_hash")
    var userAgentHash: String?

    @Field(key: "result")
    var result: String

    @OptionalField(key: "reason_code")
    var reasonCode: String?

    @OptionalField(key: "before_json")
    var beforeJSON: AuditPayload?

    @OptionalField(key: "after_json")
    var afterJSON: AuditPayload?

    @OptionalField(key: "metadata_json")
    var metadataJSON: AuditPayload?

    init() {}

    init(event: AuditEvent) {
        self.id = event.id
        self.occurredAt = event.occurredAt
        self.actorType = event.actorType ?? "anonymous"
        self.actorUserID = event.actorUserID
        self.actorAdminID = event.actorAdminID
        self.targetType = event.targetType
        self.targetID = event.targetID
        self.actionName = event.action
        self.requestID = event.requestID
        self.traceID = event.traceID
        self.ipHash = event.ipHash
        self.userAgentHash = event.userAgentHash
        self.result = event.result
        self.reasonCode = event.reasonCode
        self.beforeJSON = event.before
        self.afterJSON = event.after
        self.metadataJSON = event.metadata
    }
}
