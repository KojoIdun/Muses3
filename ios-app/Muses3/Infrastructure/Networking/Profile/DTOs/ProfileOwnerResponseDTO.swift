//
//  ProfileOwnerResponseDTO.swift
//  Muses3
//
//  Response DTO for the owner-mode profile projection endpoint.
//
//  Lives in Infrastructure/Networking/Profile/DTOs per the project rule
//  that DTOs belong to the networking folder, not inside Feature folders.
//
//  The server assembles this projection by:
//  1. Fetching the user record and resolving encrypted fields.
//  2. Resolving profile_photo_key to a pre-signed HTTPS URL.
//  3. Computing userScore and scoreProgress (tier fraction) server-side.
//  4. Joining follower/following/friend counts from the relationship graph.
//  5. Verifying viewer identity == target via JWT claims.sub → 403 on mismatch.
//

import Foundation

/// Server response for GET /profiles/{userID}/owner.
struct ProfileOwnerResponseDTO: Codable, Sendable {

    /// The profile owner's UUID string.
    let userID: String

    /// Display name shown at the top of the profile header.
    let displayName: String

    /// Username without the @-prefix — the client renders the @ symbol.
    let username: String

    /// Raw account type string matching one of the six canonical `CreatorRole` values:
    /// "brand", "designer", "stylist", "model", "illustrator", "writer".
    /// "no_role" is also valid for users who skipped role selection.
    /// Parsed client-side via `CreatorRole.from(rawAccountType:)` — returns nil for no_role.
    let accountType: String

    /// Optional bio. Nil when the user has not set one.
    let bio: String?

    /// Pre-signed HTTPS URL for the profile photo. Nil when no photo exists.
    /// The server resolves `profile_photo_key` → signed URL before responding.
    let profilePhotoURL: String?

    /// Raw numeric user score. Client abbreviates for display (1200 → "1.2K").
    let userScore: Int

    /// Score progress within the current tier (0.0–1.0).
    /// Computed server-side so tier thresholds remain authoritative.
    let scoreProgress: Double

    /// Follower count.
    let followersCount: Int

    /// Following count.
    let followingCount: Int

    /// Mutual friends count.
    let friendsCount: Int

    /// Account creation date (the "joined" date shown on the profile).
    let joinedAt: Date

    private enum CodingKeys: String, CodingKey {
        case userID          = "user_id"
        case displayName     = "display_name"
        case username
        case accountType     = "account_type"
        case bio
        case profilePhotoURL = "profile_photo_url"
        case userScore       = "user_score"
        case scoreProgress   = "score_progress"
        case followersCount  = "followers_count"
        case followingCount  = "following_count"
        case friendsCount    = "friends_count"
        case joinedAt        = "joined_at"
    }
}
