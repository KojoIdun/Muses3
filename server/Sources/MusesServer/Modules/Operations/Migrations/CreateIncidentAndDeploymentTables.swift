import Fluent

struct CreateIncidentAndDeploymentTables: AsyncMigration {
    func prepare(on database: any Database) async throws {
        try await database.schema(Incident.schema)
            .id()
            .field("title", .string, .required)
            .field("severity", .string, .required)
            .field("status", .string, .required)
            .field("owner_user_id", .uuid)
            .field("details", .string)
            .field("created_at", .datetime)
            .field("updated_at", .datetime)
            .create()

        try await database.schema(DeploymentRecord.schema)
            .id()
            .field("version", .string, .required)
            .field("environment", .string, .required)
            .field("actor_user_id", .uuid)
            .field("notes", .string)
            .field("deployed_at", .datetime, .required)
            .create()
    }

    func revert(on database: any Database) async throws {
        try await database.schema(DeploymentRecord.schema).delete()
        try await database.schema(Incident.schema).delete()
    }
}
