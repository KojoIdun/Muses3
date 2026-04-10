import Fluent
import Vapor

/// Tracks refresh-token lineage and lifecycle for reuse detection.
///
/// This model is additive and does not alter existing session behavior
/// until read/write integration is enabled in SessionSecurityService.
final class RefreshTokenFamily: Model {
    static let schema = "refresh_token_families"

    @ID(key: .id)
    var id: UUID?

    /// Owning account for this refresh-token record.
    @Parent(key: "user_id")
    var user: User

    /// Stable family identifier. Tokens that belong to the same lineage
    /// share this UUID and rotate by writing additional family rows.
    @Field(key: "family_id")
    var familyID: UUID

    /// Hashed refresh token value (never plaintext).
    @Field(key: "token_hash")
    var tokenHash: String

    /// Fast lookup hash derived from plaintext refresh token.
    /// Used to narrow candidate rows before bcrypt verification.
    @OptionalField(key: "token_lookup_hash")
    var tokenLookupHash: String?

    /// Server-authoritative issue timestamp.
    @Field(key: "issued_at")
    var issuedAt: Date

    /// Server-authoritative expiration timestamp.
    @Field(key: "expires_at")
    var expiresAt: Date

    /// Set when token is revoked (rotation, logout, security action).
    @OptionalField(key: "revoked_at")
    var revokedAt: Date?

    /// Optional family identifier that replaced this record.
    /// This allows graph-style lineage traversal for incident analysis.
    @OptionalField(key: "replaced_by_family_id")
    var replacedByFamilyID: UUID?

    /// Set when the server detects refresh-token reuse.
    @OptionalField(key: "reuse_detected_at")
    var reuseDetectedAt: Date?

    @Timestamp(key: "created_at", on: .create)
    var createdAt: Date?

    init() {}

    init(
        id: UUID? = nil,
        userID: UUID,
        familyID: UUID = UUID(),
        tokenHash: String,
        tokenLookupHash: String? = nil,
        issuedAt: Date = Date(),
        expiresAt: Date,
        revokedAt: Date? = nil,
        replacedByFamilyID: UUID? = nil,
        reuseDetectedAt: Date? = nil
    ) {
        self.id = id
        self.$user.id = userID
        self.familyID = familyID
        self.tokenHash = tokenHash
        self.tokenLookupHash = tokenLookupHash
        self.issuedAt = issuedAt
        self.expiresAt = expiresAt
        self.revokedAt = revokedAt
        self.replacedByFamilyID = replacedByFamilyID
        self.reuseDetectedAt = reuseDetectedAt
    }
}

extension RefreshTokenFamily: @unchecked Sendable {}
