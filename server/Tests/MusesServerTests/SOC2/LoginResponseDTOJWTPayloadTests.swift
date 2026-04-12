import XCTest
import Foundation
@testable import MusesServer

final class LoginResponseDTOJWTPayloadTests: XCTestCase {
    func testAuthenticatedResponseEncodesJWTPayloadWithoutLegacyTokenFields() throws {
        let response = LoginResponseDTO(
            userId: UUID(),
            accessToken: "jwt-access-token",
            accessTokenExpiresAt: Date(timeIntervalSince1970: 1_900_000_000),
            refreshToken: "rt_v1.abc123",
            refreshTokenExpiresAt: Date(timeIntervalSince1970: 1_900_003_600),
            verificationRequired: false,
            verificationType: nil,
            verificationExpiresAt: nil,
            verificationResendAvailableAt: nil,
            availableVerificationTypes: nil
        )

        let data = try JSONEncoder().encode(response)
        let payload = try XCTUnwrap(
            try JSONSerialization.jsonObject(with: data) as? [String: Any]
        )

        XCTAssertEqual(payload["accessToken"] as? String, "jwt-access-token")
        XCTAssertEqual(payload["refreshToken"] as? String, "rt_v1.abc123")
        XCTAssertNotNil(payload["accessTokenExpiresAt"])
        XCTAssertNotNil(payload["refreshTokenExpiresAt"])
        XCTAssertNil(payload["token"], "Legacy token field should not be present")
        XCTAssertNil(payload["expiresAt"], "Legacy expiresAt field should not be present")
    }

    func testVerificationRequiredResponseKeepsJWTFieldsNilAndEncodesVerificationMetadata() throws {
        let response = LoginResponseDTO(
            userId: UUID(),
            verificationRequired: true,
            verificationType: "email",
            verificationExpiresAt: Date(timeIntervalSince1970: 1_900_000_120),
            verificationResendAvailableAt: Date(timeIntervalSince1970: 1_900_000_060),
            availableVerificationTypes: ["email"]
        )

        let data = try JSONEncoder().encode(response)
        let payload = try XCTUnwrap(
            try JSONSerialization.jsonObject(with: data) as? [String: Any]
        )

        XCTAssertEqual(payload["verificationRequired"] as? Bool, true)
        XCTAssertEqual(payload["verificationType"] as? String, "email")
        XCTAssertEqual(payload["availableVerificationTypes"] as? [String], ["email"])
        XCTAssertTrue(payload.keys.contains("accessToken"))
        XCTAssertTrue(payload.keys.contains("accessTokenExpiresAt"))
        XCTAssertTrue(payload.keys.contains("refreshToken"))
        XCTAssertTrue(payload.keys.contains("refreshTokenExpiresAt"))
        XCTAssertNil(payload["accessToken"])
        XCTAssertNil(payload["accessTokenExpiresAt"])
        XCTAssertNil(payload["refreshToken"])
        XCTAssertNil(payload["refreshTokenExpiresAt"])
        XCTAssertNil(payload["token"], "Legacy token key must remain removed")
        XCTAssertNil(payload["expiresAt"], "Legacy expiry key must remain removed")
    }
}
