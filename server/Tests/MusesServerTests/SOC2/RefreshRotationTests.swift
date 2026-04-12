import XCTest
import Fluent
import FluentSQLiteDriver
@testable import MusesServer

final class RefreshRotationTests: XCTestCase {
    func testRotateSessionTokensWithInvalidRefreshTokenReturnsUnauthorizedAndDoesNotMutateSessions() async throws {
        let app = try await makeTestApp()
        defer { app.shutdown() }

        let user = try await createUser(on: app.db)
        let activeSession = try await createSession(userID: try XCTUnwrap(user.id), token: "known-refresh-token", on: app.db)
        let initialSessionCount = try await Session.query(on: app.db).count()

        let request = Request(application: app, on: app.eventLoopGroup.next())

        do {
            _ = try await SessionSecurityService.rotateAuthTokenBundle(
                refreshToken: "not-a-real-token",
                req: request
            )
            XCTFail("Expected rotateAuthTokenBundle to throw unauthorized for unknown refresh token")
        } catch let abort as Abort {
            XCTAssertEqual(abort.status, .unauthorized)
        }

        let finalSessionCount = try await Session.query(on: app.db).count()
        XCTAssertEqual(finalSessionCount, initialSessionCount, "Invalid refresh token must not create or revoke sessions")

        let reloadedActiveSession = try await Session.find(try XCTUnwrap(activeSession.id), on: app.db)
        XCTAssertNotNil(reloadedActiveSession)
        XCTAssertNil(reloadedActiveSession?.revokedAt, "Invalid refresh token must not revoke an existing unrelated session")
        XCTAssertNil(reloadedActiveSession?.revokedReason)
    }

    func testRotateSessionTokensWithEmptyRefreshTokenReturnsBadRequestAndDoesNotMutateSessions() async throws {
        let app = try await makeTestApp()
        defer { app.shutdown() }

        let user = try await createUser(on: app.db)
        _ = try await createSession(userID: try XCTUnwrap(user.id), token: "existing-refresh-token", on: app.db)
        let initialSessionCount = try await Session.query(on: app.db).count()

        let request = Request(application: app, on: app.eventLoopGroup.next())

        do {
            _ = try await SessionSecurityService.rotateAuthTokenBundle(
                refreshToken: "   ",
                req: request
            )
            XCTFail("Expected rotateAuthTokenBundle to throw bad request for empty refresh token")
        } catch let abort as Abort {
            XCTAssertEqual(abort.status, .badRequest)
        }

        let finalSessionCount = try await Session.query(on: app.db).count()
        XCTAssertEqual(finalSessionCount, initialSessionCount, "Empty refresh token must not create or revoke sessions")

        let allSessions = try await Session.query(on: app.db).all()
        XCTAssertTrue(allSessions.allSatisfy { $0.revokedAt == nil && $0.revokedReason == nil })
    }
}

private func makeTestApp() async throws -> Application {
    let app = Application(.testing)
    app.databases.use(.sqlite(.memory), as: .sqlite)
    app.migrations.add(CreateUser())
    app.migrations.add(CreateSession())
    app.migrations.add(AddSessionSecurityColumns())
    try await app.autoMigrate()
    return app
}

@discardableResult
private func createUser(on database: any Database) async throws -> User {
    let user = User(
        username: "refresh-rotation-user",
        email: "refresh-rotation@example.com",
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
