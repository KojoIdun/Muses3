import Fluent // Needed because this file defines a Fluent migration for creating the signup_drafts table.

// MARK: - CreateSignupDraft
//
// Migration that creates the signup_drafts table used by the multi-step signup draft system.
struct CreateSignupDraft: AsyncMigration { // AsyncMigration is used so schema changes integrate cleanly with the rest of Vapor's migration system.

    // MARK: Prepare

    func prepare(on database: any Database) async throws { // This function runs when the migration is applied and creates the required table plus enum types.

        try await database.enum("signup_draft_status") // Define database enum type for draft lifecycle status so status values stay constrained and queryable.
            .case("in_progress") // New draft exists and is actively incomplete.
            .case("awaiting_identifier_verification") // Identifier was entered and code verification is pending.
            .case("identifier_verified") // Email or phone verification succeeded for the draft.
            .case("completed") // Draft has already been promoted into a real user.
            .case("expired") // Draft timed out and is no longer valid.
            .case("cancelled") // Draft was explicitly cancelled.
            .create() // Persist the enum type before it is referenced by the table schema.

        try await database.enum("signup_method") // Define database enum type for email-vs-phone signup method.
            .case("email") // Email-based signup path.
            .case("phone") // Phone-based signup path.
            .create() // Persist the enum type before it is referenced by the table schema.

        try await database.schema("signup_drafts") // Begin creation of the signup_drafts table.
            .id() // Add UUID primary key column named id.
            .field("draft_token", .string, .required) // Opaque resumable draft token used by the client/server to resume signup safely.
            .field("status", .string, .required) // Draft lifecycle status stored as constrained enum-backed string.
            .field("signup_method", .string) // Optional chosen method because birthday may happen before email/phone selection.
            .field("email", .string) // Optional email path identifier.
            .field("phone", .string) // Optional phone path identifier.
            .field("email_verified", .bool, .required, .sql(.default(false))) // Draft-level email verification flag defaults to false.
            .field("phone_verified", .bool, .required, .sql(.default(false))) // Draft-level phone verification flag defaults to false.
            .field("birthday", .date) // Optional birthday column for age gating.
            .field("username", .string) // Optional raw username column for later signup steps.
            .field("username_normalized", .string) // Optional normalized username used for availability and reservation logic.
            .field("password_hash", .string) // Optional password hash because password is collected later and must never be plaintext.
            .field("display_name", .string) // Optional display name collected later in signup.
            .field("location_permission_granted", .bool, .required, .sql(.default(false))) // Optional-location opt-in flag defaults to false.
            .field("location_country_code", .string) // Optional country code field when location is allowed.
            .field("location_region_code", .string) // Optional region code field when location is allowed.
            .field("location_city", .string) // Optional city field when location is allowed.
            .field("selected_role", .string) // Optional serialized roles payload until promotion to real user.
            .field("guidelines_version_accepted", .string) // Optional accepted guidelines version string.
            .field("guidelines_accepted_at", .datetime) // Optional timestamp for guidelines acceptance.
            .field("profile_photo_upload_key", .string) // Optional temporary upload key for post-guidelines profile photo step.
            .field("current_step", .string, .required) // Required resume pointer for the multi-screen signup flow.
            .field("last_interacted_at", .datetime, .required) // Required activity timestamp for cleanup and resume logic.
            .field("expires_at", .datetime, .required) // Required hard-expiration timestamp for dropped-signup deletion.
            .field("created_at", .datetime) // Standard created-at timestamp managed by Fluent.
            .field("updated_at", .datetime) // Standard updated-at timestamp managed by Fluent.
            .unique(on: "draft_token") // Draft token must be unique so resume/update calls cannot collide.
            .index("signup_drafts_status_index", on: "status") // Index status for cleanup and reporting queries.
            .index("signup_drafts_expires_at_index", on: "expires_at") // Index expiration for cleanup job efficiency.
            .index("signup_drafts_username_normalized_index", on: "username_normalized") // Index normalized username for fast availability lookups.
            .create() // Execute table creation.
    }

    // MARK: Revert

    func revert(on database: any Database) async throws { // This function runs when the migration is rolled back and removes the table plus enum types.

        try await database.schema("signup_drafts") // Reference the signup_drafts table for deletion.
            .delete() // Remove the table during rollback.

        try await database.enum("signup_method") // Reference the signup_method enum type.
            .delete() // Remove the enum type during rollback.

        try await database.enum("signup_draft_status") // Reference the signup_draft_status enum type.
            .delete() // Remove the enum type during rollback.
    }
}