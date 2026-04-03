import Fluent
import Vapor

final class Incident: Model, Content {
    static let schema = "incidents"

    @ID(key: .id)
    var id: UUID?

    @Field(key: "title")
    var title: String

    @Field(key: "severity")
    var severity: String

    @Field(key: "status")
    var status: String

    @OptionalField(key: "owner_user_id")
    var ownerUserID: UUID?

    @OptionalField(key: "details")
    var details: String?

    @OptionalField(key: "acknowledged_at")
    var acknowledgedAt: Date?

    @OptionalField(key: "resolved_at")
    var resolvedAt: Date?

    @OptionalField(key: "integrity_hash")
    var integrityHash: String?

    @Timestamp(key: "created_at", on: .create)
    var createdAt: Date?

    @Timestamp(key: "updated_at", on: .update)
    var updatedAt: Date?

    init() {}

    init(id: UUID? = nil, title: String, severity: String, status: String, ownerUserID: UUID? = nil, details: String? = nil, acknowledgedAt: Date? = nil, resolvedAt: Date? = nil, integrityHash: String? = nil) {
        self.id = id
        self.title = title
        self.severity = severity
        self.status = status
        self.ownerUserID = ownerUserID
        self.details = details
        self.acknowledgedAt = acknowledgedAt
        self.resolvedAt = resolvedAt
        self.integrityHash = integrityHash
    }
}

extension Incident: @unchecked Sendable {}
