import Foundation
import XCTVapor
import Crypto
@testable import MusesServer

final class JWTAccessTokenAuthMiddlewareTests: XCTestCase {
    private struct ProbeResponse: Content {
        let isAuthenticated: Bool
        let actorID: String?
        let actorType: String
        let source: String?
        let jwtFailureKind: String?
        let jwtFailureMode: String?
    }

    private func makeApp(
        middleware: JWTAccessTokenAuthMiddleware
    ) throws -> Application {
        let app = Application(.testing)
        app.middleware.use(middleware)
        app.get("probe") { req -> ProbeResponse in
            ProbeResponse(
                isAuthenticated: req.authenticatedActor.isAuthenticated,
                actorID: req.authenticatedActor.id?.uuidString,
                actorType: req.authenticatedActor.type,
                source: req.correlationContext.source,
                jwtFailureKind: req.loggingContext.metadata["jwt_validation_failure_kind"],
                jwtFailureMode: req.loggingContext.metadata["jwt_bearer_failure_mode"]
            )
        }
        return app
    }

    func testValidBearerJWTAuthenticatesActorAndSetsCorrelationSource() async throws {
        let config = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "jwt-test-secret",
            signingKeyID: "kid-active"
        )
        let app = try makeApp(middleware: JWTAccessTokenAuthMiddleware(config: config))
        defer { app.shutdown() }

        let userID = UUID(uuidString: "99999999-9999-9999-9999-999999999999")!
        let token = try JWTManager.issueAccessToken(
            userID: userID,
            sessionID: UUID(uuidString: "88888888-8888-8888-8888-888888888888")!,
            scope: ["auth:full"],
            config: config
        )

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: token)
        }, afterResponse: { response async in
            XCTAssertEqual(response.status, .ok)
            let payload = try response.content.decode(ProbeResponse.self)
            XCTAssertTrue(payload.isAuthenticated)
            XCTAssertEqual(payload.actorID, userID.uuidString)
            XCTAssertEqual(payload.actorType, "user")
            XCTAssertEqual(payload.source, "jwt_access_token")
            XCTAssertNil(payload.jwtFailureKind)
            XCTAssertNil(payload.jwtFailureMode)
        })
    }

    func testMissingBearerJWTLeavesActorAnonymous() async throws {
        let config = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "jwt-test-secret"
        )
        let app = try makeApp(middleware: JWTAccessTokenAuthMiddleware(config: config))
        defer { app.shutdown() }

        try await app.testing().test(.GET, "probe", afterResponse: { response async in
            XCTAssertEqual(response.status, .ok)
            let payload = try response.content.decode(ProbeResponse.self)
            XCTAssertFalse(payload.isAuthenticated)
            XCTAssertNil(payload.actorID)
            XCTAssertEqual(payload.actorType, "anonymous")
            XCTAssertNil(payload.source)
            XCTAssertNil(payload.jwtFailureKind)
            XCTAssertNil(payload.jwtFailureMode)
        })
    }

    func testMalformedBearerJWTDoesNotAuthenticateActor() async throws {
        let config = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "jwt-test-secret"
        )
        let app = try makeApp(middleware: JWTAccessTokenAuthMiddleware(config: config))
        defer { app.shutdown() }

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: "bad.token.value")
        }, afterResponse: { response async in
            XCTAssertEqual(response.status, .ok)
            let payload = try response.content.decode(ProbeResponse.self)
            XCTAssertFalse(payload.isAuthenticated)
            XCTAssertNil(payload.actorID)
            XCTAssertEqual(payload.actorType, "anonymous")
            XCTAssertNil(payload.source)
            XCTAssertEqual(payload.jwtFailureKind, "token_integrity")
            XCTAssertEqual(payload.jwtFailureMode, "passthrough")
        })
    }

    func testMalformedBearerJWTReturnsUnauthorizedWhenFailureModeUnauthorized() async throws {
        let config = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "jwt-test-secret"
        )
        let app = try makeApp(
            middleware: JWTAccessTokenAuthMiddleware(
                config: config,
                bearerValidationFailureMode: .unauthorized
            )
        )
        defer { app.shutdown() }

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: "bad.token.value")
        }, afterResponse: { response async in
            XCTAssertEqual(response.status, .unauthorized)
        })
    }

    func testMalformedBearerJWTIncludesFailureMetadataInPassthroughMode() async throws {
        let config = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "jwt-test-secret"
        )
        let app = try makeApp(middleware: JWTAccessTokenAuthMiddleware(config: config))
        defer { app.shutdown() }

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: "broken-token")
        }, afterResponse: { response async in
            XCTAssertEqual(response.status, .ok)
            let payload = try response.content.decode(ProbeResponse.self)
            XCTAssertEqual(payload.jwtFailureKind, "token_integrity")
            XCTAssertEqual(payload.jwtFailureMode, "passthrough")
            XCTAssertFalse(payload.isAuthenticated)
        })
    }

    func testInvalidSignatureReturnsUnauthorizedWhenFailureModeUnauthorized() async throws {
        let config = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "jwt-test-secret"
        )
        let app = try makeApp(
            middleware: JWTAccessTokenAuthMiddleware(
                config: config,
                bearerValidationFailureMode: .unauthorized
            )
        )
        defer { app.shutdown() }

        let token = try JWTManager.issueAccessToken(
            userID: UUID(),
            sessionID: UUID(),
            scope: ["auth:full"],
            config: config
        )
        let tampered = token + "x"

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: tampered)
        }, afterResponse: { response async in
            XCTAssertEqual(response.status, .unauthorized)
        })
    }

    func testInvalidConfigReturnsUnauthorizedWhenFailureModeUnauthorized() async throws {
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
            issuer: validConfig.issuer,
            audience: validConfig.audience,
            accessTokenTTLSeconds: validConfig.accessTokenTTLSeconds,
            signingSecret: "   ",
            signingKeyID: validConfig.signingKeyID
        )

        let app = try makeApp(
            middleware: JWTAccessTokenAuthMiddleware(
                config: invalidConfig,
                bearerValidationFailureMode: .unauthorized
            )
        )
        defer { app.shutdown() }

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: token)
        }, afterResponse: { response async in
            XCTAssertEqual(response.status, .unauthorized)
        })
    }

    func testMalformedBearerJWTReturnsUnauthorizedInTokenOnlyMode() async throws {
        let config = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "jwt-test-secret"
        )
        let app = try makeApp(
            middleware: JWTAccessTokenAuthMiddleware(
                config: config,
                bearerValidationFailureMode: .unauthorizedTokenOnly
            )
        )
        defer { app.shutdown() }

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: "bad.token")
        }, afterResponse: { response async in
            XCTAssertEqual(response.status, .unauthorized)
        })
    }

    func testExpiredBearerFallsBackToAnonymousInTokenOnlyMode() async throws {
        let config = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 60,
            signingSecret: "jwt-test-secret"
        )
        let app = try makeApp(
            middleware: JWTAccessTokenAuthMiddleware(
                config: config,
                bearerValidationFailureMode: .unauthorizedTokenOnly
            )
        )
        defer { app.shutdown() }
        let token = try JWTManager.issueAccessToken(
            userID: UUID(),
            sessionID: UUID(),
            scope: ["auth:full"],
            now: Date(timeIntervalSince1970: 1_700_000_000),
            config: config
        )

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: token)
        }, afterResponse: { response async in
            XCTAssertEqual(response.status, .ok)
            let payload = try response.content.decode(ProbeResponse.self)
            XCTAssertFalse(payload.isAuthenticated)
            XCTAssertEqual(payload.actorType, "anonymous")
            XCTAssertEqual(payload.jwtFailureKind, "token_timing")
            XCTAssertEqual(payload.jwtFailureMode, "unauthorized_token_only")
        })
    }

    func testIssuerMismatchFallsBackToAnonymousInTokenOnlyMode() async throws {
        let validateConfig = JWTManager.Configuration(
            issuer: "expected-issuer",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "jwt-test-secret"
        )
        let issuerConfig = JWTManager.Configuration(
            issuer: "other-issuer",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "jwt-test-secret"
        )
        let app = try makeApp(
            middleware: JWTAccessTokenAuthMiddleware(
                config: validateConfig,
                bearerValidationFailureMode: .unauthorizedTokenOnly
            )
        )
        defer { app.shutdown() }
        let token = try JWTManager.issueAccessToken(
            userID: UUID(),
            sessionID: UUID(),
            scope: ["auth:full"],
            config: issuerConfig
        )

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: token)
        }, afterResponse: { response async in
            XCTAssertEqual(response.status, .ok)
            let payload = try response.content.decode(ProbeResponse.self)
            XCTAssertFalse(payload.isAuthenticated)
            XCTAssertEqual(payload.actorType, "anonymous")
            XCTAssertEqual(payload.jwtFailureKind, "token_claims")
            XCTAssertEqual(payload.jwtFailureMode, "unauthorized_token_only")
        })
    }

    func testInvalidConfigReturnsUnauthorizedInTokenOnlyMode() async throws {
        let validConfig = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "active-secret",
            signingKeyID: "kid-active"
        )
        let invalidConfig = JWTManager.Configuration(
            issuer: validConfig.issuer,
            audience: validConfig.audience,
            accessTokenTTLSeconds: validConfig.accessTokenTTLSeconds,
            signingSecret: "   ",
            signingKeyID: validConfig.signingKeyID
        )
        let token = try JWTManager.issueAccessToken(
            userID: UUID(),
            sessionID: UUID(),
            scope: ["auth:full"],
            config: validConfig
        )
        let app = try makeApp(
            middleware: JWTAccessTokenAuthMiddleware(
                config: invalidConfig,
                bearerValidationFailureMode: .unauthorizedTokenOnly
            )
        )
        defer { app.shutdown() }

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: token)
        }, afterResponse: { response async in
            XCTAssertEqual(response.status, .unauthorized)
        })
    }

    func testMalformedBearerJWTReturnsUnauthorizedWhenFailureModeUnauthorized() async throws {
        let config = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "jwt-test-secret"
        )
        let app = try makeApp(
            middleware: JWTAccessTokenAuthMiddleware(
                config: config,
                bearerValidationFailureMode: .unauthorized
            )
        )
        defer { app.shutdown() }

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: "bad.token.value")
        }, afterResponse: { response async in
            XCTAssertEqual(response.status, .unauthorized)
        })
    }

    func testInvalidSignatureReturnsUnauthorizedWhenFailureModeUnauthorized() async throws {
        let config = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "jwt-test-secret"
        )
        let app = try makeApp(
            middleware: JWTAccessTokenAuthMiddleware(
                config: config,
                bearerValidationFailureMode: .unauthorized
            )
        )
        defer { app.shutdown() }

        let token = try JWTManager.issueAccessToken(
            userID: UUID(),
            sessionID: UUID(),
            scope: ["auth:full"],
            config: config
        )
        let tampered = token + "x"

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: tampered)
        }, afterResponse: { response async in
            XCTAssertEqual(response.status, .unauthorized)
        })
    }

    func testInvalidConfigReturnsUnauthorizedWhenFailureModeUnauthorized() async throws {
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
            issuer: validConfig.issuer,
            audience: validConfig.audience,
            accessTokenTTLSeconds: validConfig.accessTokenTTLSeconds,
            signingSecret: "   ",
            signingKeyID: validConfig.signingKeyID
        )

        let app = try makeApp(
            middleware: JWTAccessTokenAuthMiddleware(
                config: invalidConfig,
                bearerValidationFailureMode: .unauthorized
            )
        )
        defer { app.shutdown() }

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: token)
        }, afterResponse: { response async in
            XCTAssertEqual(response.status, .unauthorized)
        })
    }

    func testMalformedBearerJWTReturnsUnauthorizedInTokenOnlyMode() async throws {
        let config = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "jwt-test-secret"
        )
        let app = try makeApp(
            middleware: JWTAccessTokenAuthMiddleware(
                config: config,
                bearerValidationFailureMode: .unauthorizedTokenOnly
            )
        )
        defer { app.shutdown() }

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: "bad.token")
        }, afterResponse: { response async in
            XCTAssertEqual(response.status, .unauthorized)
        })
    }

    func testExpiredBearerFallsBackToAnonymousInTokenOnlyMode() async throws {
        let config = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 60,
            signingSecret: "jwt-test-secret"
        )
        let app = try makeApp(
            middleware: JWTAccessTokenAuthMiddleware(
                config: config,
                bearerValidationFailureMode: .unauthorizedTokenOnly
            )
        )
        defer { app.shutdown() }
        let token = try JWTManager.issueAccessToken(
            userID: UUID(),
            sessionID: UUID(),
            scope: ["auth:full"],
            now: Date(timeIntervalSince1970: 1_700_000_000),
            config: config
        )

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: token)
        }, afterResponse: { response async in
            XCTAssertEqual(response.status, .ok)
            let payload = try response.content.decode(ProbeResponse.self)
            XCTAssertFalse(payload.isAuthenticated)
            XCTAssertEqual(payload.actorType, "anonymous")
        })
    }

    func testIssuerMismatchFallsBackToAnonymousInTokenOnlyMode() async throws {
        let validateConfig = JWTManager.Configuration(
            issuer: "expected-issuer",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "jwt-test-secret"
        )
        let issuerConfig = JWTManager.Configuration(
            issuer: "other-issuer",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "jwt-test-secret"
        )
        let app = try makeApp(
            middleware: JWTAccessTokenAuthMiddleware(
                config: validateConfig,
                bearerValidationFailureMode: .unauthorizedTokenOnly
            )
        )
        defer { app.shutdown() }
        let token = try JWTManager.issueAccessToken(
            userID: UUID(),
            sessionID: UUID(),
            scope: ["auth:full"],
            config: issuerConfig
        )

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: token)
        }, afterResponse: { response async in
            XCTAssertEqual(response.status, .ok)
            let payload = try response.content.decode(ProbeResponse.self)
            XCTAssertFalse(payload.isAuthenticated)
            XCTAssertEqual(payload.actorType, "anonymous")
        })
    }

    func testInvalidConfigReturnsUnauthorizedInTokenOnlyMode() async throws {
        let validConfig = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "active-secret",
            signingKeyID: "kid-active"
        )
        let invalidConfig = JWTManager.Configuration(
            issuer: validConfig.issuer,
            audience: validConfig.audience,
            accessTokenTTLSeconds: validConfig.accessTokenTTLSeconds,
            signingSecret: "   ",
            signingKeyID: validConfig.signingKeyID
        )
        let token = try JWTManager.issueAccessToken(
            userID: UUID(),
            sessionID: UUID(),
            scope: ["auth:full"],
            config: validConfig
        )
        let app = try makeApp(
            middleware: JWTAccessTokenAuthMiddleware(
                config: invalidConfig,
                bearerValidationFailureMode: .unauthorizedTokenOnly
            )
        )
        defer { app.shutdown() }

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: token)
        }, afterResponse: { response async in
            XCTAssertEqual(response.status, .unauthorized)
        })
    }

    func testTokenWithInvalidSubjectUUIDIsIgnored() async throws {
        let config = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "jwt-test-secret"
        )
        let app = try makeApp(middleware: JWTAccessTokenAuthMiddleware(config: config))
        defer { app.shutdown() }

        let claims = JWTManager.AccessTokenClaims(
            sub: "not-a-uuid",
            sid: UUID().uuidString,
            iss: config.issuer,
            aud: config.audience,
            iat: 1_700_000_000,
            exp: 1_700_000_600,
            scope: ["auth:full"],
            ver: 1
        )

        let token = try issueToken(header: ["alg": "HS256", "typ": "JWT", "kid": "default"], claims: claims, secret: config.signingSecret)

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: token)
        }, afterResponse: { response async in
            XCTAssertEqual(response.status, .ok)
            let payload = try response.content.decode(ProbeResponse.self)
            XCTAssertFalse(payload.isAuthenticated)
            XCTAssertNil(payload.actorID)
            XCTAssertEqual(payload.actorType, "anonymous")
            XCTAssertNil(payload.source)
        })
    }

    func testTokenWithWrongIssuerIsIgnored() async throws {
        let config = JWTManager.Configuration(
            issuer: "expected-issuer",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "jwt-test-secret"
        )
        let app = try makeApp(middleware: JWTAccessTokenAuthMiddleware(config: config))
        defer { app.shutdown() }

        let badIssuerConfig = JWTManager.Configuration(
            issuer: "wrong-issuer",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "jwt-test-secret"
        )
        let token = try JWTManager.issueAccessToken(
            userID: UUID(),
            sessionID: UUID(),
            scope: ["auth:full"],
            config: badIssuerConfig
        )

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: token)
        }, afterResponse: { response async in
            let payload = try response.content.decode(ProbeResponse.self)
            XCTAssertFalse(payload.isAuthenticated)
            XCTAssertEqual(payload.actorType, "anonymous")
        })
    }

    func testInvalidScopeStillFallsBackToAnonymousInUnauthorizedMode() async throws {
        let config = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "jwt-test-secret"
        )
        let app = try makeApp(
            middleware: JWTAccessTokenAuthMiddleware(
                config: config,
                requiredAnyScope: ["admin:write"],
                bearerValidationFailureMode: .unauthorized
            )
        )
        defer { app.shutdown() }
        let token = try JWTManager.issueAccessToken(
            userID: UUID(),
            sessionID: UUID(),
            scope: ["auth:full"],
            config: config
        )

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: token)
        }, afterResponse: { response async in
            XCTAssertEqual(response.status, .ok)
            let payload = try response.content.decode(ProbeResponse.self)
            XCTAssertFalse(payload.isAuthenticated)
            XCTAssertEqual(payload.actorType, "anonymous")
        })
    }

    func testTokenWithUnsupportedHeaderAlgorithmIsIgnored() async throws {
        let config = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "jwt-test-secret"
        )
        let app = try makeApp(middleware: JWTAccessTokenAuthMiddleware(config: config))
        defer { app.shutdown() }

        let claims = JWTManager.makeAccessClaims(
            userID: UUID(),
            sessionID: UUID(),
            scope: ["auth:full"],
            now: Date(timeIntervalSince1970: 1_700_000_000),
            config: config
        )
        let token = try issueToken(
            header: ["alg": "none", "typ": "JWT", "kid": "default"],
            claims: claims,
            secret: config.signingSecret
        )

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: token)
        }, afterResponse: { response async in
            let payload = try response.content.decode(ProbeResponse.self)
            XCTAssertFalse(payload.isAuthenticated)
            XCTAssertEqual(payload.actorType, "anonymous")
        })
    }

    func testCustomClockSkewAllowsNearFutureIat() async throws {
        let config = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "jwt-test-secret"
        )
        let app = try makeApp(middleware: JWTAccessTokenAuthMiddleware(config: config, allowedClockSkewSeconds: 45))
        defer { app.shutdown() }

        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let claims = JWTManager.AccessTokenClaims(
            sub: UUID().uuidString,
            sid: UUID().uuidString,
            iss: config.issuer,
            aud: config.audience,
            iat: Int(now.timeIntervalSince1970) + 30,
            exp: Int(now.timeIntervalSince1970) + 300,
            scope: ["auth:full"],
            ver: 1
        )
        let token = try issueToken(header: ["alg": "HS256", "typ": "JWT", "kid": "default"], claims: claims, secret: config.signingSecret)

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: token)
        }, afterResponse: { response async in
            let payload = try response.content.decode(ProbeResponse.self)
            XCTAssertTrue(payload.isAuthenticated)
            XCTAssertEqual(payload.actorType, "user")
            XCTAssertEqual(payload.source, "jwt_access_token")
        })
    }

    func testNegativeClockSkewInitializerClampsToZero() async throws {
        let config = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "jwt-test-secret"
        )
        let app = try makeApp(middleware: JWTAccessTokenAuthMiddleware(config: config, allowedClockSkewSeconds: -100))
        defer { app.shutdown() }

        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let claims = JWTManager.AccessTokenClaims(
            sub: UUID().uuidString,
            sid: UUID().uuidString,
            iss: config.issuer,
            aud: config.audience,
            iat: Int(now.timeIntervalSince1970) + 1,
            exp: Int(now.timeIntervalSince1970) + 300,
            scope: ["auth:full"],
            ver: 1
        )
        let token = try issueToken(header: ["alg": "HS256", "typ": "JWT", "kid": "default"], claims: claims, secret: config.signingSecret)

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: token)
        }, afterResponse: { response async in
            let payload = try response.content.decode(ProbeResponse.self)
            XCTAssertFalse(payload.isAuthenticated)
            XCTAssertEqual(payload.actorType, "anonymous")
            XCTAssertNil(payload.source)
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
