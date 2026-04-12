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
        XCTAssertEqual(current.sessionID, sessionID)
    }

    func testRotateSessionTokensRejectsEmptyRefreshToken() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        let request = Request(application: app, on: app.eventLoopGroup.next())
        await XCTAssertThrowsErrorAsync(
            try await SessionSecurityService.rotateAuthTokenBundle(refreshToken: "   ", req: request)
        )
    }

    func testLogoutCurrentSessionRejectsWhenMissingCurrentSessionID() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        let request = Request(application: app, on: app.eventLoopGroup.next())
        do {
            _ = try await SessionSecurityService.logoutCurrentSession(
                userID: UUID(),
                currentSessionID: nil,
                req: request
            )
            XCTFail("Expected missing JWT session id to be rejected")
        } catch let abort as Abort {
            XCTAssertEqual(abort.status, .unauthorized)
        }
    }

    func testRevokeOtherSessionsRejectsWhenMissingCurrentSessionID() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        let request = Request(application: app, on: app.eventLoopGroup.next())
        do {
            _ = try await SessionSecurityService.revokeOtherSessions(
                userID: UUID(),
                currentSessionID: nil,
                reason: "user_requested_revoke_others",
                req: request
            )
            XCTFail("Expected missing JWT session id to be rejected")
        } catch let abort as Abort {
            XCTAssertEqual(abort.status, .unauthorized)
        }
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
