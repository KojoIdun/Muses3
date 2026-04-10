import XCTest
import Fluent
import FluentSQLiteDriver
import Vapor
@testable import MusesServer

final class RefreshTokenFormatValidationTests: XCTestCase {
    func testParseRefreshTokenAcceptsIssuedToken() {
        let token = TokenGenerator.issueRefreshToken()
        let parsed = TokenGenerator.parseRefreshToken(token)

        XCTAssertNotNil(parsed)
        XCTAssertEqual(parsed?.version, "rt_v1")
        XCTAssertEqual(parsed?.raw, token)
        XCTAssertFalse(parsed?.body.isEmpty ?? true)
    }

    func testParseRefreshTokenRejectsWrongPrefix() {
        let token = "rt_v2." + String(repeating: "a", count: 44)
        XCTAssertNil(TokenGenerator.parseRefreshToken(token))
    }

    func testParseRefreshTokenRejectsTooShortBody() {
        let token = "rt_v1.short"
        XCTAssertNil(TokenGenerator.parseRefreshToken(token))
    }

    func testParseRefreshTokenRejectsInvalidCharacters() {
        let token = "rt_v1." + String(repeating: "*", count: 44)
        XCTAssertNil(TokenGenerator.parseRefreshToken(token))
    }

    func testParseRefreshTokenRejectsExtraSeparators() {
        let token = "rt_v1.abcdef.ghi"
        XCTAssertNil(TokenGenerator.parseRefreshToken(token))
    }

    func testHashRefreshTokenRejectsInvalidFormat() {
        XCTAssertThrowsError(try TokenGenerator.hashRefreshToken("not-a-refresh-token")) { error in
            guard let abort = error as? Abort else {
                return XCTFail("Expected Abort")
            }
            XCTAssertEqual(abort.status, .badRequest)
            XCTAssertEqual(abort.reason, "Refresh token format is invalid")
        }
    }

    func testVerifyRefreshTokenRejectsInvalidFormatWithoutThrowing() throws {
        let token = TokenGenerator.issueRefreshToken()
        let hash = try TokenGenerator.hashRefreshToken(token)

        XCTAssertFalse(try TokenGenerator.verifyRefreshToken("not-a-refresh-token", matches: hash))
    }

    func testVerifyRefreshTokenAcceptsTrimmedValidToken() throws {
        let token = TokenGenerator.issueRefreshToken()
        let hash = try TokenGenerator.hashRefreshToken(token)

        let wrapped = "  \(token)  "
        XCTAssertTrue(try TokenGenerator.verifyRefreshToken(wrapped, matches: hash))
    }

    func testFindActiveMatchReturnsNilForInvalidFormatWithoutDBScanEffects() async throws {
        let app = try await makeRefreshFormatApp()
        defer { app.shutdown() }

        let user = try await createRefreshFormatUser(on: app.db, username: "format-scan")
        let request = Request(application: app, on: app.eventLoopGroup.next())

        _ = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(user.id),
            expiresAt: Date().addingTimeInterval(3600),
            req: request
        )

        let match = try await RefreshTokenFamilyStore.findActiveMatch(
            refreshToken: "session-token-legacy",
            req: request
        )

        XCTAssertNil(match)

        let rows = try await RefreshTokenFamily.query(on: app.db).all()
        XCTAssertEqual(rows.count, 1)
        XCTAssertNil(rows[0].revokedAt)
        XCTAssertNil(rows[0].reuseDetectedAt)
    }

    func testFindActiveMatchHandlesWhitespaceAroundValidToken() async throws {
        let app = try await makeRefreshFormatApp()
        defer { app.shutdown() }

        let user = try await createRefreshFormatUser(on: app.db, username: "format-trim")
        let request = Request(application: app, on: app.eventLoopGroup.next())

        let issued = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(user.id),
            expiresAt: Date().addingTimeInterval(3600),
            req: request
        )

        let wrapped = "  \(issued.plaintextToken)  "
        let match = try await RefreshTokenFamilyStore.findActiveMatch(
            refreshToken: wrapped,
            req: request
        )

        XCTAssertNotNil(match)
        XCTAssertEqual(match?.familyID, issued.familyID)
    }

    func testFindActiveMatchRejectsWrongPrefixEvenIfLengthLooksValid() async throws {
        let app = try await makeRefreshFormatApp()
        defer { app.shutdown() }

        let user = try await createRefreshFormatUser(on: app.db, username: "format-prefix")
        let request = Request(application: app, on: app.eventLoopGroup.next())

        _ = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(user.id),
            expiresAt: Date().addingTimeInterval(3600),
            req: request
        )

        let fake = "rt_v2." + String(repeating: "a", count: 44)
        let match = try await RefreshTokenFamilyStore.findActiveMatch(refreshToken: fake, req: request)
        XCTAssertNil(match)
    }

    func testFindActiveMatchRejectsBodyWithNonBase64URLCharacters() async throws {
        let app = try await makeRefreshFormatApp()
        defer { app.shutdown() }

        let user = try await createRefreshFormatUser(on: app.db, username: "format-chars")
        let request = Request(application: app, on: app.eventLoopGroup.next())

        _ = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(user.id),
            expiresAt: Date().addingTimeInterval(3600),
            req: request
        )

        let fake = "rt_v1." + String(repeating: "$", count: 44)
        let match = try await RefreshTokenFamilyStore.findActiveMatch(refreshToken: fake, req: request)
        XCTAssertNil(match)
    }

    func testIssuedTokensAlwaysParseSuccessfullyAcrossMultipleSamples() {
        for _ in 0..<25 {
            let token = TokenGenerator.issueRefreshToken()
            let parsed = TokenGenerator.parseRefreshToken(token)
            XCTAssertNotNil(parsed)
            XCTAssertEqual(parsed?.raw, token)
            XCTAssertEqual(parsed?.version, "rt_v1")
        }
    }
}

private func makeRefreshFormatApp() async throws -> Application {
    let app = Application(.testing)
    app.databases.use(.sqlite(.memory), as: .sqlite)
    app.migrations.add(CreateUser())
    app.migrations.add(CreateRefreshTokenFamily())
    try await app.autoMigrate()
    return app
}

@discardableResult
private func createRefreshFormatUser(on database: any Database, username: String) async throws -> User {
    let user = User(
        username: username,
        email: "\(username)@example.com",
        passwordHash: "bcrypt-hash"
    )
    try await user.create(on: database)
    return user
}
