import Fluent
import Vapor

struct HealthController: RouteCollection {
    func boot(routes: any RoutesBuilder) throws {
        routes.get("health", use: health)
        routes.get("readiness", use: readiness)
    }

    func health(req: Request) async throws -> Response {
        let payload = ["status": "ok"]
        return try await payload.encodeResponse(status: .ok, for: req)
    }

    func readiness(req: Request) async throws -> Response {
        do {
            let userCount = try await User.query(on: req.db).count()
            let roleCount = try await Role.query(on: req.db).count()
            let permissionCount = try await Permission.query(on: req.db).count()

            let payload: [String: String] = [
                "status": "ready",
                "database": "ok",
                "users_count": String(userCount),
                "roles_count": String(roleCount),
                "permissions_count": String(permissionCount)
            ]
            return try await payload.encodeResponse(status: .ok, for: req)
        } catch {
            let payload: [String: String] = [
                "status": "not_ready",
                "database": "error",
                "error": String(describing: error)
            ]
            return try await payload.encodeResponse(status: .serviceUnavailable, for: req)
        }
    }
}
