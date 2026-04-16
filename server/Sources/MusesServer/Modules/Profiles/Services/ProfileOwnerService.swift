import Fluent
import Vapor
import Foundation

/// Service responsible for fetching and assembling the owner-mode profile projection.
/// Queries the user, profile, and metrics tables; resolves the profile photo to a signed URL;
/// and returns the response DTO suitable for owner-mode viewers (verified JWT match).
struct ProfileOwnerService {

    /// Fetches the owner-mode profile for a given user ID.
    /// The caller is responsible for verifying ownership via JWT claims before calling this.
    ///
    /// Returns `ProfileOwnerResponseDTO` with all owner-visible fields including counts and scores.
    static func fetchOwnerProfile(
        userID: UUID,
        db: any Database,
        logger: Logger
    ) async throws -> ProfileOwnerResponseDTO {

        // Fetch the user record by ID
        guard let user = try await User.find(userID, on: db) else {
            throw Abort(.notFound, reason: "User not found")
        }

        // Fetch or create the metrics record for this user
        let metrics = try await ProfileMetrics
            .query(on: db)
            .filter(\.$userID == userID)
            .first()
            ?? ProfileMetrics(userID: userID)

        // Resolve the profile photo key to a signed URL (if present)
        let profilePhotoURL: String? = try await resolveProfilePhotoURL(
            key: user.profilePhotoKey,
            db: db,
            logger: logger
        )

        // Compute user score and progress
        // For now, using trust_score as the base user score (in points)
        let userScoreInt = Int(metrics.trustScore)
        let scoreProgress = computeScoreProgress(trustScore: metrics.trustScore)

        // Assemble the DTO
        return ProfileOwnerResponseDTO(
            userID: user.id?.uuidString ?? UUID().uuidString,
            displayName: user.displayName ?? "Unnamed User",
            username: user.username,
            accountType: user.accountType ?? "no_role",
            bio: user.bio,
            profilePhotoURL: profilePhotoURL,
            userScore: userScoreInt,
            scoreProgress: scoreProgress,
            followersCount: metrics.followerCount,
            followingCount: metrics.followingCount,
            friendsCount: metrics.friendCount,
            joinedAt: user.createdAt ?? Date()
        )
    }

    /// Resolves a profile photo key to a pre-signed HTTPS URL.
    /// For now, returns nil (placeholder). Integration with Storage service happens later.
    private static func resolveProfilePhotoURL(
        key: String?,
        db: any Database,
        logger: Logger
    ) async throws -> String? {
        guard key != nil else {
            return nil
        }
        // TODO: Integrate with Storage.resolveSignedURL(key)
        // For now, placeholder returns nil
        return nil
    }

    /// Computes score progress within the current tier (0.0 - 1.0).
    /// Placeholder: returns linear progress based on trust score / 1000.
    private static func computeScoreProgress(trustScore: Double) -> Double {
        let tierSize = 1000.0
        let progress = fmod(trustScore, tierSize) / tierSize
        return min(max(progress, 0.0), 1.0)
    }
}
