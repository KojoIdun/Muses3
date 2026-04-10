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

    private func makeAppWithProtectedRoute(
        middlewares: [any AsyncMiddleware]
    ) -> Application {
        let app = Application(.testing)
        let protected = app.grouped(middlewares)
        protected.get("secure") { req -> String in
            let actor = req.authenticatedActor
            return "\(actor.type):\(actor.id?.uuidString ?? "none")"
        }
        return app
    }

    func testGuardRejectsAnonymousRequest() async throws {
        let app = makeAppWithProtectedRoute(middlewares: [AuthGuardMiddleware()])
        defer { app.shutdown() }

        try await app.testing().test(.GET, "secure") { response async in
            XCTAssertEqual(response.status, .unauthorized)
            XCTAssertTrue(response.body.string.contains("Authentication required"))
        }
    }

    func testGuardAllowsAuthenticatedActor() async throws {
        let actor = AuthenticatedActor(
            id: UUID(uuidString: "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa")!,
            type: "user",
            isAuthenticated: true
        )

        let app = makeAppWithProtectedRoute(
            middlewares: [
                InjectAuthenticatedActorMiddleware(actor: actor),
                AuthGuardMiddleware()
            ]
        )
        defer { app.shutdown() }

        try await app.testing().test(.GET, "secure") { response async in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.body.string, "user:aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa")
        }
    }

    func testGuardRejectsAuthenticatedActorWithoutID() async throws {
        let actor = AuthenticatedActor(
            id: nil,
            type: "user",
            isAuthenticated: true
        )

        let app = makeAppWithProtectedRoute(
            middlewares: [
                InjectAuthenticatedActorMiddleware(actor: actor),
                AuthGuardMiddleware()
            ]
        )
        defer { app.shutdown() }

        try await app.testing().test(.GET, "secure") { response async in
            XCTAssertEqual(response.status, .unauthorized)
            XCTAssertTrue(response.body.string.contains("Authenticated actor context is invalid"))
        }
    }

    func testGuardRejectsAuthenticatedActorWithEmptyType() async throws {
        let actor = AuthenticatedActor(
            id: UUID(),
            type: "",
            isAuthenticated: true
        )

        let app = makeAppWithProtectedRoute(
            middlewares: [
                InjectAuthenticatedActorMiddleware(actor: actor),
                AuthGuardMiddleware()
            ]
        )
        defer { app.shutdown() }

        try await app.testing().test(.GET, "secure") { response async in
            XCTAssertEqual(response.status, .unauthorized)
            XCTAssertTrue(response.body.string.contains("Authenticated actor context is invalid"))
        }
    }

    func testGuardRejectsAuthenticatedActorWithWhitespaceType() async throws {
        let actor = AuthenticatedActor(
            id: UUID(),
            type: "   ",
            isAuthenticated: true
        )

        let app = makeAppWithProtectedRoute(
            middlewares: [
                InjectAuthenticatedActorMiddleware(actor: actor),
                AuthGuardMiddleware()
            ]
        )
        defer { app.shutdown() }

        try await app.testing().test(.GET, "secure") { response async in
            XCTAssertEqual(response.status, .unauthorized)
            XCTAssertTrue(response.body.string.contains("Authenticated actor context is invalid"))
        }
    }

    func testGuardAllowsAuthenticatedServiceActor() async throws {
        let actor = AuthenticatedActor(
            id: UUID(uuidString: "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb")!,
            type: "service",
            isAuthenticated: true
        )

        let app = makeAppWithProtectedRoute(
            middlewares: [
                InjectAuthenticatedActorMiddleware(actor: actor),
                AuthGuardMiddleware()
            ]
        )
        defer { app.shutdown() }

        try await app.testing().test(.GET, "secure") { response async in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.body.string, "service:bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb")
        }
    }

    func testGuardRejectsWhenAuthenticatedFlagFalseEvenWithIDAndType() async throws {
        let actor = AuthenticatedActor(
            id: UUID(),
            type: "user",
            isAuthenticated: false
        )

        let app = makeAppWithProtectedRoute(
            middlewares: [
                InjectAuthenticatedActorMiddleware(actor: actor),
                AuthGuardMiddleware()
            ]
        )
        defer { app.shutdown() }

        try await app.testing().test(.GET, "secure") { response async in
            XCTAssertEqual(response.status, .unauthorized)
            XCTAssertTrue(response.body.string.contains("Authentication required"))
        }
    }

    func testGuardDoesNotModifyValidActorContext() async throws {
        let actorID = UUID(uuidString: "cccccccc-cccc-cccc-cccc-cccccccccccc")!
        let actor = AuthenticatedActor(
            id: actorID,
            type: "admin",
            isAuthenticated: true
        )

        let app = makeAppWithProtectedRoute(
            middlewares: [
                InjectAuthenticatedActorMiddleware(actor: actor),
                AuthGuardMiddleware()
            ]
        )
        defer { app.shutdown() }

        try await app.testing().test(.GET, "secure") { response async in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.body.string, "admin:\(actorID.uuidString)")
        }
    }

    func testGuardRejectsBeforeRouteLogicWhenContextInvalid() async throws {
        struct CountingRouteState {
            static var hitCount = 0
        }

        let actor = AuthenticatedActor(id: nil, type: "user", isAuthenticated: true)
        let app = Application(.testing)
        defer { app.shutdown() }

        let protected = app.grouped(
            InjectAuthenticatedActorMiddleware(actor: actor),
            AuthGuardMiddleware()
        )
        protected.get("secure") { _ -> String in
            CountingRouteState.hitCount += 1
            return "ok"
        }

        try await app.testing().test(.GET, "secure") { response async in
            XCTAssertEqual(response.status, .unauthorized)
            XCTAssertEqual(CountingRouteState.hitCount, 0)
        }
    }

    func testGuardAcceptsActorTypeWithOuterWhitespaceAfterTrim() async throws {
        let actorID = UUID(uuidString: "dddddddd-dddd-dddd-dddd-dddddddddddd")!
        let actor = AuthenticatedActor(
            id: actorID,
            type: "  service  ",
            isAuthenticated: true
        )

        let app = makeAppWithProtectedRoute(
            middlewares: [
                InjectAuthenticatedActorMiddleware(actor: actor),
                AuthGuardMiddleware()
            ]
        )
        defer { app.shutdown() }

        try await app.testing().test(.GET, "secure") { response async in
            XCTAssertEqual(response.status, .ok)
            XCTAssertEqual(response.body.string, "  service  :\(actorID.uuidString)")
        }
    }

    func testGuardRejectsNilIDEvenWhenTypeLooksValid() async throws {
        let actor = AuthenticatedActor(
            id: nil,
            type: "service",
            isAuthenticated: true
        )
        let app = makeAppWithProtectedRoute(
            middlewares: [
                InjectAuthenticatedActorMiddleware(actor: actor),
                AuthGuardMiddleware()
            ]
        )
        defer { app.shutdown() }

        try await app.testing().test(.GET, "secure") { response async in
            XCTAssertEqual(response.status, .unauthorized)
            XCTAssertTrue(response.body.string.contains("Authenticated actor context is invalid"))
        }
    }
}
