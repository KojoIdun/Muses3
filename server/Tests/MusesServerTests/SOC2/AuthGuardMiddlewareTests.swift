import Foundation
import XCTVapor
@testable import MusesServer

final class AuthGuardMiddlewareTests: XCTestCase {
    private struct InjectAuthenticatedActorMiddleware: AsyncMiddleware {
        let actor: AuthenticatedActor

        func respond(to request: Request, chainingTo next: any AsyncResponder) async throws -> Response {
            request.authenticatedActor = actor
            return try await next.respond(to: request)
        }
    }

    func testGuardRejectsAnonymousRequest() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        let protected = app.grouped(AuthGuardMiddleware())
        protected.get("secure") { _ in "ok" }

        try await app.testing().test(.GET, "secure") { response async in
            XCTAssertEqual(response.status, .unauthorized)
        }
    }

    func testGuardAllowsAuthenticatedActor() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        let actor = AuthenticatedActor(
            id: UUID(uuidString: "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa")!,
            type: "user",
            isAuthenticated: true
        )

        let protected = app.grouped(
            InjectAuthenticatedActorMiddleware(actor: actor),
            AuthGuardMiddleware()
        )
        protected.get("secure") { _ in "ok" }

        try await app.testing().test(.GET, "secure") { response async in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.body.string, "ok")
        }
    }
}
