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

    func testCurrentSessionTokenExtraction() {
        let app = Application(.testing)
        defer { app.shutdown() }

        let request = Request(application: app, on: app.eventLoopGroup.next())
        request.headers.bearerAuthorization = BearerAuthorization(token: "abc123")

        XCTAssertEqual(SessionSecurityService.currentSessionToken(from: request), "abc123")
    }
}
