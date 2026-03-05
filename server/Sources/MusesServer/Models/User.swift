import Fluent // Needed because `Model`, `@ID`, `@Field`, and Fluent's database mapping live in this module
import Vapor // Needed because Vapor types are commonly used alongside Fluent (and future DTO conversions may use Vapor `Content`)

// MARK: - User (Database Model)
//
// This is a Fluent database model ONLY.
// We intentionally do NOT conform to `Content` to avoid exposing DB models directly over the network.
// We also avoid accidental leaking of `passwordHash` in API responses.
final class User: Model { // `final` avoids subclassing (safer) and can improve performance; `Model` is required for Fluent

    // MARK: Schema

    static let schema = "users" // Tells Fluent this model maps to the `users` table; must match your Postgres table name exactly

    // MARK: Columns

    @ID(key: .id) // Fluent-managed primary key; this maps to the `id` UUID column and is assigned/loaded by Fluent
    var id: UUID? // Optional because a new model may not have an ID until inserted; Fluent fills this when saved

    @Field(key: "username") // Required database column used as the primary public identifier
    var username: String // Stored username string; required to log in and unique in DB

    @OptionalField(key: "email") // Optional database column because users may sign up with phone only
    var email: String? // Email can be nil; later used for email login + verification

    @OptionalField(key: "phone") // Optional database column because users may sign up with email only
    var phone: String? // Phone can be nil; later used for SMS login + verification

    @Field(key: "password_hash") // Required database column that stores a bcrypt hash (never store plaintext)
    var passwordHash: String // This must contain the bcrypt hash; login verifies against this value

    @Field(key: "phone_verified") // Required boolean column that tracks whether SMS OTP completed
    var phoneVerified: Bool // False by default; becomes true once phone verification succeeds

    @Field(key: "email_verified") // Required boolean column that tracks whether email OTP completed
    var emailVerified: Bool // False by default; becomes true once email verification succeeds

    @Timestamp(key: "created_at", on: .create) // Fluent sets this when the row is created; matches your `created_at` column
    var createdAt: Date? // Optional because it doesn’t exist until the row is created

    // MARK: Init

    init() { // Fluent requires an empty initializer so it can instantiate models when decoding DB rows
    } // Intentionally empty; Fluent populates fields after initialization

    init( // Convenience initializer used when you create users in code (ex: registration endpoint)
        id: UUID? = nil, // Allows injecting an ID for tests or seeding; normally nil so DB/Fluent assigns it
        username: String, // Required because DB requires it and login depends on it
        email: String? = nil, // Optional because not all users provide email at creation
        phone: String? = nil, // Optional because not all users provide phone at creation
        passwordHash: String // Required because DB requires it; must be bcrypt hash before insert
    ) { // Begin initializer body
        self.id = id // Store provided ID (or nil) so Fluent knows whether this is new vs existing
        self.username = username // Store username; will be used for queries and uniqueness checks
        self.email = email // Store email if provided; otherwise nil is fine
        self.phone = phone // Store phone if provided; otherwise nil is fine
        self.passwordHash = passwordHash // Store bcrypt hash; later verified during login
        self.phoneVerified = false // Safe default aligned with DB defaults; required because column is non-null
        self.emailVerified = false // Safe default aligned with DB defaults; required because column is non-null
    } // End initializer
} // End User model class

// MARK: - Concurrency Compatibility (Swift Strict Concurrency)
//
// Under strict concurrency (Swift 6), the compiler wants `Sendable` guarantees.
// Fluent models are classes with mutable state by design (ORM needs mutation), so we mark them as unchecked.
// This is the standard approach used in Vapor apps to silence false-positive concurrency diagnostics.
extension User: @unchecked Sendable { // We assert we will not share this mutable object across concurrency domains unsafely
} // End unchecked Sendable conformance