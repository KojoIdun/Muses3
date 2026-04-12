import XCTest
import Fluent
import FluentSQLiteDriver
@testable import MusesServer

final class SessionAuthBundleTests: XCTestCase {
    func testIssueAuthSessionBundleCreatesSessionAndRefreshFamily() async throws {
        let app = try await makeAuthBundleApp()
        defer { app.shutdown() }

        let user = try await createAuthBundleUser(on: app.db, username: "bundle-user")
        let request = Request(application: app, on: app.eventLoopGroup.next())

        let bundle = try await SessionSecurityService.issueAuthSessionBundle(
            userID: try XCTUnwrap(user.id),
            req: request
        )

        XCTAssertFalse(bundle.accessToken.isEmpty)
        XCTAssertFalse(bundle.refreshToken.isEmpty)
        XCTAssertTrue(bundle.accessTokenExpiresAt > Date().addingTimeInterval(-1))
        XCTAssertTrue(bundle.refreshTokenExpiresAt > Date().addingTimeInterval(-1))

        let session = try await Session.find(bundle.sessionID, on: app.db)
        XCTAssertNotNil(session)

        let familyRows = try await RefreshTokenFamily.query(on: app.db)
            .filter(\.$user.$id == try XCTUnwrap(user.id))
            .all()
        XCTAssertEqual(familyRows.count, 1)
        XCTAssertNil(familyRows[0].revokedAt)
    }

    func testIssueAuthSessionBundleReturnsJWTWhoseSIDMatchesSessionID() async throws {
        let app = try await makeAuthBundleApp()
        defer { app.shutdown() }

        let user = try await createAuthBundleUser(on: app.db, username: "bundle-sid")
        let request = Request(application: app, on: app.eventLoopGroup.next())

        let bundle = try await SessionSecurityService.issueAuthSessionBundle(
            userID: try XCTUnwrap(user.id),
            req: request
        )

        let claims = try JWTManager.validateAccessToken(bundle.accessToken)
        XCTAssertEqual(claims.sub, try XCTUnwrap(user.id).uuidString)
        XCTAssertEqual(claims.sid, bundle.sessionID.uuidString)
    }

    func testIssueAuthSessionBundleRefreshTokenCanRotateSuccessfully() async throws {
        let app = try await makeAuthBundleApp()
        defer { app.shutdown() }

        let user = try await createAuthBundleUser(on: app.db, username: "bundle-refresh")
        let request = Request(application: app, on: app.eventLoopGroup.next())

        let bundle = try await SessionSecurityService.issueAuthSessionBundle(
            userID: try XCTUnwrap(user.id),
            req: request
        )

        let rotated = try await SessionSecurityService.rotateAuthTokenBundle(
            refreshToken: bundle.refreshToken,
            req: request
        )

        XCTAssertFalse(rotated.accessToken.isEmpty)
        XCTAssertFalse(rotated.refreshToken.isEmpty)
        XCTAssertNotEqual(rotated.refreshToken, bundle.refreshToken)
    }
}

private func makeAuthBundleApp() async throws -> Application {
    let app = Application(.testing)
    app.databases.use(.sqlite(.memory), as: .sqlite)
    app.migrations.add(CreateUser())
    app.migrations.add(CreateSession())
    app.migrations.add(AddSessionSecurityColumns())
    app.migrations.add(CreateRefreshTokenFamily())
    try await app.autoMigrate()
    return app
}

@discardableResult
private func createAuthBundleUser(on database: any Database, username: String) async throws -> User {
    let user = User(
        username: username,
        email: "\(username)@example.com",
        passwordHash: "bcrypt-hash"
    )
    try await user.create(on: database)
    return user
}
