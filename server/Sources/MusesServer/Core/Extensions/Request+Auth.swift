import Foundation // Needed for UUID actor identities.
import Vapor // Needed because authenticated actor context is stored on Request.

struct AuthenticatedActor: Content, Sendable {
    let id: UUID
    let type: String
    let isAuthenticated: Bool

    static let anonymous = AuthenticatedActor(
        id: UUID(uuidString: "00000000-0000-0000-0000-000000000000")!,
        type: "anonymous",
        isAuthenticated: false
    )
}

private enum AuthenticatedActorStorageKey: StorageKey {
    typealias Value = AuthenticatedActor
}

extension Request {
    var authenticatedActor: AuthenticatedActor {
        get {
            storage[AuthenticatedActorStorageKey.self] ?? .anonymous
        }
        set {
            storage[AuthenticatedActorStorageKey.self] = newValue
        }
    }

    /// Extracts and validates JWT from the Authorization header.
    /// Throws Abort(.unauthorized) if token is missing, invalid, or expired.
    func jwtClaims() throws -> JWTManager.AccessTokenClaims {
        // Extract Authorization header
        guard let authHeader = headers.first(name: "Authorization") else {
            throw Abort(.unauthorized, reason: "Missing Authorization header")
        }

        // Parse "Bearer <token>" format
        let parts = authHeader.split(separator: " ", maxSplits: 1)
        guard parts.count == 2, parts[0].lowercased() == "bearer" else {
            throw Abort(.unauthorized, reason: "Invalid Authorization header format")
        }

        let token = String(parts[1])

        // Validate and return claims
        do {
            return try JWTManager.validateAccessToken(token)
        } catch {
            let failureKind = JWTManager.classifyValidationFailure(error)
            let errorCode = JWTManager.validationFailureCode(error)
            throw Abort(.unauthorized, reason: "Invalid JWT: \(errorCode) (\(failureKind))")
        }
    }
}
