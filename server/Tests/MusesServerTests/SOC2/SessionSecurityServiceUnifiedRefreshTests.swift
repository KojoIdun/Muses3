import XCTest
import Fluent
import FluentSQLiteDriver
@testable import MusesServer

final class SessionSecurityServiceUnifiedRefreshTests: XCTestCase {
    func testRotateSessionTokensStillSupportsLegacySessionTokenFlow() async throws {
        let app = try await makeUnifiedRefreshApp()
        defer { app.shutdown() }

        let user = try await createUnifiedUser(on: app.db, username: "legacy-flow")
        let legacySession = try await createUnifiedSession(
            userID: try XCTUnwrap(user.id),
            token: "legacy-refresh-token",
            expiresAt: Date().addingTimeInterval(3600),
            on: app.db
        )

        let request = Request(application: app, on: app.eventLoopGroup.next())
        let response = try await SessionSecurityService.rotateSessionTokens(
            refreshToken: "legacy-refresh-token",
            req: request
        )

        XCTAssertFalse(response.accessToken.isEmpty)
        XCTAssertFalse(response.refreshToken.isEmpty)
        XCTAssertNotEqual(response.refreshToken, "legacy-refresh-token")

        let reloadedLegacy = try await Session.find(try XCTUnwrap(legacySession.id), on: app.db)
        XCTAssertNotNil(reloadedLegacy?.revokedAt)
        XCTAssertEqual(reloadedLegacy?.revokedReason, "refresh_rotated")
    }

    func testRotateSessionTokensFallsBackToRefreshFamilyPathWhenNoLegacySessionMatch() async throws {
        let app = try await makeUnifiedRefreshApp()
        defer { app.shutdown() }

        let user = try await createUnifiedUser(on: app.db, username: "family-fallback")
        let request = Request(application: app, on: app.eventLoopGroup.next())

        let issued = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(user.id),
            familyID: UUID(),
            expiresAt: Date().addingTimeInterval(3600),
            req: request
        )

        let response = try await SessionSecurityService.rotateSessionTokens(
            refreshToken: issued.plaintextToken,
            req: request
        )

        XCTAssertFalse(response.accessToken.isEmpty)
        XCTAssertFalse(response.refreshToken.isEmpty)
        XCTAssertNotEqual(response.refreshToken, issued.plaintextToken)

        let familyRows = try await RefreshTokenFamily.query(on: app.db)
            .filter(\.$familyID == issued.familyID)
            .all()
        XCTAssertEqual(familyRows.count, 2)
        XCTAssertEqual(familyRows.filter { $0.revokedAt == nil }.count, 1)
    }

    func testRotateSessionTokensWithFamilyTokenRejectsReplayOfAlreadyRotatedToken() async throws {
        let app = try await makeUnifiedRefreshApp()
        defer { app.shutdown() }

        let user = try await createUnifiedUser(on: app.db, username: "family-replay")
        let request = Request(application: app, on: app.eventLoopGroup.next())

        let issued = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(user.id),
            familyID: UUID(),
            expiresAt: Date().addingTimeInterval(3600),
            req: request
        )

        _ = try await SessionSecurityService.rotateSessionTokens(
            refreshToken: issued.plaintextToken,
            req: request
        )

        do {
            _ = try await SessionSecurityService.rotateSessionTokens(
                refreshToken: issued.plaintextToken,
                req: request
            )
            XCTFail("Expected replayed refresh-family token to fail")
        } catch let abort as Abort {
            XCTAssertEqual(abort.status, .unauthorized)
        }

        let familyRows = try await RefreshTokenFamily.query(on: app.db)
            .filter(\.$familyID == issued.familyID)
            .all()
        XCTAssertTrue(familyRows.contains { $0.reuseDetectedAt != nil })
    }

    func testRotateSessionTokensRejectsUnknownTokenAcrossBothPaths() async throws {
        let app = try await makeUnifiedRefreshApp()
        defer { app.shutdown() }

        let request = Request(application: app, on: app.eventLoopGroup.next())

        do {
            _ = try await SessionSecurityService.rotateSessionTokens(
                refreshToken: "rt_v1.unknown-token",
                req: request
            )
            XCTFail("Expected unknown token to be rejected")
        } catch let abort as Abort {
            XCTAssertEqual(abort.status, .unauthorized)
        }
    }

    func testRotateSessionTokensRejectsWhitespaceTokenAcrossBothPaths() async throws {
        let app = try await makeUnifiedRefreshApp()
        defer { app.shutdown() }

        let request = Request(application: app, on: app.eventLoopGroup.next())

        do {
            _ = try await SessionSecurityService.rotateSessionTokens(
                refreshToken: "   ",
                req: request
            )
            XCTFail("Expected whitespace token to be rejected")
        } catch let abort as Abort {
            XCTAssertEqual(abort.status, .badRequest)
        }
    }

    func testRotateSessionTokensPrefersLegacyPathWhenBothLegacyAndFamilyExist() async throws {
        let app = try await makeUnifiedRefreshApp()
        defer { app.shutdown() }

        let user = try await createUnifiedUser(on: app.db, username: "prefer-legacy")
        let request = Request(application: app, on: app.eventLoopGroup.next())

        let sharedToken = "shared-refresh-token"
        let legacySession = try await createUnifiedSession(
            userID: try XCTUnwrap(user.id),
            token: sharedToken,
            expiresAt: Date().addingTimeInterval(3600),
            on: app.db
        )

        let familyHash = try TokenGenerator.hashRefreshToken(sharedToken)
        let familyRow = RefreshTokenFamily(
            userID: try XCTUnwrap(user.id),
            familyID: UUID(),
            tokenHash: familyHash,
            issuedAt: Date(),
            expiresAt: Date().addingTimeInterval(3600)
        )
        try await familyRow.save(on: app.db)

        _ = try await SessionSecurityService.rotateSessionTokens(
            refreshToken: sharedToken,
            req: request
        )

        let reloadedLegacy = try await Session.find(try XCTUnwrap(legacySession.id), on: app.db)
        XCTAssertNotNil(reloadedLegacy?.revokedAt)
        XCTAssertEqual(reloadedLegacy?.revokedReason, "refresh_rotated")

        let untouchedFamily = try await RefreshTokenFamily.find(try XCTUnwrap(familyRow.id), on: app.db)
        XCTAssertNil(untouchedFamily?.revokedAt)
    }
}

private func makeUnifiedRefreshApp() async throws -> Application {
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
private func createUnifiedUser(on database: any Database, username: String) async throws -> User {
    let user = User(
        username: username,
        email: "\(username)@example.com",
        passwordHash: "bcrypt-hash"
    )
    try await user.create(on: database)
    return user
}

@discardableResult
private func createUnifiedSession(userID: UUID, token: String, expiresAt: Date, on database: any Database) async throws -> Session {
    let session = Session(
        userID: userID,
        token: token,
        expiresAt: expiresAt
    )
    try await session.create(on: database)
    return session
}
