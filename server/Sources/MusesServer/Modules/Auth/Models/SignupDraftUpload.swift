import Fluent
import Foundation

/// Tracks issued upload keys until the associated draft has been purged.
final class SignupDraftUpload: Model, @unchecked Sendable {
    static let schema = "signup_draft_uploads"

    @ID(key: .id) var id: UUID?
    @Field(key: "draft_id") var draftID: UUID
    @Field(key: "object_key") var objectKey: String
    @Field(key: "delete_after") var deleteAfter: Date

    init() {}

    init(draftID: UUID, objectKey: String, deleteAfter: Date) {
        self.draftID = draftID
        self.objectKey = objectKey
        self.deleteAfter = deleteAfter
    }
}

struct CreateSignupDraftUpload: AsyncMigration {
    func prepare(on database: any Database) async throws {
        // Keep issued keys after the parent draft is deleted so storage failures can be retried.
        try await database.schema(SignupDraftUpload.schema)
            .id()
            .field("draft_id", .uuid, .required)
            .field("object_key", .string, .required)
            .field("delete_after", .datetime, .required)
            .unique(on: "object_key")
            .create()
    }

    func revert(on database: any Database) async throws {
        try await database.schema(SignupDraftUpload.schema).delete()
    }
}
