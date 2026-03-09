import Fluent // Needed because this file defines a Fluent migration that alters the existing users table.

// MARK: - AddSignupFieldsToUser
//
// Migration responsible for extending the existing users table
// with the committed signup/onboarding fields required by the
// multi-step signup draft system.
struct AddSignupFieldsToUser: AsyncMigration { // AsyncMigration keeps this aligned with the newer async migration style already being used.

    // MARK: - Prepare

    func prepare(on database: any Database) async throws { // This runs when the migration is applied and adds the new columns.

        try await database.schema("users") // Target the existing authoritative users table created by CreateUser.
            .field("birthday", .date) // Stores the user's birthday once signup is completed and promoted into a real user.
            .field("display_name", .string) // Stores the user-facing display name collected during signup.
            .field("account_type", .string) // Stores the single committed account role/type selected during signup.
            .field("location_permission_granted", .bool, .required, .sql(.default(false))) // Tracks whether the user explicitly allowed location usage.
            .field("location_country_code", .string) // Optional country code stored only if location is allowed/provided.
            .field("location_region_code", .string) // Optional region/state/province code stored only if location is allowed/provided.
            .field("location_city", .string) // Optional city stored only if location is allowed/provided.
            .field("guidelines_version_accepted", .string) // Stores the version of the guidelines/terms the user accepted.
            .field("guidelines_accepted_at", .datetime) // Stores the timestamp when the user accepted the guidelines/terms.
            .field("profile_photo_key", .string) // Optional storage key/path for the user's selected profile photo.
            .update() // Apply the schema alteration to the existing users table.
    }

    // MARK: - Revert

    func revert(on database: any Database) async throws { // This runs if the migration is rolled back and removes the added columns.

        try await database.schema("users") // Target the users table again for rollback.
            .deleteField("profile_photo_key") // Remove optional profile photo storage field added by this migration.
            .deleteField("guidelines_accepted_at") // Remove guidelines acceptance timestamp field.
            .deleteField("guidelines_version_accepted") // Remove accepted guidelines version field.
            .deleteField("location_city") // Remove optional city field.
            .deleteField("location_region_code") // Remove optional region/state field.
            .deleteField("location_country_code") // Remove optional country field.
            .deleteField("location_permission_granted") // Remove location permission flag.
            .deleteField("account_type") // Remove committed account type field.
            .deleteField("display_name") // Remove display name field.
            .deleteField("birthday") // Remove birthday field.
            .update() // Apply the rollback to the users table.
    }
}