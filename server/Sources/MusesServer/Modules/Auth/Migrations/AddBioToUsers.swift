import Fluent

/// Migration responsible for adding the `bio` column to the `users` table.
/// This field stores the user's profile bio/description shown in the profile header.
struct AddBioToUsers: AsyncMigration {

    func prepare(on database: any Database) async throws {
        try await database.schema("users")
            .field("bio", .string)  // Optional bio text for the profile header
            .update()
    }

    func revert(on database: any Database) async throws {
        try await database.schema("users")
            .deleteField("bio")
            .update()
    }
}
