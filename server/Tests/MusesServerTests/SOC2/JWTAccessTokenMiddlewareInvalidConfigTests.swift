import Foundation
import XCTest
import XCTVapor
@testable import MusesServer

final class JWTAccessTokenMiddlewareInvalidConfigTests: XCTestCase {
    private struct ProbeResponse: Content {
        let isAuthenticated: Bool
        let actorID: String?
        let actorType: String
        let source: String?
    }

    private func makeApp(middleware: JWTAccessTokenAuthMiddleware) -> Application {
        let app = Application(.testing)
        app.middleware.use(middleware)
        app.get("probe") { req -> ProbeResponse in
            ProbeResponse(
                isAuthenticated: req.authenticatedActor.isAuthenticated,
                actorID: req.authenticatedActor.id?.uuidString,
                actorType: req.authenticatedActor.type,
                source: req.correlationContext.source
            )
        }
        return app
    }

    func testMiddlewareWithBlankSigningSecretFailsClosed() async throws {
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
        let app = makeApp(middleware: JWTAccessTokenAuthMiddleware(config: invalidConfig))
        defer { app.shutdown() }

        try await app.testing().test(
            .GET,
            "probe",
            beforeRequest: { req in
                req.headers.bearerAuthorization = BearerAuthorization(token: token)
            },
            afterResponse: { response async throws in
                XCTAssertEqual(response.status, .ok)
                let payload = try response.content.decode(ProbeResponse.self)
                XCTAssertFalse(payload.isAuthenticated)
                XCTAssertEqual(payload.actorType, "anonymous")
                XCTAssertNil(payload.source)
            }
        )
    }

    func testMiddlewareWithInvalidPreviousKeyIDFailsClosed() async throws {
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
            signingSecret: validConfig.signingSecret,
            signingKeyID: validConfig.signingKeyID,
            previousSecretsByKeyID: ["bad key": "legacy-secret"]
        )
        let app = makeApp(middleware: JWTAccessTokenAuthMiddleware(config: invalidConfig))
        defer { app.shutdown() }

        try await app.testing().test(
            .GET,
            "probe",
            beforeRequest: { req in
                req.headers.bearerAuthorization = BearerAuthorization(token: token)
            },
            afterResponse: { response async throws in
                XCTAssertEqual(response.status, .ok)
                let payload = try response.content.decode(ProbeResponse.self)
                XCTAssertFalse(payload.isAuthenticated)
                XCTAssertEqual(payload.actorType, "anonymous")
                XCTAssertNil(payload.source)
            }
        )
    }

    func testMiddlewareWithBlankPreviousSecretFailsClosed() async throws {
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
            signingSecret: validConfig.signingSecret,
            signingKeyID: validConfig.signingKeyID,
            previousSecretsByKeyID: ["kid-old": "   "]
        )
        let app = makeApp(middleware: JWTAccessTokenAuthMiddleware(config: invalidConfig))
        defer { app.shutdown() }

        try await app.testing().test(
            .GET,
            "probe",
            beforeRequest: { req in
                req.headers.bearerAuthorization = BearerAuthorization(token: token)
            },
            afterResponse: { response async throws in
                XCTAssertEqual(response.status, .ok)
                let payload = try response.content.decode(ProbeResponse.self)
                XCTAssertFalse(payload.isAuthenticated)
                XCTAssertEqual(payload.actorType, "anonymous")
                XCTAssertNil(payload.source)
            }
        )
    }

    func testMiddlewareWithValidConfigStillAuthenticates() async throws {
        let config = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "active-secret",
            signingKeyID: "kid-active",
            previousSecretsByKeyID: ["kid-old": "legacy-secret"]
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

        try await app.testing().test(
            .GET,
            "probe",
            beforeRequest: { req in
                req.headers.bearerAuthorization = BearerAuthorization(token: token)
            },
            afterResponse: { response async throws in
                XCTAssertEqual(response.status, .ok)
                let payload = try response.content.decode(ProbeResponse.self)
                XCTAssertTrue(payload.isAuthenticated)
                XCTAssertEqual(payload.actorID, userID.uuidString)
                XCTAssertEqual(payload.actorType, "user")
                XCTAssertEqual(payload.source, "jwt_access_token")
            }
        )
    }
}
