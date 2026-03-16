import Fluent // Needed because this file defines a Fluent migration that alters existing auth tables.

// MARK: - AddTermsPrivacyAcceptanceToSignupDraftAndUser
//
// Migration responsible for adding explicit terms+privacy acceptance flags
// to both signup drafts and committed users.
//
// Why this exists:
// - guidelines version/timestamp fields already provide audit metadata,
// - but product requirements now explicitly require a dedicated boolean field
//   named `has_accepted_tc_pp` for deterministic legal-gate handling.
struct AddTermsPrivacyAcceptanceToSignupDraftAndUser: AsyncMigration {

    func prepare(on database: any Database) async throws {

        // Add the explicit legal-acceptance boolean to signup drafts so
        // the draft progression step can gate finalization strictly.
        try await database.schema("signup_drafts")
            .field("has_accepted_tc_pp", .bool, .required, .sql(.default(false)))
            .update()

        // Mirror the same legal-acceptance boolean onto committed users so
        // the acceptance state remains directly queryable after promotion.
        try await database.schema("users")
            .field("has_accepted_tc_pp", .bool, .required, .sql(.default(false)))
            .update()
    }

    func revert(on database: any Database) async throws {

        // Roll back committed-user flag first, then draft flag.
        try await database.schema("users")
            .deleteField("has_accepted_tc_pp")
            .update()

        try await database.schema("signup_drafts")
            .deleteField("has_accepted_tc_pp")
            .update()
    }
}
