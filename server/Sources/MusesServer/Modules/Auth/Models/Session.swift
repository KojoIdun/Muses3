import Fluent // Provides `Model`, property wrappers, and DB mapping used by Fluent
import Vapor // Common Vapor module import for server-side projects (and future DTO conversions)

/// Database model for `sessions`.
/// Each row represents an issued login token for a user.
final class Session: Model {

    /// The database table name.
    static let schema = "sessions"

    /// Primary key UUID for the session row.
    @ID(key: .id)
    var id: UUID?

    /// The owning user for this session.
    /// This maps to `sessions.user_id` and references `users.id`.
    @Parent(key: "user_id")
    var user: User

    /// The raw token string returned to the client.
    /// This must be unique so we can look up sessions by token.
    @Field(key: "token")
    var token: String

    /// When this token expires (server-side authority).
    @Field(key: "expires_at")
    var expiresAt: Date

    /// When the session was revoked by server policy/action.
    @OptionalField(key: "revoked_at")
    var revokedAt: Date?

    /// Reason for revocation, if any.
    @OptionalField(key: "revoked_reason")
    var revokedReason: String?

    /// Last activity timestamp for this session.
    @OptionalField(key: "last_seen_at")
    var lastSeenAt: Date?

    /// Creation timestamp.
    @Timestamp(key: "created_at", on: .create)
    var createdAt: Date?

    /// Required empty initializer for Fluent.
    init() {}

    /// Convenience initializer used when issuing a new session token at login.
    init(
        id: UUID? = nil, // Allows tests/seeds to inject an ID; normally nil so Fluent sets it
        userID: UUID, // Required: session must belong to a specific user
        token: String, // Required: generated token we return to the app
        expiresAt: Date, // Required: server-defined expiry time
        revokedAt: Date? = nil,
        revokedReason: String? = nil,
        lastSeenAt: Date? = nil
    ) {
        self.id = id // Assign provided ID (or nil) for Fluent lifecycle
        self.$user.id = userID // Set parent relation foreign key without needing the full User loaded
        self.token = token // Store the issued token
        self.expiresAt = expiresAt // Store expiry time so old tokens can be rejected
        self.revokedAt = revokedAt
        self.revokedReason = revokedReason
        self.lastSeenAt = lastSeenAt
    }
}

/// Fluent models are mutable classes; under strict concurrency we mark unchecked Sendable.
extension Session: @unchecked Sendable {}