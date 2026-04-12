import XCTest
import Fluent
import FluentSQLiteDriver
import Vapor
@testable import MusesServer

final class SessionInternalHandleTests: XCTestCase {
    func testIssueSessionPersistsInternalSessionHandleFormat() async throws {
        let app = try await makeSessionHandleApp()
        defer { app.shutdown() }

        let user = try await createSessionHandleUser(on: app.db, username: "session-handle-user")
        let req = Request(application: app, on: app.eventLoopGroup.next())

        let session = try await SessionSecurityService.issueSession(
            userID: try XCTUnwrap(user.id),
            req: req
        )

        let persisted = try await Session.find(try XCTUnwrap(session.id), on: app.db)
        let storedHandle = try XCTUnwrap(persisted?.token)

        XCTAssertTrue(storedHandle.hasPrefix("ssh_v1."))
        XCTAssertNotNil(TokenGenerator.parseSessionHandle(storedHandle))
        XCTAssertNil(TokenGenerator.parseRefreshToken(storedHandle))
    }

    func testIssueAuthSessionBundleKeepsInternalHandleDistinctFromJWTAndRefreshTokens() async throws {
        let app = try await makeSessionHandleApp()
        defer { app.shutdown() }

        let user = try await createSessionHandleUser(on: app.db, username: "bundle-handle-user")
        let req = Request(application: app, on: app.eventLoopGroup.next())

        let bundle = try await SessionSecurityService.issueAuthSessionBundle(
            userID: try XCTUnwrap(user.id),
            req: req
        )

        let persisted = try await Session.find(bundle.sessionID, on: app.db)
        let storedHandle = try XCTUnwrap(persisted?.token)

        XCTAssertNotEqual(storedHandle, bundle.accessToken)
        XCTAssertNotEqual(storedHandle, bundle.refreshToken)
        XCTAssertTrue(storedHandle.hasPrefix("ssh_v1."))
        XCTAssertNotNil(TokenGenerator.parseSessionHandle(storedHandle))

        let jwtClaims = try JWTManager.validateAccessToken(bundle.accessToken)
        XCTAssertEqual(jwtClaims.sid, bundle.sessionID.uuidString)
    }

    func testCurrentSessionIdentityRejectsInternalSessionHandleAsBearerJWT() async throws {
        let app = try await makeSessionHandleApp()
        defer { app.shutdown() }

        let user = try await createSessionHandleUser(on: app.db, username: "identity-handle-user")
        let req = Request(application: app, on: app.eventLoopGroup.next())

        let session = try await SessionSecurityService.issueSession(
            userID: try XCTUnwrap(user.id),
            req: req
        )

        req.headers.bearerAuthorization = BearerAuthorization(token: session.token)
        let identity = SessionSecurityService.currentSessionIdentity(from: req)
        XCTAssertNil(identity.sessionID)
    }

    func testParseSessionHandleRejectsOversizedInput() {
        let oversized = "ssh_v1." + String(repeating: "a", count: 5000)
        XCTAssertNil(TokenGenerator.parseSessionHandle(oversized))
    }
}

private func makeSessionHandleApp() async throws -> Application {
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
private func createSessionHandleUser(on database: any Database, username: String) async throws -> User {
    let user = User(
        username: username,
        email: "\(username)@example.com",
        passwordHash: "bcrypt-hash"
    )
    try await user.create(on: database)
    return user
}
