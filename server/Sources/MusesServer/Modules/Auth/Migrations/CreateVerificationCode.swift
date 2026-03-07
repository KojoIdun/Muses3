import Fluent

/// Migration for `verification_codes`.
///
/// This table stores temporary verification challenges used for:
/// - email verification
/// - phone verification
/// - password reset flows
///
/// SECURITY DESIGN:
/// - verification codes are stored as hashes
/// - attempt tracking prevents brute-force guessing
/// - cooldown prevents resend abuse
struct CreateVerificationCode: Migration {

    func prepare(on database: any Database) -> EventLoopFuture<Void> {

        database.schema("verification_codes")

            // Primary key
            .id()

            // Foreign key to user
            .field(
                "user_id",
                .uuid,
                .required,
                .references("users", "id", onDelete: .cascade)
            )

            // Hashed verification code (never store raw code)
            .field("code_hash", .string, .required)

            // Verification type (email / phone / password_reset)
            .field("type", .string, .required)

            // Expiration timestamp
            .field("expires_at", .datetime, .required)

            // Number of attempts made
            .field("attempt_count", .int, .required, .sql(.default(0)))

            // Cooldown before another code may be requested
            .field("resend_after", .datetime, .required)

            // Whether the code has already been used
            .field("verified", .bool, .required, .sql(.default(false)))

            // Creation timestamp
            .field("created_at", .datetime)

            .create()
    }

    func revert(on database: any Database) -> EventLoopFuture<Void> {
        database.schema("verification_codes").delete()
    }
}
