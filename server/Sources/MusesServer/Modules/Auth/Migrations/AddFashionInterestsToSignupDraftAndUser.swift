import Fluent // Needed because this file defines a Fluent migration that alters existing signup/auth tables.

// MARK: - AddFashionInterestsToSignupDraftAndUser
//
// Migration responsible for adding fashion-interest storage columns to
// both signup drafts and committed users.
struct AddFashionInterestsToSignupDraftAndUser: AsyncMigration {

    func prepare(on database: any Database) async throws {
        try await database.schema("signup_drafts")
            .field("fashion_interests_json", .string)
            .update()

        try await database.schema("users")
            .field("fashion_interests_json", .string)
            .update()
    }

    func revert(on database: any Database) async throws {
        try await database.schema("users")
            .deleteField("fashion_interests_json")
            .update()

        try await database.schema("signup_drafts")
            .deleteField("fashion_interests_json")
            .update()
    }
}
