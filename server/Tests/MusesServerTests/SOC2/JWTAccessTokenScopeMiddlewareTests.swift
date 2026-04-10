import Foundation
import XCTVapor
@testable import MusesServer

final class JWTAccessTokenScopeMiddlewareTests: XCTestCase {
    private struct ProbeResponse: Content {
        let isAuthenticated: Bool
        let actorType: String
        let actorID: String?
        let source: String?
    }

    private let config = JWTManager.Configuration(
        issuer: "muses-server",
        audience: "muses-ios",
        accessTokenTTLSeconds: 900,
        signingSecret: "scope-secret",
        signingKeyID: "kid-scope"
    )

    private func makeApp(requiredAnyScope: [String]) -> Application {
        let app = Application(.testing)
        app.middleware.use(
            JWTAccessTokenAuthMiddleware(
                config: config,
                allowedClockSkewSeconds: 30,
                requiredAnyScope: requiredAnyScope
            )
        )
        app.get("probe") { req -> ProbeResponse in
            ProbeResponse(
                isAuthenticated: req.authenticatedActor.isAuthenticated,
                actorType: req.authenticatedActor.type,
                actorID: req.authenticatedActor.id?.uuidString,
                source: req.correlationContext.source
            )
        }
        return app
    }

    func testNoScopeRequirementAllowsValidToken() async throws {
        let app = makeApp(requiredAnyScope: [])
        defer { app.shutdown() }

        let userID = UUID(uuidString: "aaaaaaaa-1111-1111-1111-111111111111")!
        let token = try JWTManager.issueAccessToken(
            userID: userID,
            sessionID: UUID(),
            scope: ["profile:read"],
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
        })
    }

    func testScopeRequirementAuthenticatesWhenAnyScopeMatches() async throws {
        let app = makeApp(requiredAnyScope: ["auth:full", "admin:all"])
        defer { app.shutdown() }

        let userID = UUID(uuidString: "bbbbbbbb-2222-2222-2222-222222222222")!
        let token = try JWTManager.issueAccessToken(
            userID: userID,
            sessionID: UUID(),
            scope: ["profile:read", "auth:full"],
            config: config
        )

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: token)
        }, afterResponse: { response async in
            let payload = try response.content.decode(ProbeResponse.self)
            XCTAssertTrue(payload.isAuthenticated)
            XCTAssertEqual(payload.actorID, userID.uuidString)
            XCTAssertEqual(payload.source, "jwt_access_token")
        })
    }

    func testScopeRequirementRejectsWhenNoScopeMatches() async throws {
        let app = makeApp(requiredAnyScope: ["auth:full"])
        defer { app.shutdown() }

        let token = try JWTManager.issueAccessToken(
            userID: UUID(),
            sessionID: UUID(),
            scope: ["profile:read", "profile:write"],
            config: config
        )

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: token)
        }, afterResponse: { response async in
            let payload = try response.content.decode(ProbeResponse.self)
            XCTAssertFalse(payload.isAuthenticated)
            XCTAssertEqual(payload.actorType, "anonymous")
            XCTAssertNil(payload.actorID)
            XCTAssertNil(payload.source)
        })
    }

    func testScopeRequirementNormalizationHandlesCaseAndWhitespace() async throws {
        let app = makeApp(requiredAnyScope: ["  AUTH:FULL "])
        defer { app.shutdown() }

        let userID = UUID(uuidString: "cccccccc-3333-3333-3333-333333333333")!
        let token = try JWTManager.issueAccessToken(
            userID: userID,
            sessionID: UUID(),
            scope: ["  auth:full  "],
            config: config
        )

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: token)
        }, afterResponse: { response async in
            let payload = try response.content.decode(ProbeResponse.self)
            XCTAssertTrue(payload.isAuthenticated)
            XCTAssertEqual(payload.actorID, userID.uuidString)
        })
    }

    func testScopeRequirementWithEmptyNormalizationEntriesBehavesAsUnrestricted() async throws {
        let app = makeApp(requiredAnyScope: ["", "   "])
        defer { app.shutdown() }

        let userID = UUID(uuidString: "dddddddd-4444-4444-4444-444444444444")!
        let token = try JWTManager.issueAccessToken(
            userID: userID,
            sessionID: UUID(),
            scope: ["profile:read"],
            config: config
        )

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: token)
        }, afterResponse: { response async in
            let payload = try response.content.decode(ProbeResponse.self)
            XCTAssertTrue(payload.isAuthenticated)
            XCTAssertEqual(payload.actorID, userID.uuidString)
        })
    }

    func testScopeRequirementRejectsMalformedBearerWithoutThrowing() async throws {
        let app = makeApp(requiredAnyScope: ["auth:full"])
        defer { app.shutdown() }

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: "bad.token")
        }, afterResponse: { response async in
            XCTAssertEqual(response.status, .ok)
            let payload = try response.content.decode(ProbeResponse.self)
            XCTAssertFalse(payload.isAuthenticated)
            XCTAssertEqual(payload.actorType, "anonymous")
        })
    }

    func testScopeRequirementRespectsPreAuthenticatedActorShortCircuit() async throws {
        struct PreAuthMiddleware: AsyncMiddleware {
            func respond(to request: Request, chainingTo next: any AsyncResponder) async throws -> Response {
                request.authenticatedActor = AuthenticatedActor(
                    id: UUID(uuidString: "eeeeeeee-5555-5555-5555-555555555555"),
                    type: "service",
                    isAuthenticated: true
                )
                var context = request.correlationContext
                context = CorrelationContext(
                    requestID: context.requestID,
                    traceID: context.traceID,
                    actorID: request.authenticatedActor.id,
                    actorType: "service",
                    source: "pre_auth"
                )
                request.correlationContext = context
                return try await next.respond(to: request)
            }
        }

        let app = Application(.testing)
        app.middleware.use(PreAuthMiddleware())
        app.middleware.use(
            JWTAccessTokenAuthMiddleware(
                config: config,
                allowedClockSkewSeconds: 30,
                requiredAnyScope: ["auth:full"]
            )
        )
        app.get("probe") { req -> ProbeResponse in
            ProbeResponse(
                isAuthenticated: req.authenticatedActor.isAuthenticated,
                actorType: req.authenticatedActor.type,
                actorID: req.authenticatedActor.id?.uuidString,
                source: req.correlationContext.source
            )
        }
        defer { app.shutdown() }

        let token = try JWTManager.issueAccessToken(
            userID: UUID(),
            sessionID: UUID(),
            scope: ["profile:read"],
            config: config
        )

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: token)
        }, afterResponse: { response async in
            let payload = try response.content.decode(ProbeResponse.self)
            XCTAssertTrue(payload.isAuthenticated)
            XCTAssertEqual(payload.actorType, "service")
            XCTAssertEqual(payload.source, "pre_auth")
        })
    }
}
