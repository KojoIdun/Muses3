import Fluent

/// Migration for the `sessions` table.
/// Stores authentication tokens issued at login.
struct CreateSession: Migration {

    func prepare(on database:any Database) -> EventLoopFuture<Void> {

        database.schema("sessions")

            .id()

            // Reference to user
            .field("user_id", .uuid, .required,
                   .references("users", "id", onDelete: .cascade))

            // Token string
            .field("token", .string, .required)

            // Expiration timestamp
            .field("expires_at", .datetime, .required)

            // Creation timestamp
            .field("created_at", .datetime)

            .unique(on: "token")

            .create()
    }

    func revert(on database: any Database) -> EventLoopFuture<Void> {
        database.schema("sessions").delete()
    }
}