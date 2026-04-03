import XCTest
@testable import MusesServer

final class SessionAuditEventTests: XCTestCase {
    func testAllEventTypesAreValid() {
        for event in SessionAuditEvent.allEventTypes {
            XCTAssertTrue(SessionAuditEvent.isValid(event.rawValue))
            XCTAssertFalse(event.description.isEmpty)
        }
    }

    func testCSVListContainsKnownEvents() {
        let csv = SessionAuditEvent.csvList()
        XCTAssertTrue(csv.contains("session.issued"))
        XCTAssertTrue(csv.contains("session.authenticated"))
        XCTAssertTrue(csv.contains("session.revoked.concurrent_limit"))
        XCTAssertTrue(csv.contains("session.revoked.user_request"))
    }
}
