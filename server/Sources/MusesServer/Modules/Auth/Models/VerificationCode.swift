import Fluent // Provides migration/model primitives and Fluent property wrappers
import Vapor // Used in Vapor server targets; keeps module imports consistent

/// Database model for `verification_codes`.
///
/// Used for:
/// - email verification
/// - phone verification
/// - password reset
///
/// SECURITY NOTES:
/// - The raw verification code is NEVER stored in plaintext.
/// - Only a hashed version is stored.
/// - Attempt counts are tracked to prevent brute force attacks.
/// - Cooldowns prevent spam verification requests.
final class VerificationCode: Model {

    /// Database table name.
    static let schema = "verification_codes"

    // MARK: Primary Key

    /// Unique identifier for the verification record.
    @ID(key: .id)
    var id: UUID?

    // MARK: Relationships

    /// Parent user that owns this verification challenge.
    ///
    /// Foreign key: verification_codes.user_id → users.id
    @Parent(key: "user_id")
    var user: User

    // MARK: Code Storage

    /// Hashed verification code.
    ///
    /// IMPORTANT:
    /// Raw codes should NEVER be stored in the database.
    /// The raw code is only sent to the user via email/SMS.
    ///
    /// Verification compares hash(rawCode) == codeHash.
    @Field(key: "code_hash")
    var codeHash: String

    // MARK: Verification Type

    /// What this verification is used for.
    ///
    /// Example values:
    /// - "email"
    /// - "phone"
    /// - "password_reset"
    ///
    /// Using string instead of enum keeps migrations simpler early in development.
    @Field(key: "type")
    var type: String

    // MARK: Expiration

    /// When the verification code expires.
    ///
    /// Expired codes must always be rejected.
    @Field(key: "expires_at")
    var expiresAt: Date

    // MARK: Attempt Tracking

    /// Number of attempts made to verify the code.
    ///
    /// Protects against brute-force guessing.
    ///
    /// Typical limit: 5 attempts.
    @Field(key: "attempt_count")
    var attemptCount: Int

    // MARK: Resend Cooldown

    /// Time before another code can be requested.
    ///
    /// Prevents spam verification requests.
    ///
    /// Example: resend allowed every 30 seconds.
    @Field(key: "resend_after")
    var resendAfter: Date

    // MARK: Status

    /// Whether the code has already been successfully used.
    ///
    /// Prevents replay attacks.
    @Field(key: "verified")
    var verified: Bool

    // MARK: Timestamp

    /// Timestamp automatically set when the row is created.
    @Timestamp(key: "created_at", on: .create)
    var createdAt: Date?

    // MARK: Initializers

    /// Required empty initializer for Fluent.
    init() {}

    /// Convenience initializer used when generating a new verification code.
    init(
        id: UUID? = nil,
        userID: UUID,
        codeHash: String,
        type: String,
        expiresAt: Date,
        resendAfter: Date
    ) {
        self.id = id
        self.$user.id = userID
        self.codeHash = codeHash
        self.type = type
        self.expiresAt = expiresAt

        /// New codes start with zero attempts.
        self.attemptCount = 0

        /// Resend cooldown set when created.
        self.resendAfter = resendAfter

        /// Code starts unused.
        self.verified = false
    }
}

/// Fluent models are mutable classes; mark unchecked Sendable
/// because Fluent handles synchronization internally.
extension VerificationCode: @unchecked Sendable {}