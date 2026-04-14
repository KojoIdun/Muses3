import Fluent // Provides `Model`, property wrappers, and DB mapping used by Fluent
import Vapor // Common Vapor module import for server-side projects (and future DTO conversions)

/// Database model for `sessions`.
/// Each row represents an authenticated device/session record for a user.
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

    /// Internal session row handle.
    /// This value is not a client bearer credential.
    @Field(key: "token")
    var token: String

    /// When this session expires (server-side authority).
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

    /// User-provided device name label (sanitized/truncated server-side).
    @OptionalField(key: "device_name")
    var deviceName: String?

    /// Client platform identifier (for example: ios, android, web).
    @OptionalField(key: "client_platform")
    var clientPlatform: String?

    /// Client app version string.
    @OptionalField(key: "client_version")
    var clientVersion: String?

    /// Hashed remote IP for anomaly correlation without raw IP storage.
    @OptionalField(key: "last_ip_hash")
    var lastIPHash: String?

    /// Hashed user-agent fingerprint for anomaly correlation.
    @OptionalField(key: "last_user_agent_hash")
    var lastUserAgentHash: String?

    /// Creation timestamp.
    @Timestamp(key: "created_at", on: .create)
    var createdAt: Date?

    /// Required empty initializer for Fluent.
    init() {}

    /// Convenience initializer used when issuing a new session row at login.
    init(
        id: UUID? = nil, // Allows tests/seeds to inject an ID; normally nil so Fluent sets it
        userID: UUID, // Required: session must belong to a specific user
        token: String, // Required: generated internal session-handle value
        expiresAt: Date, // Required: server-defined expiry time
        revokedAt: Date? = nil,
        revokedReason: String? = nil,
        lastSeenAt: Date? = nil,
        deviceName: String? = nil,
        clientPlatform: String? = nil,
        clientVersion: String? = nil,
        lastIPHash: String? = nil,
        lastUserAgentHash: String? = nil
    ) {
        self.id = id // Assign provided ID (or nil) for Fluent lifecycle
        self.$user.id = userID // Set parent relation foreign key without needing the full User loaded
        self.token = token // Store internal row handle for uniqueness/audit correlation
        self.expiresAt = expiresAt // Store expiry time so stale sessions can be rejected
        self.revokedAt = revokedAt
        self.revokedReason = revokedReason
        self.lastSeenAt = lastSeenAt
        self.deviceName = deviceName
        self.clientPlatform = clientPlatform
        self.clientVersion = clientVersion
        self.lastIPHash = lastIPHash
        self.lastUserAgentHash = lastUserAgentHash
    }
}

/// Fluent models are mutable classes; under strict concurrency we mark unchecked Sendable.
extension Session: @unchecked Sendable {}
