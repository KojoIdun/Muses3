import Vapor

struct PermissionMiddleware: AsyncMiddleware {
    enum EnforcementMode: String {
        case enforce
        case audit

        static func current() -> EnforcementMode {
            let raw = Environment.get("RBAC_ENFORCEMENT_MODE")?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            return EnforcementMode(rawValue: raw ?? "enforce") ?? .enforce
        }
    }

    let requiredPermission: String

    func respond(to request: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        let mode = EnforcementMode.current()
        let actor = request.authenticatedActor

        if actor.isAuthenticated == false {
            if mode == .audit {
                request.logger.warning("rbac.audit.unauthenticated_allowed", metadata: ["permission": .string(requiredPermission), "path": .string(request.url.path)])
                return try await next.respond(to: request)
            }
            throw Abort(.unauthorized, reason: "Authentication required")
        }

        do {
            let hasPermission = try await RBACService.hasPermission(
                userID: actor.id,
                permissionKey: requiredPermission,
                on: request.db
            )

            if hasPermission {
                return try await next.respond(to: request)
            }

            if mode == .audit {
                request.logger.warning("rbac.audit.missing_permission_allowed", metadata: ["permission": .string(requiredPermission), "actor_id": .string(actor.id.uuidString), "path": .string(request.url.path)])
                return try await next.respond(to: request)
            }

            throw Abort(.forbidden, reason: "Missing permission: \(requiredPermission)")
        } catch {
            if mode == .audit {
                request.logger.warning("rbac.audit.lookup_failed_allowed", metadata: ["permission": .string(requiredPermission), "actor_id": .string(actor.id.uuidString), "path": .string(request.url.path), "error": .string(String(describing: error))])
                return try await next.respond(to: request)
            }
            throw error
        }
    }
}
