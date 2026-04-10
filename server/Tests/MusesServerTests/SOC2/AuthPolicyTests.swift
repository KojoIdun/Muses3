import XCTest
@testable import MusesServer

final class AuthPolicyTests: XCTestCase {
    func testIsTokenNotExpiredReturnsTrueForFutureExpiry() {
        let future = Date().addingTimeInterval(30)
        XCTAssertTrue(AuthPolicy.isTokenNotExpired(expiresAt: future))
    }

    func testIsTokenNotExpiredReturnsFalseForPastExpiry() {
        let past = Date().addingTimeInterval(-300)
        XCTAssertFalse(AuthPolicy.isTokenNotExpired(expiresAt: past))
    }

    func testEnforceNotExpiredThrowsUnauthorizedWhenExpired() {
        let past = Date().addingTimeInterval(-300)

        XCTAssertThrowsError(try AuthPolicy.enforceNotExpired(expiresAt: past)) { error in
            guard let abort = error as? Abort else {
                return XCTFail("Expected Abort")
            }
            XCTAssertEqual(abort.status, .unauthorized)
        }
    }

    func testRefreshFamilyLifetimeAllowsRecentIssuedAt() {
        let now = Date()
        let recent = now.addingTimeInterval(-60)

        XCTAssertTrue(
            AuthPolicy.isRefreshFamilyWithinAbsoluteLifetime(
                issuedAt: recent,
                now: now
            )
        )
    }

    func testRefreshFamilyLifetimeRejectsVeryOldIssuedAt() {
        let now = Date()
        let veryOld = now.addingTimeInterval(-(60 * 60 * 24 * 365))

        XCTAssertFalse(
            AuthPolicy.isRefreshFamilyWithinAbsoluteLifetime(
                issuedAt: veryOld,
                now: now
            )
        )
    }

    func testEnforceRefreshFamilyAbsoluteLifetimeThrowsUnauthorizedWhenExceeded() {
        let now = Date()
        let veryOld = now.addingTimeInterval(-(60 * 60 * 24 * 365))

        XCTAssertThrowsError(
            try AuthPolicy.enforceRefreshFamilyAbsoluteLifetime(
                issuedAt: veryOld,
                now: now
            )
        ) { error in
            guard let abort = error as? Abort else {
                return XCTFail("Expected Abort")
            }
            XCTAssertEqual(abort.status, .unauthorized)
        }
    }

    func testClockSkewAllowanceAcceptsNearPastBoundary() {
        let now = Date()
        let justExpired = now.addingTimeInterval(-60)

        // Default clock skew is 120 seconds, so this should still pass.
        XCTAssertNoThrow(
            try AuthPolicy.enforceNotExpired(
                expiresAt: justExpired,
                now: now
            )
        )
    }

    func testClockSkewAllowanceStillRejectsDistantPastBoundary() {
        let now = Date()
        let farExpired = now.addingTimeInterval(-600)

        XCTAssertThrowsError(
            try AuthPolicy.enforceNotExpired(
                expiresAt: farExpired,
                now: now
            )
        ) { error in
            guard let abort = error as? Abort else {
                return XCTFail("Expected Abort")
            }
            XCTAssertEqual(abort.status, .unauthorized)
        }
    }
}
