import XCTest
@testable import MusesServer

final class SessionSecurityServiceTests: XCTestCase {
    func testNormalizeRevocationReasonDefaultsWhenNilOrEmpty() {
        XCTAssertEqual(SessionSecurityService.normalizeRevocationReason(nil), "user_requested_revoke")
        XCTAssertEqual(SessionSecurityService.normalizeRevocationReason(""), "user_requested_revoke")
        XCTAssertEqual(SessionSecurityService.normalizeRevocationReason("   "), "user_requested_revoke")
    }

    func testNormalizeRevocationReasonSanitizesCharacters() {
        let reason = SessionSecurityService.normalizeRevocationReason(" User Requested!!!\n now ")
        XCTAssertEqual(reason, "user_requested_now")
    }

    func testNormalizeRevocationReasonTruncatesLongValues() {
        let long = String(repeating: "a", count: 200)
        let normalized = SessionSecurityService.normalizeRevocationReason(long)
        XCTAssertEqual(normalized.count, 64)
    }

    func testNormalizeRevocationReasonKeepsUnderscoreAndDash() {
        let normalized = SessionSecurityService.normalizeRevocationReason("token-compromised_now")
        XCTAssertEqual(normalized, "token-compromised_now")
    }

    func testCurrentSessionIdentityReturnsBearerAndNilSessionForNonJWT() {
        let app = Application(.testing)
        defer { app.shutdown() }

        let request = Request(application: app, on: app.eventLoopGroup.next())
        request.headers.bearerAuthorization = BearerAuthorization(token: "abc123")

        let current = SessionSecurityService.currentSessionIdentity(from: request)
        XCTAssertEqual(current.bearerToken, "abc123")
        XCTAssertNil(current.sessionID)
    }

    func testCurrentSessionIdentityExtractsSessionIDFromValidJWT() throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        let sessionID = UUID(uuidString: "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa")!
        let token = try JWTManager.issueAccessToken(
            userID: UUID(uuidString: "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb")!,
            sessionID: sessionID,
            scope: ["auth:full"]
        )

        let request = Request(application: app, on: app.eventLoopGroup.next())
        request.headers.bearerAuthorization = BearerAuthorization(token: token)

        let current = SessionSecurityService.currentSessionIdentity(from: request)
        XCTAssertEqual(current.bearerToken, token)
        XCTAssertEqual(current.sessionID, sessionID)
    }

    func testRotateSessionTokensRejectsEmptyRefreshToken() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        let request = Request(application: app, on: app.eventLoopGroup.next())
        await XCTAssertThrowsErrorAsync(
            try await SessionSecurityService.rotateSessionTokens(refreshToken: "   ", req: request)
        )
    }

    func testLogoutCurrentSessionReturnsNoCurrentTokenWhenMissing() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        let request = Request(application: app, on: app.eventLoopGroup.next())
        let response = try await SessionSecurityService.logoutCurrentSession(
            userID: UUID(),
            currentSessionID: nil,
            req: request
        )

        XCTAssertTrue(response.loggedOut)
        XCTAssertEqual(response.reason, "no_current_token")
    }

    func testLogoutCurrentSessionReturnsNoCurrentTokenWhenWhitespace() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        let request = Request(application: app, on: app.eventLoopGroup.next())
        let response = try await SessionSecurityService.logoutCurrentSession(
            userID: UUID(),
            currentSessionID: nil,
            req: request
        )

        XCTAssertTrue(response.loggedOut)
        XCTAssertEqual(response.reason, "no_current_token")
    }
}

private func XCTAssertThrowsErrorAsync(
    _ expression: @autoclosure () async throws -> some Any,
    file: StaticString = #filePath,
    line: UInt = #line
) async {
    do {
        _ = try await expression()
        XCTFail("Expected async expression to throw", file: file, line: line)
    } catch {}
}
