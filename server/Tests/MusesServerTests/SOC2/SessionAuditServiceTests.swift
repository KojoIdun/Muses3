import XCTest
@testable import MusesServer

final class SessionAuditServiceTests: XCTestCase {
    func testNormalizeMetadataSanitizesKeysAndValues() {
        let input: [String: String] = [
            " Path Value ": "   /auth/login   ",
            "USER AGENT": String(repeating: "a", count: 500),
            "": "ignore",
            "   ": "ignore2"
        ]

        let normalized = SessionAuditService.normalizeMetadata(input)

        XCTAssertEqual(normalized["path_value"], "/auth/login")
        XCTAssertEqual(normalized["user_agent"]?.count, 256)
        XCTAssertNil(normalized[""])
        XCTAssertNil(normalized["   "])
    }

    func testNormalizeMetadataTruncatesLongKeys() {
        let longKey = String(repeating: "K", count: 120)
        let input: [String: String] = [longKey: "value"]

        let normalized = SessionAuditService.normalizeMetadata(input)

        XCTAssertEqual(normalized.count, 1)
        let resultingKey = normalized.keys.first ?? ""
        XCTAssertLessThanOrEqual(resultingKey.count, 64)
        XCTAssertEqual(normalized[resultingKey], "value")
    }

    func testNormalizeMetadataPreservesReasonablePairs() {
        let input: [String: String] = [
            "reason": "concurrent_session_limit",
            "max_sessions": "5"
        ]

        let normalized = SessionAuditService.normalizeMetadata(input)

        XCTAssertEqual(normalized["reason"], "concurrent_session_limit")
        XCTAssertEqual(normalized["max_sessions"], "5")
    }
}
