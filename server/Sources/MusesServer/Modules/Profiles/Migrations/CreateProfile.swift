import Fluent

/// Migration responsible for creating the `profiles` table.
/// Each profile record references a user via foreign key and stores profile-specific settings.
struct CreateProfile: AsyncMigration {

    func prepare(on database: any Database) async throws {
        try await database.schema("profiles")
            .id()
            .field("user_id", .uuid, .required, .references("users", "id"))
            .field("visibility_mode", .string, .required, .sql(.default("public")))  // 'public' | 'private'
            .field("is_searchable", .bool, .required, .sql(.default(true)))
            .field("projection_version", .int, .sql(.default(0)))  // Cache invalidation counter
            .field("projection_cache_invalidated_at", .datetime)  // Timestamp of last invalidation
            .field("created_at", .datetime)
            .field("updated_at", .datetime)
            .unique(on: "user_id")  // One profile per user
            .create()
    }

    func revert(on database: any Database) async throws {
        try await database.schema("profiles").delete()
    }
}
