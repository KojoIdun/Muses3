import Foundation
import XCTest
import Logging
@testable import MusesServer

final class JWTConfigurationValidationTests: XCTestCase {
    func testIssueAccessTokenRejectsBlankSigningSecret() {
        let config = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "   ",
            signingKeyID: "kid-active"
        )

        XCTAssertThrowsError(
            try JWTManager.issueAccessToken(
                userID: UUID(),
                sessionID: UUID(),
                scope: ["auth:full"],
                config: config
            )
        ) { error in
            guard case JWTManager.ValidationError.invalidSigningSecret = error else {
                return XCTFail("Expected invalidSigningSecret, got \(error)")
            }
        }
    }

    func testValidateAccessTokenRejectsBlankSigningSecretConfiguration() throws {
        let validConfig = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "active-secret",
            signingKeyID: "kid-active"
        )
        let token = try JWTManager.issueAccessToken(
            userID: UUID(),
            sessionID: UUID(),
            scope: ["auth:full"],
            config: validConfig
        )

        let invalidConfig = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: " ",
            signingKeyID: "kid-active"
        )

        XCTAssertThrowsError(
            try JWTManager.validateAccessToken(
                token,
                now: Date(timeIntervalSince1970: 1_700_000_001),
                config: invalidConfig
            )
        ) { error in
            guard case JWTManager.ValidationError.invalidSigningSecret = error else {
                return XCTFail("Expected invalidSigningSecret, got \(error)")
            }
        }
    }

    func testValidateAccessTokenAcceptsTrimmedPreviousKeyIDAndSecret() throws {
        let legacyConfig = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "legacy-secret",
            signingKeyID: "kid-old"
        )

        let token = try JWTManager.issueAccessToken(
            userID: UUID(uuidString: "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa")!,
            sessionID: UUID(uuidString: "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb")!,
            scope: ["auth:read"],
            now: Date(timeIntervalSince1970: 1_700_000_000),
            config: legacyConfig
        )

        let validatingConfig = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "active-secret",
            signingKeyID: "kid-active",
            previousSecretsByKeyID: ["  kid-old  ": "  legacy-secret  "]
        )

        let claims = try JWTManager.validateAccessToken(
            token,
            now: Date(timeIntervalSince1970: 1_700_000_010),
            config: validatingConfig
        )

        XCTAssertEqual(claims.sub, "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa")
        XCTAssertEqual(claims.sid, "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb")
    }

    func testIssueAccessTokenRejectsInvalidPreviousKeyIDInConfiguration() {
        let invalidPreviousConfig = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "active-secret",
            signingKeyID: "kid-active",
            previousSecretsByKeyID: ["kid invalid": "legacy-secret"]
        )

        XCTAssertThrowsError(
            try JWTManager.issueAccessToken(
                userID: UUID(),
                sessionID: UUID(),
                scope: ["auth:full"],
                config: invalidPreviousConfig
            )
        ) { error in
            guard case JWTManager.ValidationError.invalidPreviousKeyID = error else {
                return XCTFail("Expected invalidPreviousKeyID, got \(error)")
            }
        }
    }

    func testValidateAccessTokenRejectsBlankPreviousSecretInConfiguration() throws {
        let validConfig = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "active-secret",
            signingKeyID: "kid-active"
        )
        let token = try JWTManager.issueAccessToken(
            userID: UUID(),
            sessionID: UUID(),
            scope: ["auth:full"],
            now: Date(timeIntervalSince1970: 1_700_000_000),
            config: validConfig
        )

        let invalidConfig = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "active-secret",
            signingKeyID: "kid-active",
            previousSecretsByKeyID: ["kid-old": "   "]
        )

        XCTAssertThrowsError(try JWTManager.validateAccessToken(token, config: invalidConfig)) { error in
            guard case JWTManager.ValidationError.invalidPreviousSigningSecret = error else {
                return XCTFail("Expected invalidPreviousSigningSecret, got \(error)")
            }
        }
    }

    func testValidateAccessTokenSkipsPreviousKeyThatDuplicatesActiveKeyID() throws {
        let config = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "active-secret",
            signingKeyID: "kid-active",
            previousSecretsByKeyID: ["kid-active": "legacy-secret"]
        )

        let token = try JWTManager.issueAccessToken(
            userID: UUID(),
            sessionID: UUID(),
            scope: ["auth:full"],
            now: Date(timeIntervalSince1970: 1_700_000_000),
            config: config
        )

        let claims = try JWTManager.validateAccessToken(
            token,
            now: Date(timeIntervalSince1970: 1_700_000_050),
            config: config
        )
        XCTAssertEqual(claims.aud, "muses-ios")
    }

    func testStartupValidationWarnModeDoesNotThrowForInvalidConfig() {
        let logger = Logger(label: "jwt.startup.warn")
        let invalidConfig = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "   ",
            signingKeyID: "kid-active"
        )

        XCTAssertNoThrow(
            try JWTManager.validateConfigurationAtStartup(
                mode: .warn,
                logger: logger,
                config: invalidConfig
            )
        )
    }

    func testStartupValidationOffModeSkipsValidationEvenIfInvalid() {
        let logger = Logger(label: "jwt.startup.off")
        let invalidConfig = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "   ",
            signingKeyID: "kid-active"
        )

        XCTAssertNoThrow(
            try JWTManager.validateConfigurationAtStartup(
                mode: .off,
                logger: logger,
                config: invalidConfig
            )
        )
    }

    func testStartupValidationFailModeThrowsForInvalidSigningSecret() {
        let logger = Logger(label: "jwt.startup.fail.secret")
        let invalidConfig = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: " ",
            signingKeyID: "kid-active"
        )

        XCTAssertThrowsError(
            try JWTManager.validateConfigurationAtStartup(
                mode: .fail,
                logger: logger,
                config: invalidConfig
            )
        ) { error in
            guard case JWTManager.ValidationError.invalidSigningSecret = error else {
                return XCTFail("Expected invalidSigningSecret, got \(error)")
            }
        }
    }

    func testStartupValidationFailModeThrowsForInvalidPreviousKeyID() {
        let logger = Logger(label: "jwt.startup.fail.previous-kid")
        let invalidConfig = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "active-secret",
            signingKeyID: "kid-active",
            previousSecretsByKeyID: ["bad key": "legacy-secret"]
        )

        XCTAssertThrowsError(
            try JWTManager.validateConfigurationAtStartup(
                mode: .fail,
                logger: logger,
                config: invalidConfig
            )
        ) { error in
            guard case JWTManager.ValidationError.invalidPreviousKeyID = error else {
                return XCTFail("Expected invalidPreviousKeyID, got \(error)")
            }
        }
    }

    func testStartupValidationFailModeThrowsForInvalidPreviousSigningSecret() {
        let logger = Logger(label: "jwt.startup.fail.previous-secret")
        let invalidConfig = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "active-secret",
            signingKeyID: "kid-active",
            previousSecretsByKeyID: ["kid-old": "   "]
        )

        XCTAssertThrowsError(
            try JWTManager.validateConfigurationAtStartup(
                mode: .fail,
                logger: logger,
                config: invalidConfig
            )
        ) { error in
            guard case JWTManager.ValidationError.invalidPreviousSigningSecret = error else {
                return XCTFail("Expected invalidPreviousSigningSecret, got \(error)")
            }
        }
    }

    func testStartupValidationModesAcceptValidConfig() {
        let logger = Logger(label: "jwt.startup.valid")
        let validConfig = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "active-secret",
            signingKeyID: "kid-active",
            previousSecretsByKeyID: ["kid-old": "legacy-secret"]
        )

        XCTAssertNoThrow(
            try JWTManager.validateConfigurationAtStartup(
                mode: .warn,
                logger: logger,
                config: validConfig
            )
        )
        XCTAssertNoThrow(
            try JWTManager.validateConfigurationAtStartup(
                mode: .fail,
                logger: logger,
                config: validConfig
            )
        )
    }
}
