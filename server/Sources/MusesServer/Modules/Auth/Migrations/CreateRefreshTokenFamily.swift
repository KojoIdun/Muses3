import Fluent

/// Creates refresh-token family table used for hashed refresh token lineage.
struct CreateRefreshTokenFamily: AsyncMigration {
    func prepare(on database: any Database) async throws {
        try await database.schema(RefreshTokenFamily.schema)
            .id()
            .field("user_id", .uuid, .required, .references(User.schema, "id", onDelete: .cascade))
            .field("family_id", .uuid, .required)
            .field("token_hash", .string, .required)
            .field("issued_at", .datetime, .required)
            .field("expires_at", .datetime, .required)
            .field("revoked_at", .datetime)
            .field("replaced_by_family_id", .uuid)
            .field("reuse_detected_at", .datetime)
            .field("created_at", .datetime)
            .create()

        try await database.schema(RefreshTokenFamily.schema)
            .index("idx_refresh_token_families_user_id", on: "user_id")
            .index("idx_refresh_token_families_family_id", on: "family_id")
            .index("idx_refresh_token_families_expires_at", on: "expires_at")
            .index("idx_refresh_token_families_revoked_at", on: "revoked_at")
            .update()
    }

    func revert(on database: any Database) async throws {
        try await database.schema(RefreshTokenFamily.schema).delete()
    }
}
