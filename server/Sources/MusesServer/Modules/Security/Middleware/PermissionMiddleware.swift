import Vapor

struct PermissionMiddleware: AsyncMiddleware {
    let requiredPermission: String

    func respond(to request: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        let actor = request.authenticatedActor
        guard actor.isAuthenticated else {
            throw Abort(.unauthorized, reason: "Authentication required")
        }

        let hasPermission = try await RBACService.hasPermission(
            userID: actor.id,
            permissionKey: requiredPermission,
            on: request.db
        )

        guard hasPermission else {
            throw Abort(.forbidden, reason: "Missing permission: \(requiredPermission)")
        }

        return try await next.respond(to: request)
    }
}
