import Fluent // Needed because this file defines a Fluent migration for creating the signup_verification_challenges table.

// MARK: - CreateSignupVerificationChallenge
//
// Migration that creates the draft-bound verification challenge table used
// by the signup draft system for immediate email/phone code verification.
struct CreateSignupVerificationChallenge: AsyncMigration { // AsyncMigration keeps this aligned with the rest of the modern migration stack.

    // MARK: - Prepare

    func prepare(on database: any Database) async throws { // This runs when the migration is applied and creates the enum type plus table schema.

        try await database.enum("signup_verification_challenge_type") // Create the database enum that constrains verification channel values.
            .case("email") // Email-based signup verification challenge.
            .case("phone") // Phone-based signup verification challenge.
            .create() // Persist the enum before referencing it from the table schema.

        try await database.schema("signup_verification_challenges") // Begin creation of the signup verification challenge table.
            .id() // Add UUID primary key column.
            .field("signup_draft_id", .uuid, .required, .references("signup_drafts", "id", onDelete: .cascade)) // Parent draft relationship with cascade delete so expired/cancelled drafts clean up their challenges automatically.
            .field("type", .string, .required) // Stores whether this challenge belongs to email or phone verification.
            .field("destination_hash", .string, .required) // Stores hashed destination binding instead of raw destination duplication.
            .field("code_hash", .string, .required) // Stores only the OTP hash.
            .field("attempt_count", .int, .required, .sql(.default(0))) // Starts at zero attempts and increments on each verification try.
            .field("max_attempts", .int, .required, .sql(.default(5))) // Hard cap on attempts for abuse prevention and UX consistency.
            .field("resend_after", .datetime, .required) // Next timestamp when another resend is allowed.
            .field("expires_at", .datetime, .required) // Hard expiration timestamp for the challenge.
            .field("verified_at", .datetime) // Nil until the challenge is successfully completed.
            .field("created_at", .datetime) // Standard Fluent-managed creation timestamp.
            .field("updated_at", .datetime) // Standard Fluent-managed update timestamp.
            .index("signup_verification_challenges_draft_id_index", on: "signup_draft_id") // Speeds lookup of challenges by draft.
            .index("signup_verification_challenges_expires_at_index", on: "expires_at") // Speeds cleanup scans for expired challenges.
            .index("signup_verification_challenges_type_index", on: "type") // Helps channel-specific verification queries.
            .create() // Execute creation of the table.
    }

    // MARK: - Revert

    func revert(on database: any Database) async throws { // This runs if the migration is rolled back and removes the table plus enum type.

        try await database.schema("signup_verification_challenges") // Reference the table for deletion.
            .delete() // Drop the table during rollback.

        try await database.enum("signup_verification_challenge_type") // Reference the enum type for deletion.
            .delete() // Drop the enum type during rollback.
    }
}