import Fluent

struct AddIncidentLifecycleColumns: AsyncMigration {
    func prepare(on database: any Database) async throws {
        try await database.schema(Incident.schema)
            .field("acknowledged_at", .datetime)
            .field("resolved_at", .datetime)
            .update()
    }

    func revert(on database: any Database) async throws {
        try await database.schema(Incident.schema)
            .deleteField("resolved_at")
            .deleteField("acknowledged_at")
            .update()
    }
}
