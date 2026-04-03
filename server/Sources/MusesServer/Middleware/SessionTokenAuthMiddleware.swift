import Vapor

struct SessionTokenAuthMiddleware: AsyncMiddleware {
    func respond(to request: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        if let token = request.headers.bearerAuthorization?.token,
           let session = try await Session.query(on: request.db)
            .filter(\.$token == token)
            .filter(\.$expiresAt > Date())
            .filter(\.$revokedAt == nil)
            .first()
        {
            session.lastSeenAt = Date()
            try await session.save(on: request.db)

            request.authenticatedActor = AuthenticatedActor(
                id: session.$user.id,
                type: "user",
                isAuthenticated: true
            )
        }

        return try await next.respond(to: request)
    }
}
