import XCTVapor
import Fluent
import FluentSQLiteDriver
@testable import MusesServer

final class AuthControllerRouteProtectionTests: XCTestCase {
    func testSessionsEndpointRequiresAuthentication() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        try app.register(collection: AuthController())

        try await app.testing().test(.GET, "/auth/sessions") { response async in
            XCTAssertEqual(response.status, .unauthorized)
        }
    }

    func testSessionRevokeEndpointRequiresAuthentication() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        try app.register(collection: AuthController())

        try await app.testing().test(.POST, "/auth/sessions/revoke", beforeRequest: { req in
            try req.content.encode(["sessionID": "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa"]) 
        }, afterResponse: { response async in
            XCTAssertEqual(response.status, .unauthorized)
        })
    }
    func testSessionRevokeAllEndpointRequiresAuthentication() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        try app.register(collection: AuthController())

        try await app.testing().test(.POST, "/auth/sessions/revoke-all") { response async in
            XCTAssertEqual(response.status, .unauthorized)
        }
    }

    func testSessionRevokeOthersEndpointRequiresAuthentication() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        try app.register(collection: AuthController())

        try await app.testing().test(.POST, "/auth/sessions/revoke-others") { response async in
            XCTAssertEqual(response.status, .unauthorized)
        }
    }

    func testLogoutEndpointRequiresAuthentication() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        try app.register(collection: AuthController())

        try await app.testing().test(.POST, "/auth/logout") { response async in
            XCTAssertEqual(response.status, .unauthorized)
        }
    }

    func testRefreshEndpointReturnsBadRequestForEmptyRefreshToken() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        try app.register(collection: AuthController())

        try await app.testing().test(
            .POST,
            "/auth/refresh",
            beforeRequest: { req in
                try req.content.encode(["refreshToken": "   "])
            },
            afterResponse: { response async in
                XCTAssertEqual(response.status, .badRequest)
            }
        )
    }

    func testRefreshEndpointReturnsBadRequestWhenPayloadIsMissingRefreshToken() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        try app.register(collection: AuthController())

        try await app.testing().test(
            .POST,
            "/auth/refresh",
            beforeRequest: { req in
                try req.content.encode(["token": "wrong-field"])
            },
            afterResponse: { response async in
                XCTAssertEqual(response.status, .badRequest)
            }
        )
    }

    func testRefreshEndpointReturnsBadRequestWhenBodyIsInvalidJSON() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        try app.register(collection: AuthController())

        try await app.testing().test(
            .POST,
            "/auth/refresh",
            beforeRequest: { req in
                req.headers.contentType = .json
                req.body = .init(string: "{")
            },
            afterResponse: { response async in
                XCTAssertEqual(response.status, .badRequest)
            }
        )
    }

    func testRefreshEndpointReturnsUnauthorizedForInvalidRefreshTokenWithoutMutatingSessions() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        try await configureInMemoryAuthDatabase(app)

        let user = try await createUser(on: app.db)
        _ = try await createSession(
            userID: try XCTUnwrap(user.id),
            token: "known-refresh-token",
            on: app.db
        )
        let initialSessionCount = try await Session.query(on: app.db).count()

        try app.register(collection: AuthController())

        try await app.testing().test(
            .POST,
            "/auth/refresh",
            beforeRequest: { req in
                try req.content.encode(["refreshToken": "not-real-token"])
            },
            afterResponse: { response async in
                XCTAssertEqual(response.status, .unauthorized)
            }
        )

        let finalSessionCount = try await Session.query(on: app.db).count()
        XCTAssertEqual(finalSessionCount, initialSessionCount)

        let allSessions = try await Session.query(on: app.db).all()
        XCTAssertTrue(allSessions.allSatisfy { $0.revokedAt == nil && $0.revokedReason == nil })
    }

}

private func configureInMemoryAuthDatabase(_ app: Application) async throws {
    app.databases.use(.sqlite(.memory), as: .sqlite)
    app.migrations.add(CreateUser())
    app.migrations.add(CreateSession())
    app.migrations.add(AddSessionSecurityColumns())
    try await app.autoMigrate()
}

@discardableResult
private func createUser(on database: any Database) async throws -> User {
    let user = User(
        username: "refresh-route-user",
        email: "refresh-route@example.com",
        passwordHash: "bcrypt-hash"
    )
    try await user.create(on: database)
    return user
}

@discardableResult
private func createSession(userID: UUID, token: String, on database: any Database) async throws -> Session {
    let session = Session(
        userID: userID,
        token: token,
        expiresAt: Date().addingTimeInterval(3600)
    )
    try await session.create(on: database)
    return session
}
