import XCTest
import XCTVapor
import Fluent
import FluentSQLiteDriver
@testable import MusesServer

final class LogoutRefreshFamilyCoverageTests: XCTestCase {
    func testLogoutCurrentSessionRevokesSessionIDAndFamilyRows() async throws {
        let app = try await makeLogoutCoverageApp(registerRoutes: false)
        defer { app.shutdown() }

        let user = try await createLogoutUser(on: app.db, username: "logout-service")
        let request = Request(application: app, on: app.eventLoopGroup.next())

        let legacy = try await createLogoutSession(
            userID: try XCTUnwrap(user.id),
            token: "logout-token",
            expiresAt: Date().addingTimeInterval(3600),
            on: app.db
        )

        _ = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(user.id),
            familyID: UUID(),
            expiresAt: Date().addingTimeInterval(3600),
            req: request
        )

        let response = try await SessionSecurityService.logoutCurrentSession(
            userID: try XCTUnwrap(user.id),
            currentSessionID: try XCTUnwrap(legacy.id),
            req: request
        )

        XCTAssertTrue(response.loggedOut)
        XCTAssertEqual(response.reason, "user_requested_logout")

        let reloadedLegacy = try await Session.find(try XCTUnwrap(legacy.id), on: app.db)
        XCTAssertNotNil(reloadedLegacy?.revokedAt)

        let familyRows = try await RefreshTokenFamily.query(on: app.db)
            .filter(\.$user.$id == try XCTUnwrap(user.id))
            .all()
        XCTAssertTrue(familyRows.allSatisfy { $0.revokedAt != nil })
    }

    func testLogoutCurrentSessionReturnsAlreadyLoggedOutWhenNoLegacyOrFamilyRows() async throws {
        let app = try await makeLogoutCoverageApp(registerRoutes: false)
        defer { app.shutdown() }

        let user = try await createLogoutUser(on: app.db, username: "logout-empty")
        let request = Request(application: app, on: app.eventLoopGroup.next())

        let response = try await SessionSecurityService.logoutCurrentSession(
            userID: try XCTUnwrap(user.id),
            currentSessionID: UUID(),
            req: request
        )

        XCTAssertTrue(response.loggedOut)
        XCTAssertEqual(response.reason, "already_logged_out")
    }

    func testLogoutCurrentSessionReturnsUserRequestedLogoutWhenOnlyFamilyRowsExist() async throws {
        let app = try await makeLogoutCoverageApp(registerRoutes: false)
        defer { app.shutdown() }

        let user = try await createLogoutUser(on: app.db, username: "logout-family-only")
        let request = Request(application: app, on: app.eventLoopGroup.next())

        _ = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(user.id),
            familyID: UUID(),
            expiresAt: Date().addingTimeInterval(3600),
            req: request
        )

        let response = try await SessionSecurityService.logoutCurrentSession(
            userID: try XCTUnwrap(user.id),
            currentSessionID: UUID(),
            req: request
        )

        XCTAssertTrue(response.loggedOut)
        XCTAssertEqual(response.reason, "user_requested_logout")

        let familyRows = try await RefreshTokenFamily.query(on: app.db)
            .filter(\.$user.$id == try XCTUnwrap(user.id))
            .all()
        XCTAssertTrue(familyRows.allSatisfy { $0.revokedAt != nil })
    }

    func testLogoutCurrentSessionRejectsWhenJWTSessionIDMissingAndDoesNotMutateFamilies() async throws {
        let app = try await makeLogoutCoverageApp(registerRoutes: false)
        defer { app.shutdown() }

        let user = try await createLogoutUser(on: app.db, username: "logout-jwt-missing")
        let request = Request(application: app, on: app.eventLoopGroup.next())

        _ = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(user.id),
            familyID: UUID(),
            expiresAt: Date().addingTimeInterval(3600),
            req: request
        )

        do {
            _ = try await SessionSecurityService.logoutCurrentSession(
                userID: try XCTUnwrap(user.id),
                currentSessionID: nil,
                req: request
            )
            XCTFail("Expected missing JWT session id to be rejected")
        } catch let abort as Abort {
            XCTAssertEqual(abort.status, .unauthorized)
        }

        let familyRows = try await RefreshTokenFamily.query(on: app.db)
            .filter(\.$user.$id == try XCTUnwrap(user.id))
            .all()
        XCTAssertTrue(familyRows.allSatisfy { $0.revokedAt == nil })
    }

    func testLogoutRouteLeavesNoActiveFamilyRowsForAuthenticatedUser() async throws {
        let app = try await makeLogoutCoverageApp(registerRoutes: true)
        defer { app.shutdown() }

        let user = try await createLogoutUser(on: app.db, username: "logout-route")
        let request = Request(application: app, on: app.eventLoopGroup.next())

        let session = try await createLogoutSession(
            userID: try XCTUnwrap(user.id),
            token: "route-logout-token",
            expiresAt: Date().addingTimeInterval(3600),
            on: app.db
        )

        _ = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(user.id),
            familyID: UUID(),
            expiresAt: Date().addingTimeInterval(3600),
            req: request
        )

        let access = try JWTManager.issueAccessToken(
            userID: try XCTUnwrap(user.id),
            sessionID: try XCTUnwrap(session.id),
            scope: ["auth:full"]
        )

        try await app.testing().test(
            .POST,
            "/auth/logout",
            beforeRequest: { req in
                req.headers.bearerAuthorization = BearerAuthorization(token: access)
            },
            afterResponse: { response async in
                XCTAssertEqual(response.status, .ok)
            }
        )

        let familyRows = try await RefreshTokenFamily.query(on: app.db)
            .filter(\.$user.$id == try XCTUnwrap(user.id))
            .all()
        XCTAssertTrue(familyRows.allSatisfy { $0.revokedAt != nil })
    }

    func testLogoutRouteDoesNotRevokeAnotherUsersFamilyRows() async throws {
        let app = try await makeLogoutCoverageApp(registerRoutes: true)
        defer { app.shutdown() }

        let currentUser = try await createLogoutUser(on: app.db, username: "logout-current")
        let otherUser = try await createLogoutUser(on: app.db, username: "logout-other")
        let request = Request(application: app, on: app.eventLoopGroup.next())

        let currentSession = try await createLogoutSession(
            userID: try XCTUnwrap(currentUser.id),
            token: "route-current-token",
            expiresAt: Date().addingTimeInterval(3600),
            on: app.db
        )

        _ = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(currentUser.id),
            familyID: UUID(),
            expiresAt: Date().addingTimeInterval(3600),
            req: request
        )
        _ = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(otherUser.id),
            familyID: UUID(),
            expiresAt: Date().addingTimeInterval(3600),
            req: request
        )

        let access = try JWTManager.issueAccessToken(
            userID: try XCTUnwrap(currentUser.id),
            sessionID: try XCTUnwrap(currentSession.id),
            scope: ["auth:full"]
        )

        try await app.testing().test(
            .POST,
            "/auth/logout",
            beforeRequest: { req in
                req.headers.bearerAuthorization = BearerAuthorization(token: access)
            },
            afterResponse: { response async in
                XCTAssertEqual(response.status, .ok)
            }
        )

        let currentRows = try await RefreshTokenFamily.query(on: app.db)
            .filter(\.$user.$id == try XCTUnwrap(currentUser.id))
            .all()
        XCTAssertTrue(currentRows.allSatisfy { $0.revokedAt != nil })

        let otherRows = try await RefreshTokenFamily.query(on: app.db)
            .filter(\.$user.$id == try XCTUnwrap(otherUser.id))
            .all()
        XCTAssertTrue(otherRows.allSatisfy { $0.revokedAt == nil })
    }
}

private func makeLogoutCoverageApp(registerRoutes: Bool) async throws -> Application {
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
private func createLogoutUser(on database: any Database, username: String) async throws -> User {
    let user = User(
        username: username,
        email: "\(username)@example.com",
        passwordHash: "bcrypt-hash"
    )
    try await user.create(on: database)
    return user
}

@discardableResult
private func createLogoutSession(userID: UUID, token: String, expiresAt: Date, on database: any Database) async throws -> Session {
    let session = Session(
        userID: userID,
        token: token,
        expiresAt: expiresAt
    )
    try await session.create(on: database)
    return session
}
