import Foundation
import Vapor

/// Temporary internal actor-injection middleware.
///
/// Security posture:
/// - Disabled by default.
/// - Must never be trusted for public internet traffic.
/// - Requires explicit opt-in env + shared secret header.
struct AuthenticatedActorMiddleware: AsyncMiddleware {
    private let enableInternalActorHeaders: Bool
    private let sharedSecret: String?

    init() {
        self.enableInternalActorHeaders = Environment.get("ENABLE_INTERNAL_ACTOR_HEADERS") == "true"
        self.sharedSecret = Environment.get("INTERNAL_ACTOR_SHARED_SECRET")
    }

    func respond(to request: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        guard enableInternalActorHeaders else {
            return try await next.respond(to: request)
        }

        guard internalSecretMatches(request) else {
            return try await next.respond(to: request)
        }

        let actorID = request.headers.first(name: "x-actor-id").flatMap(UUID.init(uuidString:))
        let actorType = request.headers.first(name: "x-actor-type") ?? (actorID == nil ? nil : "user")

        if let actorID, let actorType {
            request.authenticatedActor = AuthenticatedActor(id: actorID, type: actorType, isAuthenticated: true)
            var correlation = request.correlationContext
            correlation = CorrelationContext(
                requestID: correlation.requestID,
                traceID: correlation.traceID,
                actorID: actorID,
                actorType: actorType,
                source: "internal_actor_header"
            )
            request.correlationContext = correlation
        }

        return try await next.respond(to: request)
    }

    private func internalSecretMatches(_ request: Request) -> Bool {
        guard
            let configured = sharedSecret?.trimmingCharacters(in: .whitespacesAndNewlines),
            configured.isEmpty == false
        else {
            return false
        }

        guard let provided = request.headers.first(name: "x-internal-actor-secret") else {
            return false
        }

        return provided == configured
    }
}
