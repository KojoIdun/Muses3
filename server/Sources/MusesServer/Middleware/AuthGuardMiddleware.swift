import Vapor

/// Guards protected routes by requiring an authenticated actor context.
///
/// This middleware assumes upstream auth middleware (session token or JWT)
/// has already populated `request.authenticatedActor` when credentials are valid.
struct AuthGuardMiddleware: AsyncMiddleware {
    func respond(to request: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        guard request.authenticatedActor.isAuthenticated else {
            throw Abort(.unauthorized, reason: "Authentication required")
        }

        return try await next.respond(to: request)
    }
}
