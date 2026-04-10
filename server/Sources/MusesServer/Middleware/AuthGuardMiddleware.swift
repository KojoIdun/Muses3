import Foundation
import Vapor

/// Guards protected routes by requiring an authenticated actor context.
///
/// This middleware assumes upstream auth middleware (session token or JWT)
/// has already populated `request.authenticatedActor` when credentials are valid.
struct AuthGuardMiddleware: AsyncMiddleware {
    private let allowedActorTypes: Set<String>?

    init(allowedActorTypes: [String]? = nil) {
        guard let allowedActorTypes else {
            self.allowedActorTypes = nil
            return
        }

        let normalized = Set(
            allowedActorTypes
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
                .filter { $0.isEmpty == false }
        )
        self.allowedActorTypes = normalized.isEmpty ? nil : normalized
    }

    func respond(to request: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        guard request.authenticatedActor.isAuthenticated else {
            throw Abort(.unauthorized, reason: "Authentication required")
        }
        guard request.authenticatedActor.id != nil else {
            throw Abort(.unauthorized, reason: "Authenticated actor context is invalid")
        }
        let actorType = request.authenticatedActor.type.trimmingCharacters(in: .whitespacesAndNewlines)
        guard actorType.isEmpty == false else {
            throw Abort(.unauthorized, reason: "Authenticated actor context is invalid")
        }
        if let allowedActorTypes {
            guard allowedActorTypes.contains(actorType.lowercased()) else {
                throw Abort(.forbidden, reason: "Actor type not allowed")
            }
        }

        // Keep downstream handlers consistent with normalized actor type.
        if actorType != request.authenticatedActor.type {
            request.authenticatedActor = AuthenticatedActor(
                id: request.authenticatedActor.id,
                type: actorType,
                isAuthenticated: request.authenticatedActor.isAuthenticated
            )
        }

        return try await next.respond(to: request)
    }
}
