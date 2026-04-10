import Fluent

/// Adds lookup-hash column for refresh token family rows.
///
/// This remains additive: old rows can keep null until rotated.
struct AddRefreshTokenLookupHashToFamily: AsyncMigration {
    func prepare(on database: any Database) async throws {
        try await database.schema(RefreshTokenFamily.schema)
            .field("token_lookup_hash", .string)
            .update()

        try await database.schema(RefreshTokenFamily.schema)
            .index("idx_refresh_token_families_lookup_hash", on: "token_lookup_hash")
            .update()
    }

    func revert(on database: any Database) async throws {
        try await database.schema(RefreshTokenFamily.schema)
            .deleteField("token_lookup_hash")
            .update()
    }
}
