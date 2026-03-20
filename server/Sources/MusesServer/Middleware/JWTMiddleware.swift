import Foundation
import Vapor

struct AuthenticatedActorMiddleware: AsyncMiddleware {
    func respond(to request: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        let actorID = request.headers.first(name: "x-actor-id").flatMap(UUID.init(uuidString:))
        let actorType = request.headers.first(name: "x-actor-type") ?? (actorID == nil ? nil : "user")
        if let actorID, let actorType {
            request.authenticatedActor = AuthenticatedActor(id: actorID, type: actorType, isAuthenticated: true)
            var correlation = request.correlationContext
            correlation = CorrelationContext(requestID: correlation.requestID, traceID: correlation.traceID, actorID: actorID, actorType: actorType, source: correlation.source)
            request.correlationContext = correlation
        }
        return try await next.respond(to: request)
    }
}
