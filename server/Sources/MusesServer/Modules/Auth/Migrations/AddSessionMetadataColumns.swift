import Fluent

struct AddSessionMetadataColumns: AsyncMigration {
    func prepare(on database: any Database) async throws {
        try await database.schema(Session.schema)
            .field("device_name", .string)
            .field("client_platform", .string)
            .field("client_version", .string)
            .field("last_ip_hash", .string)
            .field("last_user_agent_hash", .string)
            .update()
    }

    func revert(on database: any Database) async throws {
        try await database.schema(Session.schema)
            .deleteField("last_user_agent_hash")
            .deleteField("last_ip_hash")
            .deleteField("client_version")
            .deleteField("client_platform")
            .deleteField("device_name")
            .update()
    }
}
