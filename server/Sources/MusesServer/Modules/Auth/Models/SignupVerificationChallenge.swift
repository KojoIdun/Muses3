import Fluent // Needed because this file defines a Fluent model and uses Fluent property wrappers for persistence mapping.
import Vapor // Needed for general server-side model compatibility and future DTO/service use alongside Fluent.

// MARK: - SignupVerificationChallengeType
//
// This enum constrains the verification channel used by a signup draft.
// We keep it small and explicit because only email and phone are valid
// identifier-verification paths in the current signup system.
enum SignupVerificationChallengeType: String, Codable { // Codable is required so Fluent can persist and hydrate the enum safely.
    case email = "email" // Verification challenge is for the email identifier path.
    case phone = "phone" // Verification challenge is for the phone identifier path.
}

// MARK: - SignupVerificationChallenge
//
// This model represents a time-bound verification challenge that belongs
// to a signup draft, not to a fully created user.
// Important:
// - This keeps incomplete signup verification state out of the final user auth tables.
// - These rows can be deleted safely when a signup draft expires or is cancelled.
final class SignupVerificationChallenge: Model { // final avoids subclassing surprises and Model is required for Fluent ORM mapping.

    // MARK: - Schema

    static let schema = "signup_verification_challenges" // Must exactly match the backing table name created by the migration.

    // MARK: - Primary Key

    @ID(key: .id) // Primary key for this verification challenge row.
    var id: UUID? // Optional until the row is inserted by Fluent.

    // MARK: - Relationships

    @Parent(key: "signup_draft_id") // Links this challenge to the signup draft it belongs to.
    var signupDraft: SignupDraft // Required because every challenge must belong to exactly one signup draft.

    // MARK: - Fields

    @Enum(key: "type") // Stores whether the verification challenge is for email or phone.
    var type: SignupVerificationChallengeType // Required because the server must know which delivery/verification path is being challenged.

    @Field(key: "destination_hash") // Stores a hashed representation of the destination so the raw identifier is not duplicated here.
    var destinationHash: String // Required because challenge verification should be bound to the intended destination without storing raw destination repeatedly.

    @Field(key: "code_hash") // Stores only the hashed verification code, never the plaintext OTP.
    var codeHash: String // Required because OTP values must never be stored in plaintext.

    @Field(key: "attempt_count") // Tracks how many verification attempts were made against this challenge.
    var attemptCount: Int // Required because rate limiting and lockout rules depend on it.

    @Field(key: "max_attempts") // Defines the maximum number of allowed attempts for this challenge.
    var maxAttempts: Int // Required because verification logic needs a hard stop threshold.

    @Field(key: "resend_after") // Earliest timestamp when another code can be resent for this draft/channel.
    var resendAfter: Date // Required because resend cooldown must be enforced consistently server-side.

    @Field(key: "expires_at") // Hard expiration for this challenge.
    var expiresAt: Date // Required because OTP challenges must expire and be cleaned up.

    @OptionalField(key: "verified_at") // Timestamp set when this challenge is successfully completed.
    var verifiedAt: Date? // Nil means the challenge has not been successfully verified yet.

    @Timestamp(key: "created_at", on: .create) // Fluent-managed creation timestamp.
    var createdAt: Date? // Optional until creation occurs.

    @Timestamp(key: "updated_at", on: .update) // Fluent-managed update timestamp.
    var updatedAt: Date? // Optional until the row is updated.

    // MARK: - Init

    init() { // Fluent requires an empty initializer for model decoding.
    } // Intentionally empty because Fluent hydrates the fields after initialization.

    init(
        id: UUID? = nil, // Optional so tests or seeds can inject a stable ID while normal inserts can leave it nil.
        signupDraftID: UUID, // Required because a challenge must always belong to a specific signup draft.
        type: SignupVerificationChallengeType, // Required because challenge semantics depend on whether it is email or phone verification.
        destinationHash: String, // Required because verification should be bound to the intended destination without duplicating raw sensitive destination values.
        codeHash: String, // Required because the OTP must be stored only as a hash.
        attemptCount: Int = 0, // Safe default because a new challenge begins with zero attempts consumed.
        maxAttempts: Int = 5, // Sensible default because OTP flows should have a bounded number of tries.
        resendAfter: Date, // Required because resend throttling needs an explicit next-allowed time.
        expiresAt: Date, // Required because OTP challenges must expire.
        verifiedAt: Date? = nil // Optional because a new challenge begins unverified.
    ) {
        self.id = id // Store the optional primary key for new or seeded model instances.
        self.$signupDraft.id = signupDraftID // Bind this challenge to its parent signup draft row.
        self.type = type // Store the channel type so verification logic can enforce email-vs-phone behavior correctly.
        self.destinationHash = destinationHash // Store the hashed destination binding for safe verification context.
        self.codeHash = codeHash // Store only the hashed code, never plaintext OTP.
        self.attemptCount = attemptCount // Store consumed attempts so rate limiting and lockout rules can be enforced.
        self.maxAttempts = maxAttempts // Store the maximum attempts allowed for this challenge.
        self.resendAfter = resendAfter // Store when resend is next permitted.
        self.expiresAt = expiresAt // Store hard expiration for cleanup and validity checks.
        self.verifiedAt = verifiedAt // Store successful verification timestamp if the challenge has already been completed.
    }
}

// MARK: - Concurrency Compatibility

extension SignupVerificationChallenge: @unchecked Sendable { // Fluent models are mutable reference types, so unchecked Sendable is the practical standard pattern here.
}