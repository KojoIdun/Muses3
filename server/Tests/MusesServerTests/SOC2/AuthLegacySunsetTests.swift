import XCTest
import XCTVapor
import Fluent
import FluentSQLiteDriver
@testable import MusesServer

final class AuthLegacySunsetTests: XCTestCase {
    override func tearDown() {
        unsetenv("AUTH_DISABLE_LEGACY_SESSION_REFRESH")
        super.tearDown()
    }

    func testLegacyRefreshEnabledByDefault() {
        unsetenv("AUTH_DISABLE_LEGACY_SESSION_REFRESH")
        XCTAssertTrue(SessionSecurityService.isLegacySessionRefreshEnabled())
    }

    func testLegacyRefreshDisabledWhenEnvFlagTrue() {
        setenv("AUTH_DISABLE_LEGACY_SESSION_REFRESH", "true", 1)
        XCTAssertFalse(SessionSecurityService.isLegacySessionRefreshEnabled())
    }

    func testRotateSessionTokensUsesLegacyPathWhenLegacyRefreshEnabled() async throws {
        unsetenv("AUTH_DISABLE_LEGACY_SESSION_REFRESH")
        let app = try await makeLegacySunsetApp(registerRoutes: false)
        defer { app.shutdown() }

        let user = try await createSunsetUser(on: app.db, username: "legacy-enabled")
        _ = try await createSunsetSession(
            userID: try XCTUnwrap(user.id),
            token: "legacy-token-enabled",
            expiresAt: Date().addingTimeInterval(3600),
            on: app.db
        )

        let request = Request(application: app, on: app.eventLoopGroup.next())
        let response = try await SessionSecurityService.rotateSessionTokens(
            refreshToken: "legacy-token-enabled",
            req: request
        )

        XCTAssertFalse(response.accessToken.isEmpty)
        XCTAssertNotEqual(response.refreshToken, "legacy-token-enabled")
    }

    func testRotateSessionTokensRejectsLegacyTokenWhenLegacyRefreshDisabled() async throws {
        setenv("AUTH_DISABLE_LEGACY_SESSION_REFRESH", "true", 1)
        let app = try await makeLegacySunsetApp(registerRoutes: false)
        defer { app.shutdown() }

        let user = try await createSunsetUser(on: app.db, username: "legacy-disabled")
        _ = try await createSunsetSession(
            userID: try XCTUnwrap(user.id),
            token: "legacy-token-disabled",
            expiresAt: Date().addingTimeInterval(3600),
            on: app.db
        )

        let request = Request(application: app, on: app.eventLoopGroup.next())

        do {
            _ = try await SessionSecurityService.rotateSessionTokens(
                refreshToken: "legacy-token-disabled",
                req: request
            )
            XCTFail("Expected legacy token refresh to fail when legacy path is disabled")
        } catch let abort as Abort {
            XCTAssertEqual(abort.status, .unauthorized)
        }
    }

    func testRotateSessionTokensStillAllowsFamilyPathWhenLegacyRefreshDisabled() async throws {
        setenv("AUTH_DISABLE_LEGACY_SESSION_REFRESH", "true", 1)
        let app = try await makeLegacySunsetApp(registerRoutes: false)
        defer { app.shutdown() }

        let user = try await createSunsetUser(on: app.db, username: "family-disabled-legacy")
        let request = Request(application: app, on: app.eventLoopGroup.next())

        let issued = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(user.id),
            expiresAt: Date().addingTimeInterval(3600),
            req: request
        )

        let response = try await SessionSecurityService.rotateSessionTokens(
            refreshToken: issued.plaintextToken,
            req: request
        )

        XCTAssertFalse(response.accessToken.isEmpty)
        XCTAssertNotEqual(response.refreshToken, issued.plaintextToken)
    }

    func testRefreshRouteRejectsLegacyTokenWhenLegacyRefreshDisabled() async throws {
        setenv("AUTH_DISABLE_LEGACY_SESSION_REFRESH", "true", 1)
        let app = try await makeLegacySunsetApp(registerRoutes: true)
        defer { app.shutdown() }

        let user = try await createSunsetUser(on: app.db, username: "route-legacy-disabled")
        _ = try await createSunsetSession(
            userID: try XCTUnwrap(user.id),
            token: "route-legacy-token",
            expiresAt: Date().addingTimeInterval(3600),
            on: app.db
        )

        try await app.testing().test(
            .POST,
            "/auth/refresh",
            beforeRequest: { req in
                try req.content.encode(["refreshToken": "route-legacy-token"])
            },
            afterResponse: { response async in
                XCTAssertEqual(response.status, .unauthorized)
            }
        )
    }

    func testRefreshRouteAllowsFamilyTokenWhenLegacyRefreshDisabled() async throws {
        setenv("AUTH_DISABLE_LEGACY_SESSION_REFRESH", "true", 1)
        let app = try await makeLegacySunsetApp(registerRoutes: true)
        defer { app.shutdown() }

        let user = try await createSunsetUser(on: app.db, username: "route-family-disabled")
        let request = Request(application: app, on: app.eventLoopGroup.next())

        let issued = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(user.id),
            expiresAt: Date().addingTimeInterval(3600),
            req: request
        )

        try await app.testing().test(
            .POST,
            "/auth/refresh",
            beforeRequest: { req in
                try req.content.encode(["refreshToken": issued.plaintextToken])
            },
            afterResponse: { response async throws in
                XCTAssertEqual(response.status, .ok)
                let payload = try response.content.decode(RefreshSessionResponseDTO.self)
                XCTAssertFalse(payload.accessToken.isEmpty)
                XCTAssertNotEqual(payload.refreshToken, issued.plaintextToken)
            }
        )
    }

    func testRefreshRouteLegacyDisabledUnknownTokenStillUnauthorized() async throws {
        setenv("AUTH_DISABLE_LEGACY_SESSION_REFRESH", "true", 1)
        let app = try await makeLegacySunsetApp(registerRoutes: true)
        defer { app.shutdown() }

        try await app.testing().test(
            .POST,
            "/auth/refresh",
            beforeRequest: { req in
                try req.content.encode(["refreshToken": "rt_v1.unknown"])
            },
            afterResponse: { response async in
                XCTAssertEqual(response.status, .unauthorized)
            }
        )
    }
}

private func makeLegacySunsetApp(registerRoutes: Bool) async throws -> Application {
    let app = Application(.testing)
    app.databases.use(.sqlite(.memory), as: .sqlite)
    app.migrations.add(CreateUser())
    app.migrations.add(CreateSession())
    app.migrations.add(AddSessionSecurityColumns())
    app.migrations.add(CreateRefreshTokenFamily())
    try await app.autoMigrate()

    if registerRoutes {
        try app.register(collection: AuthController())
    }

    return app
}

@discardableResult
private func createSunsetUser(on database: any Database, username: String) async throws -> User {
    let user = User(
        username: username,
        email: "\(username)@example.com",
        passwordHash: "bcrypt-hash"
    )
    try await user.create(on: database)
    return user
}

@discardableResult
private func createSunsetSession(userID: UUID, token: String, expiresAt: Date, on database: any Database) async throws -> Session {
    let session = Session(
        userID: userID,
        token: token,
        expiresAt: expiresAt
    )
    try await session.create(on: database)
    return session
}
