import Fluent
import SQLKit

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

        guard let sqlDatabase = database as? any SQLDatabase else {
            return
        }

        try await sqlDatabase.raw("CREATE INDEX IF NOT EXISTS idx_refresh_token_families_user_id ON \(ident: RefreshTokenFamily.schema) (user_id)").run()
        try await sqlDatabase.raw("CREATE INDEX IF NOT EXISTS idx_refresh_token_families_family_id ON \(ident: RefreshTokenFamily.schema) (family_id)").run()
        try await sqlDatabase.raw("CREATE INDEX IF NOT EXISTS idx_refresh_token_families_expires_at ON \(ident: RefreshTokenFamily.schema) (expires_at)").run()
        try await sqlDatabase.raw("CREATE INDEX IF NOT EXISTS idx_refresh_token_families_revoked_at ON \(ident: RefreshTokenFamily.schema) (revoked_at)").run()
    }

    func revert(on database: any Database) async throws {
        try await database.schema(RefreshTokenFamily.schema).delete()
    }
}
