import Fluent

struct AddIntegrityHashColumnsToOperations: AsyncMigration {
    func prepare(on database: any Database) async throws {
        try await database.schema(Incident.schema)
            .field("integrity_hash", .string)
            .update()

        try await database.schema(DeploymentRecord.schema)
            .field("integrity_hash", .string)
            .update()
    }

    func revert(on database: any Database) async throws {
        try await database.schema(DeploymentRecord.schema)
            .deleteField("integrity_hash")
            .update()

        try await database.schema(Incident.schema)
            .deleteField("integrity_hash")
            .update()
    }
}
