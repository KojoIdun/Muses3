import Fluent
import Vapor
import Foundation

// MARK: - ProfileOwnerService
//
// Role in the system
// ------------------
// Assembles the owner-mode profile projection — the full view a user sees of their own
// profile, including private counts and a resolved profile photo URL.
//
// Profile photo URL resolution
// ----------------------------
// Profile photos are stored as S3 object keys on the users table (users.profile_photo_key).
// This service resolves those keys to presigned GET URLs via S3StorageService, then includes
// the URL in the response DTO. The iOS client renders the URL directly in ProfileHeaderView.
//
// If S3StorageService is not configured (dev/test without AWS credentials), or if the user
// has no profile photo, `profilePhotoURL` is nil and the iOS client shows the default avatar.
//
// This design (key on user, resolved at read time) means:
//   • No media table needed for the current feature set.
//   • Changing S3 providers or URL formats requires only updating S3StorageService.
//   • Presigned GET URLs expire after 1 hour (AppConfig.Storage.presignedDownloadTTLSeconds).
//     If the client caches the profile response, it should refresh before the URL expires.
//     In a future version, consider returning the expiry time alongside the URL.

/// Service responsible for fetching and assembling the owner-mode profile projection.
/// Queries the user, profile, and metrics tables; resolves the profile photo to a signed URL;
/// and returns the response DTO suitable for owner-mode viewers (verified JWT match).
struct ProfileOwnerService {

    /// Fetches the owner-mode profile for a given user ID.
    /// The caller is responsible for verifying ownership via JWT claims before calling this.
    ///
    /// - Parameters:
    ///   - userID:    The user whose profile is being fetched.
    ///   - db:        Database connection for user and metrics lookups.
    ///   - storage:   S3StorageService instance from `req.application.s3Storage`. Nil in
    ///                environments without S3 configured — profile photo URL will be nil.
    ///   - logger:    Request-scoped logger for storage telemetry.
    ///   - cachePort: Optional cache backend. When provided, profile is served from cache on
    ///                hit and written to cache after a DB fetch. Cache errors are non-fatal.
    /// - Returns: `ProfileOwnerResponseDTO` with all owner-visible fields.
    static func fetchOwnerProfile(
        userID: UUID,
        db: any Database,
        storage: (any StorageService)?,
        logger: Logger,
        cachePort: (any CachePort)? = nil
    ) async throws -> ProfileOwnerResponseDTO {

        // Check cache first
        let cacheKey = CacheKey.userProfile(userID)
        if let cache = cachePort,
           let cached = try? await cache.get(cacheKey),
           let data = cached.data(using: .utf8),
           let dto = try? JSONDecoder().decode(ProfileOwnerResponseDTO.self, from: data) {
            return dto
        }

        guard let user = try await User.find(userID, on: db) else {
            throw Abort(.notFound, reason: "User not found")
        }

        let metrics = try await ProfileMetrics
            .query(on: db)
            .filter(\.$userID == userID)
            .first()
            ?? ProfileMetrics(userID: userID)

        // Resolve the stored S3 key to a presigned HTTPS URL.
        // Returns nil if the user has no photo or S3 is not configured.
        let profilePhotoURL: String? = try await resolveProfilePhotoURL(
            key: user.profilePhotoKey,
            storage: storage,
            logger: logger
        )

        let userScoreInt = Int(metrics.trustScore)
        let scoreProgress = computeScoreProgress(trustScore: metrics.trustScore)

        let result = ProfileOwnerResponseDTO(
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

        // Cache for next time — errors are non-fatal so a cache outage never breaks profile fetch
        if let cache = cachePort,
           let encoded = try? String(data: JSONEncoder().encode(result), encoding: .utf8) {
            try? await cache.set(cacheKey, value: encoded, ttl: CacheKey.TTL.userProfile)
        }

        return result
    }

    // MARK: - Private helpers

    /// Resolves a profile photo S3 key to a presigned HTTPS GET URL.
    ///
    /// Returns nil when:
    ///   • `key` is nil (user has no profile photo)
    ///   • `storage` is nil (S3 not configured in this environment)
    ///
    /// Errors from S3StorageService are logged and swallowed — a signing failure should not
    /// break the entire profile fetch. The client will fall back to the default avatar.
    private static func resolveProfilePhotoURL(
        key: String?,
        storage: (any StorageService)?,
        logger: Logger
    ) async throws -> String? {
        guard let key, let storage else { return nil }

        do {
            return try await storage.resolveURL(for: key, logger: logger)
        } catch {
            // Log but don't rethrow — a broken photo URL should never fail the profile fetch.
            logger.warning("Failed to resolve profile photo URL", metadata: [
                "key": .string(key),
                "error": .string(error.localizedDescription)
            ])
            return nil
        }
    }

    /// Computes score progress within the current tier (0.0–1.0).
    private static func computeScoreProgress(trustScore: Double) -> Double {
        let tierSize = 1000.0
        let progress = fmod(trustScore, tierSize) / tierSize
        return min(max(progress, 0.0), 1.0)
    }
}
