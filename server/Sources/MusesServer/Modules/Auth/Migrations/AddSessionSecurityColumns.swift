import Fluent

struct AddSessionSecurityColumns: AsyncMigration {
    func prepare(on database: any Database) async throws {
        try await database.schema(Session.schema)
            .field("revoked_at", .datetime)
            .field("revoked_reason", .string)
            .field("last_seen_at", .datetime)
            .update()
    }

    func revert(on database: any Database) async throws {
        try await database.schema(Session.schema)
            .deleteField("last_seen_at")
            .deleteField("revoked_reason")
            .deleteField("revoked_at")
            .update()
    }
}
