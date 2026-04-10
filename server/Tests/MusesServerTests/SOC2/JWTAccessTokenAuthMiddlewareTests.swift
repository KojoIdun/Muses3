import Foundation
import XCTVapor
@testable import MusesServer

final class JWTAccessTokenAuthMiddlewareTests: XCTestCase {
    private struct ProbeResponse: Content {
        let isAuthenticated: Bool
        let actorType: String
    }

    func testValidBearerJWTAuthenticatesActor() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        setenv("JWT_SIGNING_SECRET", "jwt-test-secret", 1)
        defer { unsetenv("JWT_SIGNING_SECRET") }

        app.middleware.use(JWTAccessTokenAuthMiddleware())
        app.get("probe") { req -> ProbeResponse in
            ProbeResponse(
                isAuthenticated: req.authenticatedActor.isAuthenticated,
                actorType: req.authenticatedActor.type
            )
        }

        let token = try JWTManager.issueAccessToken(
            userID: UUID(uuidString: "99999999-9999-9999-9999-999999999999")!,
            sessionID: UUID(uuidString: "88888888-8888-8888-8888-888888888888")!,
            scope: ["auth:full"],
            config: .init(issuer: "muses-server", audience: "muses-ios", accessTokenTTLSeconds: 900, signingSecret: "jwt-test-secret")
        )

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: token)
        }, afterResponse: { response async in
            XCTAssertEqual(response.status, .ok)
            let payload = try response.content.decode(ProbeResponse.self)
            XCTAssertTrue(payload.isAuthenticated)
            XCTAssertEqual(payload.actorType, "user")
        })
    }

    func testInvalidBearerJWTDoesNotAuthenticateActor() async throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        app.middleware.use(JWTAccessTokenAuthMiddleware())
        app.get("probe") { req -> ProbeResponse in
            ProbeResponse(isAuthenticated: req.authenticatedActor.isAuthenticated, actorType: req.authenticatedActor.type)
        }

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: "bad.token.value")
        }, afterResponse: { response async in
            XCTAssertEqual(response.status, .ok)
            let payload = try response.content.decode(ProbeResponse.self)
            XCTAssertFalse(payload.isAuthenticated)
            XCTAssertEqual(payload.actorType, "anonymous")
        })
    }
}
