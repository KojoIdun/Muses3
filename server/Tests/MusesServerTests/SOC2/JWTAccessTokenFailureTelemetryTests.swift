import Foundation
import XCTest
import XCTVapor
import Crypto
@testable import MusesServer

final class JWTAccessTokenFailureTelemetryTests: XCTestCase {
    private struct TelemetryProbeResponse: Content {
        let isAuthenticated: Bool
        let actorType: String
        let source: String?
        let jwtFailureKind: String?
        let jwtFailureCode: String?
        let jwtFailureMode: String?
    }

    private func makeApp(middleware: JWTAccessTokenAuthMiddleware) -> Application {
        let app = Application(.testing)
        app.middleware.use(middleware)
        app.get("telemetry-probe") { req -> TelemetryProbeResponse in
            TelemetryProbeResponse(
                isAuthenticated: req.authenticatedActor.isAuthenticated,
                actorType: req.authenticatedActor.type,
                source: req.correlationContext.source,
                jwtFailureKind: req.loggingContext.metadata["jwt_validation_failure_kind"],
                jwtFailureCode: req.loggingContext.metadata["jwt_validation_failure_code"],
                jwtFailureMode: req.loggingContext.metadata["jwt_bearer_failure_mode"]
            )
        }
        return app
    }

    func testNoBearerTokenDoesNotAttachJWTFailureTelemetry() async throws {
        let config = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "telemetry-secret"
        )
        let app = makeApp(middleware: JWTAccessTokenAuthMiddleware(config: config))
        defer { app.shutdown() }

        try await app.testing().test(.GET, "telemetry-probe", afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            let payload = try response.content.decode(TelemetryProbeResponse.self)
            XCTAssertFalse(payload.isAuthenticated)
            XCTAssertEqual(payload.actorType, "anonymous")
            XCTAssertNil(payload.source)
            XCTAssertNil(payload.jwtFailureKind)
            XCTAssertNil(payload.jwtFailureCode)
            XCTAssertNil(payload.jwtFailureMode)
        })
    }

    func testValidBearerTokenDoesNotAttachJWTFailureTelemetry() async throws {
        let config = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "telemetry-secret"
        )
        let userID = UUID()
        let token = try JWTManager.issueAccessToken(
            userID: userID,
            sessionID: UUID(),
            scope: ["auth:full"],
            config: config
        )
        let app = makeApp(middleware: JWTAccessTokenAuthMiddleware(config: config))
        defer { app.shutdown() }

        try await app.testing().test(.GET, "telemetry-probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: token)
        }, afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            let payload = try response.content.decode(TelemetryProbeResponse.self)
            XCTAssertTrue(payload.isAuthenticated)
            XCTAssertEqual(payload.actorType, "user")
            XCTAssertEqual(payload.source, "jwt_access_token")
            XCTAssertNil(payload.jwtFailureKind)
            XCTAssertNil(payload.jwtFailureCode)
            XCTAssertNil(payload.jwtFailureMode)
        })
    }

    func testMalformedBearerTokenAttachesTokenIntegrityTelemetryInPassthroughMode() async throws {
        let config = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "telemetry-secret"
        )
        let app = makeApp(middleware: JWTAccessTokenAuthMiddleware(config: config, bearerValidationFailureMode: .passthrough))
        defer { app.shutdown() }

        try await app.testing().test(.GET, "telemetry-probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: "broken.token")
        }, afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            let payload = try response.content.decode(TelemetryProbeResponse.self)
            XCTAssertFalse(payload.isAuthenticated)
            XCTAssertEqual(payload.actorType, "anonymous")
            XCTAssertEqual(payload.jwtFailureKind, "token_integrity")
            XCTAssertEqual(payload.jwtFailureCode, "malformed_token")
            XCTAssertEqual(payload.jwtFailureMode, "passthrough")
        })
    }

    func testExpiredBearerTokenAttachesTokenTimingTelemetryInTokenOnlyMode() async throws {
        let config = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 60,
            signingSecret: "telemetry-secret"
        )
        let token = try JWTManager.issueAccessToken(
            userID: UUID(),
            sessionID: UUID(),
            scope: ["auth:full"],
            now: Date(timeIntervalSince1970: 1_700_000_000),
            config: config
        )
        let app = makeApp(
            middleware: JWTAccessTokenAuthMiddleware(
                config: config,
                bearerValidationFailureMode: .unauthorizedTokenOnly
            )
        )
        defer { app.shutdown() }

        try await app.testing().test(.GET, "telemetry-probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: token)
        }, afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            let payload = try response.content.decode(TelemetryProbeResponse.self)
            XCTAssertFalse(payload.isAuthenticated)
            XCTAssertEqual(payload.actorType, "anonymous")
            XCTAssertEqual(payload.jwtFailureKind, "token_timing")
            XCTAssertEqual(payload.jwtFailureCode, "expired")
            XCTAssertEqual(payload.jwtFailureMode, "unauthorized_token_only")
        })
    }

    func testUnsupportedAlgorithmAttachesTokenIntegrityTelemetryInUnauthorizedMode() async throws {
        let config = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "telemetry-secret"
        )
        let claims = JWTManager.makeAccessClaims(
            userID: UUID(),
            sessionID: UUID(),
            scope: ["auth:full"],
            now: Date(timeIntervalSince1970: 1_700_000_000),
            config: config
        )
        let token = try issueToken(header: ["alg": "none", "typ": "JWT", "kid": "default"], claims: claims, secret: config.signingSecret)
        let app = makeApp(
            middleware: JWTAccessTokenAuthMiddleware(
                config: config,
                bearerValidationFailureMode: .unauthorized
            )
        )
        defer { app.shutdown() }

        try await app.testing().test(.GET, "telemetry-probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: token)
        }, afterResponse: { response async throws in
            XCTAssertEqual(response.status, .unauthorized)
        })
    }

    func testFailureTelemetryLevelNoneSuppressesKindAndCode() async throws {
        let config = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "telemetry-secret"
        )
        let app = makeApp(
            middleware: JWTAccessTokenAuthMiddleware(
                config: config,
                bearerValidationFailureMode: .passthrough,
                failureTelemetryLevel: .none
            )
        )
        defer { app.shutdown() }

        try await app.testing().test(.GET, "telemetry-probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: "bad")
        }, afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            let payload = try response.content.decode(TelemetryProbeResponse.self)
            XCTAssertFalse(payload.isAuthenticated)
            XCTAssertNil(payload.jwtFailureKind)
            XCTAssertNil(payload.jwtFailureCode)
            XCTAssertEqual(payload.jwtFailureMode, "passthrough")
        })
    }

    func testFailureTelemetryLevelKindEmitsKindWithoutCode() async throws {
        let config = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "telemetry-secret"
        )
        let app = makeApp(
            middleware: JWTAccessTokenAuthMiddleware(
                config: config,
                bearerValidationFailureMode: .passthrough,
                failureTelemetryLevel: .kind
            )
        )
        defer { app.shutdown() }

        try await app.testing().test(.GET, "telemetry-probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: "bad")
        }, afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            let payload = try response.content.decode(TelemetryProbeResponse.self)
            XCTAssertFalse(payload.isAuthenticated)
            XCTAssertEqual(payload.jwtFailureKind, "token_integrity")
            XCTAssertNil(payload.jwtFailureCode)
            XCTAssertEqual(payload.jwtFailureMode, "passthrough")
        })
    }

    func testFailureTelemetryLevelKindAndCodeEmitsBothValues() async throws {
        let config = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "telemetry-secret"
        )
        let app = makeApp(
            middleware: JWTAccessTokenAuthMiddleware(
                config: config,
                bearerValidationFailureMode: .passthrough,
                failureTelemetryLevel: .kindAndCode
            )
        )
        defer { app.shutdown() }

        try await app.testing().test(.GET, "telemetry-probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: "bad")
        }, afterResponse: { response async throws in
            XCTAssertEqual(response.status, .ok)
            let payload = try response.content.decode(TelemetryProbeResponse.self)
            XCTAssertFalse(payload.isAuthenticated)
            XCTAssertEqual(payload.jwtFailureKind, "token_integrity")
            XCTAssertEqual(payload.jwtFailureCode, "malformed_token")
            XCTAssertEqual(payload.jwtFailureMode, "passthrough")
        })
    }

    private func issueToken(
        header: [String: String],
        claims: JWTManager.AccessTokenClaims,
        secret: String
    ) throws -> String {
        let headerData = try JSONSerialization.data(withJSONObject: header, options: [.sortedKeys])
        let payloadData = try JSONEncoder().encode(claims)
        let encodedHeader = base64URLEncode(headerData)
        let encodedPayload = base64URLEncode(payloadData)
        let signingInput = "\(encodedHeader).\(encodedPayload)"
        let signature = hmacSHA256(input: signingInput, secret: secret)
        return "\(signingInput).\(signature)"
    }

    private func hmacSHA256(input: String, secret: String) -> String {
        let key = SymmetricKey(data: Data(secret.utf8))
        let signature = HMAC<SHA256>.authenticationCode(for: Data(input.utf8), using: key)
        return base64URLEncode(Data(signature))
    }

    private func base64URLEncode(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
