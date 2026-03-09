import Fluent // Needed because this file defines a Fluent migration for creating the username_reservations table.

// MARK: - CreateUsernameReservation
//
// Migration that creates the username_reservations table used to
// temporarily reserve normalized usernames during signup.
struct CreateUsernameReservation: AsyncMigration { // AsyncMigration keeps this aligned with the rest of the migration stack.

    // MARK: - Prepare

    func prepare(on database: any Database) async throws { // This runs when the migration is applied and creates the reservation table.

        try await database.schema("username_reservations") // Begin creation of the username reservation table.
            .id() // Add UUID primary key column.
            .field("signup_draft_id", .uuid, .required, .references("signup_drafts", "id", onDelete: .cascade)) // Parent draft relationship with cascade delete so expired/cancelled drafts automatically release reservations.
            .field("username_normalized", .string, .required) // Reserved normalized username value.
            .field("expires_at", .datetime, .required) // Hard expiration so abandoned reservations can be cleaned up.
            .field("created_at", .datetime) // Standard Fluent-managed creation timestamp.
            .field("updated_at", .datetime) // Standard Fluent-managed update timestamp.
            .unique(on: "username_normalized") // Only one active reservation row may exist per normalized username at a time.
            .index("username_reservations_draft_id_index", on: "signup_draft_id") // Speeds lookup of reservations by signup draft.
            .index("username_reservations_expires_at_index", on: "expires_at") // Speeds cleanup scans for expired reservations.
            .create() // Execute table creation.
    }

    // MARK: - Revert

    func revert(on database: any Database) async throws { // This runs if the migration is rolled back and removes the reservation table.

        try await database.schema("username_reservations") // Reference the table for deletion.
            .delete() // Drop the table during rollback.
    }
}