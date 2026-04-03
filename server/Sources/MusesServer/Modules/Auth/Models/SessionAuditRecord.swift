import Fluent
import Foundation

final class SessionAuditRecord: Model {
    static let schema = "session_audit"

    @ID(key: .id)
    var id: UUID?

    @Field(key: "user_id")
    var userID: UUID

    @OptionalField(key: "session_id")
    var sessionID: UUID?

    @Field(key: "event_type")
    var eventType: String

    @Field(key: "metadata_json")
    var metadataJSON: [String: String]

    @Field(key: "occurred_at")
    var occurredAt: Date

    init() {}

    init(
        id: UUID? = nil,
        userID: UUID,
        sessionID: UUID?,
        eventType: String,
        metadataJSON: [String: String],
        occurredAt: Date = Date()
    ) {
        self.id = id
        self.userID = userID
        self.sessionID = sessionID
        self.eventType = eventType
        self.metadataJSON = metadataJSON
        self.occurredAt = occurredAt
    }
}

extension SessionAuditRecord: @unchecked Sendable {}
