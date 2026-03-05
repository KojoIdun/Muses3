import Fluent

/// Migration responsible for creating the `users` table.
/// This defines the authoritative schema used by the backend.
struct CreateUser: Migration {

    func prepare(on database: any Database) -> EventLoopFuture<Void> {

        database.schema("users")

            // Primary key UUID
            .id()

            // Unique username
            .field("username", .string, .required)

            // Optional email
            .field("email", .string)

            // Optional phone
            .field("phone", .string)

            // bcrypt password hash
            .field("password_hash", .string, .required)

            // Verification flags
            .field("phone_verified", .bool, .required, .sql(.default(false)))
            .field("email_verified", .bool, .required, .sql(.default(false)))

            // Timestamp
            .field("created_at", .datetime)

            // Username uniqueness
            .unique(on: "username")

            .create()
    }

    func revert(on database: any Database) -> EventLoopFuture<Void> {
        database.schema("users").delete()
    }
}