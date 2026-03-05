import Fluent // Provides migration/model primitives and Fluent property wrappers
import Vapor // Used in Vapor server targets; keeps module imports consistent

/// Database model for `verification_codes`.
/// Used for phone/email verification and password reset workflows.
final class VerificationCode: Model {

    /// The database table name.
    static let schema = "verification_codes"

    /// Primary key UUID for the verification row.
    @ID(key: .id)
    var id: UUID?

    /// The owning user for this verification code.
    /// Maps to `verification_codes.user_id` referencing `users.id`.
    @Parent(key: "user_id")
    var user: User

    /// The short code (usually 6 digits).
    @Field(key: "code")
    var code: String

    /// The type of verification:
    /// e.g. "phone", "email", "password_reset".
    @Field(key: "type")
    var type: String

    /// When this code expires.
    @Field(key: "expires_at")
    var expiresAt: Date

    /// Creation timestamp.
    @Timestamp(key: "created_at", on: .create)
    var createdAt: Date?

    /// Required empty initializer for Fluent.
    init() {}

    /// Convenience initializer used when generating a new OTP / verification code.
    init(
        id: UUID? = nil, // Allows tests/seeds to inject an ID; normally nil so Fluent sets it
        userID: UUID, // Required: code must belong to a user
        code: String, // Required: generated verification code
        type: String, // Required: what the code is for (phone/email/reset)
        expiresAt: Date // Required: expiration to prevent reuse
    ) {
        self.id = id // Assign provided ID (or nil) for Fluent lifecycle
        self.$user.id = userID // Set parent relation foreign key without loading the whole User
        self.code = code // Store code value
        self.type = type // Store code type
        self.expiresAt = expiresAt // Store expiration time
    }
}

/// Fluent models are mutable classes; under strict concurrency we mark unchecked Sendable.
extension VerificationCode: @unchecked Sendable {}