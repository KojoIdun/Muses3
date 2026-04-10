import XCTest
import XCTVapor
import Fluent
import FluentSQLiteDriver
@testable import MusesServer

final class AuthRefreshEndpointBehaviorTests: XCTestCase {
    func testRefreshEndpointRotatesValidSessionAndReturnsNewTokenPair() async throws {
        let app = try await makeAppWithAuthController()
        defer { app.shutdown() }

        let user = try await createUser(on: app.db, username: "rotate-success")
        let oldSession = try await createSession(
            userID: try XCTUnwrap(user.id),
            token: "refresh-valid-token",
            expiresAt: Date().addingTimeInterval(3600),
            on: app.db
        )

        try await app.testing().test(
            .POST,
            "/auth/refresh",
            beforeRequest: { req in
                try req.content.encode(["refreshToken": "refresh-valid-token"])
            },
            afterResponse: { response async throws in
                XCTAssertEqual(response.status, .ok)

                let payload = try response.content.decode(RefreshSessionResponseDTO.self)
                XCTAssertFalse(payload.accessToken.isEmpty)
                XCTAssertFalse(payload.refreshToken.isEmpty)
                XCTAssertNotEqual(payload.refreshToken, "refresh-valid-token")
                XCTAssertGreaterThan(payload.accessTokenExpiresAt, Date())
                XCTAssertGreaterThan(payload.refreshTokenExpiresAt, Date())
            }
        )

        let reloadedOldSession = try await Session.find(try XCTUnwrap(oldSession.id), on: app.db)
        XCTAssertNotNil(reloadedOldSession?.revokedAt)
        XCTAssertEqual(reloadedOldSession?.revokedReason, "refresh_rotated")

        let activeSessions = try await Session.query(on: app.db)
            .filter(\.$revokedAt == nil)
            .all()
        XCTAssertEqual(activeSessions.count, 1)
        XCTAssertNotEqual(activeSessions.first?.token, "refresh-valid-token")
    }

    func testRefreshEndpointAllowsChainedRotationWithNewestRefreshTokenOnly() async throws {
        let app = try await makeAppWithAuthController()
        defer { app.shutdown() }

        let user = try await createUser(on: app.db, username: "chain-rotation")
        _ = try await createSession(
            userID: try XCTUnwrap(user.id),
            token: "refresh-first-token",
            expiresAt: Date().addingTimeInterval(3600),
            on: app.db
        )

        let firstRefreshPayload: RefreshSessionResponseDTO = try await callRefresh(
            app: app,
            refreshToken: "refresh-first-token",
            expectedStatus: .ok
        )

        _ = try await callRefresh(
            app: app,
            refreshToken: firstRefreshPayload.refreshToken,
            expectedStatus: .ok
        ) as RefreshSessionResponseDTO

        try await app.testing().test(
            .POST,
            "/auth/refresh",
            beforeRequest: { req in
                try req.content.encode(["refreshToken": "refresh-first-token"])
            },
            afterResponse: { response async in
                XCTAssertEqual(response.status, .unauthorized)
            }
        )
    }

    func testRefreshEndpointRejectsExpiredSessionToken() async throws {
        let app = try await makeAppWithAuthController()
        defer { app.shutdown() }

        let user = try await createUser(on: app.db, username: "expired-refresh")
        _ = try await createSession(
            userID: try XCTUnwrap(user.id),
            token: "refresh-expired-token",
            expiresAt: Date().addingTimeInterval(-30),
            on: app.db
        )

        try await app.testing().test(
            .POST,
            "/auth/refresh",
            beforeRequest: { req in
                try req.content.encode(["refreshToken": "refresh-expired-token"])
            },
            afterResponse: { response async in
                XCTAssertEqual(response.status, .unauthorized)
            }
        )

        let activeSessions = try await Session.query(on: app.db)
            .filter(\.$revokedAt == nil)
            .all()
        XCTAssertEqual(activeSessions.count, 1, "Expired token should not mutate existing rows")
    }

    func testRefreshEndpointRejectsInvalidTokenWithoutDBSideEffects() async throws {
        let app = try await makeAppWithAuthController()
        defer { app.shutdown() }

        let user = try await createUser(on: app.db, username: "invalid-refresh")
        _ = try await createSession(
            userID: try XCTUnwrap(user.id),
            token: "refresh-known-token",
            expiresAt: Date().addingTimeInterval(3600),
            on: app.db
        )

        let initialCount = try await Session.query(on: app.db).count()

        try await app.testing().test(
            .POST,
            "/auth/refresh",
            beforeRequest: { req in
                try req.content.encode(["refreshToken": "refresh-unknown-token"])
            },
            afterResponse: { response async in
                XCTAssertEqual(response.status, .unauthorized)
            }
        )

        let finalCount = try await Session.query(on: app.db).count()
        XCTAssertEqual(finalCount, initialCount)

        let allSessions = try await Session.query(on: app.db).all()
        XCTAssertTrue(allSessions.allSatisfy { $0.revokedAt == nil && $0.revokedReason == nil })
    }

    func testRefreshEndpointReturnsBadRequestForWhitespaceRefreshToken() async throws {
        let app = try await makeAppWithAuthController()
        defer { app.shutdown() }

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

    func testRefreshEndpointReturnsBadRequestWhenPayloadIsMalformed() async throws {
        let app = try await makeAppWithAuthController()
        defer { app.shutdown() }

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
}

private func makeAppWithAuthController() async throws -> Application {
    let app = Application(.testing)
    app.databases.use(.sqlite(.memory), as: .sqlite)
    app.migrations.add(CreateUser())
    app.migrations.add(CreateSession())
    app.migrations.add(AddSessionSecurityColumns())
    try await app.autoMigrate()
    try app.register(collection: AuthController())
    return app
}

@discardableResult
private func createUser(on database: any Database, username: String) async throws -> User {
    let user = User(
        username: username,
        email: "\(username)@example.com",
        passwordHash: "bcrypt-hash"
    )
    try await user.create(on: database)
    return user
}

@discardableResult
private func createSession(userID: UUID, token: String, expiresAt: Date, on database: any Database) async throws -> Session {
    let session = Session(
        userID: userID,
        token: token,
        expiresAt: expiresAt
    )
    try await session.create(on: database)
    return session
}

private func callRefresh(
    app: Application,
    refreshToken: String,
    expectedStatus: HTTPStatus
) async throws -> RefreshSessionResponseDTO {
    var decoded: RefreshSessionResponseDTO?

    try await app.testing().test(
        .POST,
        "/auth/refresh",
        beforeRequest: { req in
            try req.content.encode(["refreshToken": refreshToken])
        },
        afterResponse: { response async throws in
            XCTAssertEqual(response.status, expectedStatus)
            decoded = try response.content.decode(RefreshSessionResponseDTO.self)
        }
    )

    return try XCTUnwrap(decoded)
}
