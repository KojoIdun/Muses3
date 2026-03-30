import Fluent
import Foundation

final class AuditLogRecord: Model {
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

    @OptionalField(key: "target_type")
    var targetType: String?

    @OptionalField(key: "target_id")
    var targetID: String?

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
    var beforeJSON: [String: String]?

    @OptionalField(key: "after_json")
    var afterJSON: [String: String]?

    @Field(key: "metadata_json")
    var metadataJSON: [String: String]

    init() {}

    init(
        id: UUID? = nil,
        occurredAt: Date,
        actorType: String,
        actorUserID: UUID?,
        actorAdminID: UUID?,
        targetType: String?,
        targetID: String?,
        actionName: String,
        requestID: String?,
        traceID: String?,
        ipHash: String?,
        userAgentHash: String?,
        result: String,
        reasonCode: String?,
        beforeJSON: [String: String]?,
        afterJSON: [String: String]?,
        metadataJSON: [String: String]
    ) {
        self.id = id
        self.occurredAt = occurredAt
        self.actorType = actorType
        self.actorUserID = actorUserID
        self.actorAdminID = actorAdminID
        self.targetType = targetType
        self.targetID = targetID
        self.actionName = actionName
        self.requestID = requestID
        self.traceID = traceID
        self.ipHash = ipHash
        self.userAgentHash = userAgentHash
        self.result = result
        self.reasonCode = reasonCode
        self.beforeJSON = beforeJSON
        self.afterJSON = afterJSON
        self.metadataJSON = metadataJSON
    }
}

extension AuditLogRecord: @unchecked Sendable {}
