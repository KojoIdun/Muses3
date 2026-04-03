import Fluent

struct CreateSessionAuditRecord: AsyncMigration {
    func prepare(on database: any Database) async throws {
        try await database.schema(SessionAuditRecord.schema)
            .id()
            .field("user_id", .uuid, .required, .references(User.schema, .id, onDelete: .cascade))
            .field("session_id", .uuid)
            .field("event_type", .string, .required)
            .field("metadata_json", .dictionary(of: .string), .required)
            .field("occurred_at", .datetime, .required)
            .create()
    }

    func revert(on database: any Database) async throws {
        try await database.schema(SessionAuditRecord.schema).delete()
    }
}
