import Fluent

/// Migration for `verification_codes`.
/// Used for email/phone verification and password reset flows.
struct CreateVerificationCode: Migration {

    func prepare(on database: any Database) -> EventLoopFuture<Void> {

        database.schema("verification_codes")

            .id()

            // Reference user
            .field("user_id", .uuid, .required,
                   .references("users", "id", onDelete: .cascade))

            // Code value
            .field("code", .string, .required)

            // Code type (email / phone / reset)
            .field("type", .string, .required)

            // Expiration
            .field("expires_at", .datetime, .required)

            // Creation timestamp
            .field("created_at", .datetime)

            .create()
    }

    func revert(on database: any Database) -> EventLoopFuture<Void> {
        database.schema("verification_codes").delete()
    }
}