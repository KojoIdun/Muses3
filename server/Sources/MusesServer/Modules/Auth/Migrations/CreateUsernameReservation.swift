import Fluent // Needed because this file defines a Fluent migration for the username_reservations table.

/// Creates the username_reservations table used to temporarily lock usernames during signup.
struct CreateUsernameReservation: AsyncMigration { // AsyncMigration keeps this aligned with your modern migration setup.

    func prepare(on database: any Database) async throws { // Called when migrations run forward.
        try await database.schema("username_reservations") // Begin table creation.
            .id() // Add UUID primary key column.
            .field("signup_draft_id", .uuid, .required, .references("signup_drafts", "id", onDelete: .cascade)) // Reservation must belong to a draft and should disappear if the draft is deleted.
            .field("username", .string, .required) // Store the accepted user-facing username.
            .field("username_normalized", .string, .required) // Store canonical uniqueness value.
            .field("expires_at", .datetime, .required) // Reservation timeout boundary.
            .field("created_at", .datetime) // Standard Fluent-managed creation time.
            .field("updated_at", .datetime) // Standard Fluent-managed update time.
            .unique(on: "username_normalized") // Only one active row per normalized username should ever exist at a time.
            .unique(on: "signup_draft_id") // A draft should only hold one active username reservation at a time.
            .create() // Execute table creation.
    }

    func revert(on database: any Database) async throws { // Called when migrations roll back.
        try await database.schema("username_reservations") // Reference the table for deletion.
            .delete() // Drop the table.
    }
}