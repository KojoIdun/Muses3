import XCTest
import XCTVapor
import Fluent
import FluentSQLiteDriver
@testable import MusesServer

final class SessionRevokeOthersJWTCoverageTests: XCTestCase {
    func testRevokeOthersRouteKeepsCurrentSessionWhenJWTHasSessionID() async throws {
        let app = try await makeRevokeOthersApp()
        defer { app.shutdown() }

        let user = try await createRevokeOthersUser(on: app.db, username: "revoke-others-jwt")
        let userID = try XCTUnwrap(user.id)
        let currentSession = try await createRevokeOthersSession(
            userID: userID,
            token: "legacy-current-token",
            on: app.db
        )
        let olderSession = try await createRevokeOthersSession(
            userID: userID,
            token: "legacy-older-token",
            on: app.db
        )

        let jwt = try JWTManager.issueAccessToken(
            userID: userID,
            sessionID: try XCTUnwrap(currentSession.id),
            scope: ["auth:full"]
        )

        try await app.testing().test(
            .POST,
            "/auth/sessions/revoke-others",
            beforeRequest: { req in
                req.headers.bearerAuthorization = BearerAuthorization(token: jwt)
                req.headers.replaceOrAdd(name: "x-test-user-id", value: userID.uuidString)
            },
            afterResponse: { response async throws in
                XCTAssertEqual(response.status, .ok)
                let payload = try response.content.decode(RevokeOtherSessionsResponseDTO.self)
                XCTAssertEqual(payload.revokedCount, 1)
                XCTAssertTrue(payload.keptCurrentSession)
                XCTAssertEqual(payload.reason, "user_requested_revoke_others")
            }
        )

        let updatedCurrent = try await Session.find(try XCTUnwrap(currentSession.id), on: app.db)
        let updatedOlder = try await Session.find(try XCTUnwrap(olderSession.id), on: app.db)
        XCTAssertNil(updatedCurrent?.revokedAt)
        XCTAssertNotNil(updatedOlder?.revokedAt)
    }

    func testRevokeOthersRouteRevokesAllWhenJWTSessionIDMissing() async throws {
        let app = try await makeRevokeOthersApp()
        defer { app.shutdown() }

        let user = try await createRevokeOthersUser(on: app.db, username: "revoke-others-missing")
        let userID = try XCTUnwrap(user.id)
        let first = try await createRevokeOthersSession(
            userID: userID,
            token: "missing-first",
            on: app.db
        )
        let second = try await createRevokeOthersSession(
            userID: userID,
            token: "missing-second",
            on: app.db
        )

        // This is intentionally not a JWT, so no session id can be extracted.
        try await app.testing().test(
            .POST,
            "/auth/sessions/revoke-others",
            beforeRequest: { req in
                req.headers.bearerAuthorization = BearerAuthorization(token: "opaque-token")
                req.headers.replaceOrAdd(name: "x-test-user-id", value: userID.uuidString)
            },
            afterResponse: { response async throws in
                XCTAssertEqual(response.status, .ok)
                let payload = try response.content.decode(RevokeOtherSessionsResponseDTO.self)
                XCTAssertEqual(payload.revokedCount, 2)
                XCTAssertFalse(payload.keptCurrentSession)
            }
        )

        let updatedFirst = try await Session.find(try XCTUnwrap(first.id), on: app.db)
        let updatedSecond = try await Session.find(try XCTUnwrap(second.id), on: app.db)
        XCTAssertNotNil(updatedFirst?.revokedAt)
        XCTAssertNotNil(updatedSecond?.revokedAt)
    }

    func testCurrentSessionIdentityExtractsSessionIDFromJWTForRevokeOthersPath() throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        let sessionID = UUID(uuidString: "cccccccc-cccc-cccc-cccc-cccccccccccc")!
        let token = try JWTManager.issueAccessToken(
            userID: UUID(uuidString: "dddddddd-dddd-dddd-dddd-dddddddddddd")!,
            sessionID: sessionID,
            scope: ["auth:full"]
        )

        let request = Request(application: app, on: app.eventLoopGroup.next())
        request.headers.bearerAuthorization = BearerAuthorization(token: token)

        let current = SessionSecurityService.currentSessionIdentity(from: request)
        XCTAssertEqual(current.sessionID, sessionID)
    }
}

private func makeRevokeOthersApp() async throws -> Application {
    let app = Application(.testing)
    app.middleware.use(TestAuthenticatedActorMiddleware())
    app.databases.use(.sqlite(.memory), as: .sqlite)
    app.migrations.add(CreateUser())
    app.migrations.add(CreateSession())
    app.migrations.add(AddSessionSecurityColumns())
    app.migrations.add(CreateRefreshTokenFamily())
    try await app.autoMigrate()
    try app.register(collection: AuthController())
    return app
}

private struct TestAuthenticatedActorMiddleware: AsyncMiddleware {
    func respond(to req: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        if let value = req.headers.first(name: "x-test-user-id"), let userID = UUID(uuidString: value) {
            req.auth.login(AuthenticatedActor(id: userID, type: "user"))
        }
        return try await next.respond(to: req)
    }
}

@discardableResult
private func createRevokeOthersUser(on database: any Database, username: String) async throws -> User {
    let user = User(
        username: username,
        email: "\(username)@example.com",
        passwordHash: "bcrypt-hash"
    )
    try await user.create(on: database)
    return user
}

@discardableResult
private func createRevokeOthersSession(
    userID: UUID,
    token: String,
    on database: any Database
) async throws -> Session {
    let session = Session(
        userID: userID,
        token: token,
        expiresAt: Date().addingTimeInterval(3600)
    )
    try await session.create(on: database)
    return session
}
