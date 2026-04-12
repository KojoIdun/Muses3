import Foundation
import XCTest
import XCTVapor
@testable import MusesServer

final class JWTAccessTokenFailureCodeTelemetryTests: XCTestCase {
    private struct ProbeResponse: Content {
        let isAuthenticated: Bool
        let actorType: String
        let jwtFailureKind: String?
        let jwtFailureCode: String?
        let jwtFailureMode: String?
    }

    private func makeApp(middleware: JWTAccessTokenAuthMiddleware) -> Application {
        let app = Application(.testing)
        app.middleware.use(middleware)
        app.get("probe") { req -> ProbeResponse in
            ProbeResponse(
                isAuthenticated: req.authenticatedActor.isAuthenticated,
                actorType: req.authenticatedActor.type,
                jwtFailureKind: req.loggingContext.metadata["jwt_validation_failure_kind"],
                jwtFailureCode: req.loggingContext.metadata["jwt_validation_failure_code"],
                jwtFailureMode: req.loggingContext.metadata["jwt_bearer_failure_mode"]
            )
        }
        return app
    }

    func testTokenOnlyModeUsesNotYetValidFailureCodeForFutureIAT() async throws {
        let config = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "future-secret"
        )
        let token = try JWTManager.issueAccessToken(
            userID: UUID(),
            sessionID: UUID(),
            scope: ["auth:full"],
            now: Date(timeIntervalSince1970: 1_700_000_180),
            config: config
        )
        let app = makeApp(
            middleware: JWTAccessTokenAuthMiddleware(
                config: config,
                allowedClockSkewSeconds: 0,
                bearerValidationFailureMode: .unauthorizedTokenOnly
            )
        )
        defer { app.shutdown() }

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: token)
        }, afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            let payload = try response.content.decode(ProbeResponse.self)
            XCTAssertFalse(payload.isAuthenticated)
            XCTAssertEqual(payload.actorType, "anonymous")
            XCTAssertEqual(payload.jwtFailureKind, "token_timing")
            XCTAssertEqual(payload.jwtFailureCode, "not_yet_valid")
            XCTAssertEqual(payload.jwtFailureMode, "unauthorized_token_only")
        })
    }

    func testTokenOnlyModeUsesAudienceMismatchFailureCode() async throws {
        let issueConfig = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "aud-a",
            accessTokenTTLSeconds: 900,
            signingSecret: "audience-secret"
        )
        let validateConfig = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "aud-b",
            accessTokenTTLSeconds: 900,
            signingSecret: "audience-secret"
        )
        let token = try JWTManager.issueAccessToken(
            userID: UUID(),
            sessionID: UUID(),
            scope: ["auth:full"],
            config: issueConfig
        )
        let app = makeApp(
            middleware: JWTAccessTokenAuthMiddleware(
                config: validateConfig,
                bearerValidationFailureMode: .unauthorizedTokenOnly
            )
        )
        defer { app.shutdown() }

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: token)
        }, afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            let payload = try response.content.decode(ProbeResponse.self)
            XCTAssertFalse(payload.isAuthenticated)
            XCTAssertEqual(payload.jwtFailureKind, "token_claims")
            XCTAssertEqual(payload.jwtFailureCode, "audience_mismatch")
            XCTAssertEqual(payload.jwtFailureMode, "unauthorized_token_only")
        })
    }

    func testUnauthorizedModeStillLogsFailureCodeBeforeRejecting() async throws {
        let config = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "strict-secret"
        )
        let app = makeApp(
            middleware: JWTAccessTokenAuthMiddleware(
                config: config,
                bearerValidationFailureMode: .unauthorized
            )
        )
        defer { app.shutdown() }

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: "broken")
        }, afterResponse: { response async throws in
            XCTAssertEqual(response.status, .unauthorized)
        })
    }

    func testPassthroughModeUsesUnknownErrorCodeForNonJWTErrorShape() async throws {
        let config = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "passthrough-secret"
        )
        let app = makeApp(middleware: JWTAccessTokenAuthMiddleware(config: config, bearerValidationFailureMode: .passthrough))
        defer { app.shutdown() }

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: "x")
        }, afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            let payload = try response.content.decode(ProbeResponse.self)
            XCTAssertFalse(payload.isAuthenticated)
            XCTAssertEqual(payload.jwtFailureCode, "malformed_token")
            XCTAssertEqual(payload.jwtFailureKind, "token_integrity")
            XCTAssertEqual(payload.jwtFailureMode, "passthrough")
        })
    }

    func testInvalidConfigurationLogsSpecificConfigFailureCode() async throws {
        let goodConfig = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "good-secret",
            signingKeyID: "kid-active"
        )
        let badConfig = JWTManager.Configuration(
            issuer: goodConfig.issuer,
            audience: goodConfig.audience,
            accessTokenTTLSeconds: goodConfig.accessTokenTTLSeconds,
            signingSecret: goodConfig.signingSecret,
            signingKeyID: goodConfig.signingKeyID,
            previousSecretsByKeyID: ["kid-old": "   "]
        )
        let token = try JWTManager.issueAccessToken(
            userID: UUID(),
            sessionID: UUID(),
            scope: ["auth:full"],
            config: goodConfig
        )
        let app = makeApp(
            middleware: JWTAccessTokenAuthMiddleware(
                config: badConfig,
                bearerValidationFailureMode: .unauthorizedTokenOnly
            )
        )
        defer { app.shutdown() }

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: token)
        }, afterResponse: { response async throws in
            XCTAssertEqual(response.status, .unauthorized)
        })
    }
}
