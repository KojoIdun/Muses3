import Fluent
import Vapor

struct HealthController: RouteCollection {
    func boot(routes: any RoutesBuilder) throws {
        routes.get("health", use: health)
        routes.get("readiness", use: readiness)
    }

    func health(req: Request) async throws -> HTTPStatus {
        .ok
    }

    func readiness(req: Request) async throws -> Response {
        do {
            _ = try await User.query(on: req.db).count()
            let payload = ["status": "ready", "database": "ok"]
            return try await payload.encodeResponse(status: .ok, for: req)
        } catch {
            let payload = ["status": "not_ready", "database": "error"]
            return try await payload.encodeResponse(status: .serviceUnavailable, for: req)
        }
    }
}
