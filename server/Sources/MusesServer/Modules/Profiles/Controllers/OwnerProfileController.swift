import Fluent
import Vapor

/// Controller responsible for owner-mode profile endpoints.
/// All endpoints require authentication via AuthGuardMiddleware.
struct OwnerProfileController: RouteCollection {

    /// Routes to register
    func boot(routes: any RoutesBuilder) throws {
        let group = routes.grouped("profiles")
        group.get(":userID", "owner", use: getOwnerProfile)
    }

    /// GET /profiles/:userID/owner
    /// Returns the owner-mode profile projection for the authenticated user viewing their own profile.
    ///
    /// Requirements:
    /// - JWT must be valid and attached to request
    /// - JWT claims.sub must equal the :userID path parameter
    ///
    /// Response: ProfileOwnerResponseDTO with all owner-visible fields
    private func getOwnerProfile(req: Request) async throws -> ProfileOwnerResponseDTO {
        let correlation = req.correlationContext

        guard let userIDString = req.parameters.get("userID"),
              let userID = UUID(uuidString: userIDString) else {
            await Observability.recordTelemetry(on: req.application, registry: ModuleObservability.profiles, eventName: "profiles.load.failed", severity: .warning, correlation: correlation, metadata: ["reason": "invalid_user_id_parameter"])
            throw Abort(.badRequest, reason: "Invalid userID parameter")
        }

        let jwtClaims = try req.jwtClaims()
        guard let viewerID = UUID(uuidString: jwtClaims.sub) else {
            await Observability.recordTelemetry(on: req.application, registry: ModuleObservability.profiles, eventName: "profiles.load.failed", severity: .warning, correlation: correlation, metadata: ["user_id": userID.uuidString, "reason": "invalid_jwt_sub"])
            throw Abort(.unauthorized, reason: "Invalid JWT sub claim")
        }

        // IDOR Defense: Owner mode only accessible if viewer owns the profile
        guard viewerID == userID else {
            await Observability.recordTelemetry(on: req.application, registry: ModuleObservability.profiles, eventName: "profiles.load.failed", severity: .warning, correlation: correlation, metadata: ["user_id": userID.uuidString, "reason": "idor_blocked"])
            throw Abort(.forbidden, reason: "Cannot access another user's owner profile")
        }

        await Observability.recordTelemetry(on: req.application, registry: ModuleObservability.profiles, eventName: "profiles.load.started", correlation: correlation, metadata: ["user_id": userID.uuidString])

        do {
            // Fetch and return the owner-mode profile.
            // Passes the active StorageService (S3 or local dev) so ProfileOwnerService can
            // resolve the profile photo key to a URL. Nil storage → nil profilePhotoURL.
            let result = try await ProfileOwnerService.fetchOwnerProfile(
                userID: userID,
                db: req.db,
                storage: req.application.storageService,
                logger: req.logger
            )
            await Observability.recordTelemetry(on: req.application, registry: ModuleObservability.profiles, eventName: "profiles.load.completed", correlation: correlation, metadata: ["user_id": userID.uuidString])
            return result
        } catch {
            await Observability.recordTelemetry(on: req.application, registry: ModuleObservability.profiles, eventName: "profiles.load.failed", severity: .error, correlation: correlation, metadata: ["user_id": userID.uuidString, "error": String(reflecting: error)])
            throw error
        }
    }
}

// MARK: - DTO Response

/// Server response for GET /profiles/{userID}/owner.
/// Mirrors the iOS ProfileOwnerResponseDTO structure.
struct ProfileOwnerResponseDTO: Content {

    let userID: String
    let displayName: String
    let username: String
    let accountType: String
    let bio: String?
    let profilePhotoURL: String?
    let userScore: Int
    let scoreProgress: Double
    let followersCount: Int
    let followingCount: Int
    let friendsCount: Int
    let joinedAt: Date

    enum CodingKeys: String, CodingKey {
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
