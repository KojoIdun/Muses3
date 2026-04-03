import Fluent
import Vapor

final class DeploymentRecord: Model, Content {
    static let schema = "deployment_records"

    @ID(key: .id)
    var id: UUID?

    @Field(key: "version")
    var version: String

    @Field(key: "environment")
    var environment: String

    @OptionalField(key: "actor_user_id")
    var actorUserID: UUID?

    @OptionalField(key: "notes")
    var notes: String?

    @Field(key: "deployed_at")
    var deployedAt: Date

    @OptionalField(key: "integrity_hash")
    var integrityHash: String?

    init() {}

    init(id: UUID? = nil, version: String, environment: String, actorUserID: UUID? = nil, notes: String? = nil, deployedAt: Date, integrityHash: String? = nil) {
        self.id = id
        self.version = version
        self.environment = environment
        self.actorUserID = actorUserID
        self.notes = notes
        self.deployedAt = deployedAt
        self.integrityHash = integrityHash
    }
}

extension DeploymentRecord: @unchecked Sendable {}
