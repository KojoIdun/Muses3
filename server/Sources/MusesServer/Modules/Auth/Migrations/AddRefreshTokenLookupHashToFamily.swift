import Fluent
import SQLKit

/// Adds lookup-hash column for refresh token family rows.
///
/// This remains additive: old rows can keep null until rotated.
struct AddRefreshTokenLookupHashToFamily: AsyncMigration {
    func prepare(on database: any Database) async throws {
        try await database.schema(RefreshTokenFamily.schema)
            .field("token_lookup_hash", .string)
            .update()

        guard let sqlDatabase = database as? any SQLDatabase else {
            return
        }

        try await sqlDatabase.raw("CREATE INDEX IF NOT EXISTS idx_refresh_token_families_lookup_hash ON \(ident: RefreshTokenFamily.schema) (token_lookup_hash)").run()
    }

    func revert(on database: any Database) async throws {
        try await database.schema(RefreshTokenFamily.schema)
            .deleteField("token_lookup_hash")
            .update()
    }
}
