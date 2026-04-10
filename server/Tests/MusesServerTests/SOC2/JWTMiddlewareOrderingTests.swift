import Foundation
import XCTVapor
@testable import MusesServer

final class JWTMiddlewareOrderingTests: XCTestCase {
    private struct ProbePayload: Content {
        let isAuthenticated: Bool
        let actorID: String?
        let actorType: String
        let source: String?
    }

    private struct PreAuthenticatedActorMiddleware: AsyncMiddleware {
        let actorID: UUID
        let actorType: String
        let source: String

        func respond(to request: Request, chainingTo next: any AsyncResponder) async throws -> Response {
            request.authenticatedActor = AuthenticatedActor(id: actorID, type: actorType, isAuthenticated: true)
            let correlation = CorrelationContext(
                requestID: request.correlationContext.requestID,
                traceID: request.correlationContext.traceID,
                actorID: actorID,
                actorType: actorType,
                source: source
            )
            request.correlationContext = correlation
            return try await next.respond(to: request)
        }
    }

    private func makeApp(
        middlewares: [any AsyncMiddleware]
    ) throws -> Application {
        let app = Application(.testing)
        for middleware in middlewares {
            app.middleware.use(middleware)
        }

        app.get("probe") { req -> ProbePayload in
            ProbePayload(
                isAuthenticated: req.authenticatedActor.isAuthenticated,
                actorID: req.authenticatedActor.id?.uuidString,
                actorType: req.authenticatedActor.type,
                source: req.correlationContext.source
            )
        }
        return app
    }

    func testJWTMiddlewareDoesNotOverridePreAuthenticatedActor() async throws {
        let jwtConfig = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "jwt-secret"
        )
        let existingActorID = UUID(uuidString: "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa")!
        let tokenActorID = UUID(uuidString: "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb")!

        let app = try makeApp(
            middlewares: [
                PreAuthenticatedActorMiddleware(actorID: existingActorID, actorType: "service", source: "internal_actor_header"),
                JWTAccessTokenAuthMiddleware(config: jwtConfig)
            ]
        )
        defer { app.shutdown() }

        let token = try JWTManager.issueAccessToken(
            userID: tokenActorID,
            sessionID: UUID(),
            scope: ["auth:full"],
            config: jwtConfig
        )

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: token)
        }, afterResponse: { response async in
            XCTAssertEqual(response.status, .ok)
            let payload = try response.content.decode(ProbePayload.self)
            XCTAssertTrue(payload.isAuthenticated)
            XCTAssertEqual(payload.actorID, existingActorID.uuidString)
            XCTAssertEqual(payload.actorType, "service")
            XCTAssertEqual(payload.source, "internal_actor_header")
        })
    }

    func testJWTMiddlewareStillAuthenticatesWhenNoActorPreSet() async throws {
        let jwtConfig = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "jwt-secret"
        )
        let tokenActorID = UUID(uuidString: "cccccccc-cccc-cccc-cccc-cccccccccccc")!

        let app = try makeApp(
            middlewares: [
                JWTAccessTokenAuthMiddleware(config: jwtConfig)
            ]
        )
        defer { app.shutdown() }

        let token = try JWTManager.issueAccessToken(
            userID: tokenActorID,
            sessionID: UUID(),
            scope: ["auth:full"],
            config: jwtConfig
        )

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: token)
        }, afterResponse: { response async in
            let payload = try response.content.decode(ProbePayload.self)
            XCTAssertTrue(payload.isAuthenticated)
            XCTAssertEqual(payload.actorID, tokenActorID.uuidString)
            XCTAssertEqual(payload.actorType, "user")
            XCTAssertEqual(payload.source, "jwt_access_token")
        })
    }

    func testPreAuthenticatedActorRemainsWhenJWTIsMalformed() async throws {
        let jwtConfig = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "jwt-secret"
        )
        let existingActorID = UUID(uuidString: "dddddddd-dddd-dddd-dddd-dddddddddddd")!

        let app = try makeApp(
            middlewares: [
                PreAuthenticatedActorMiddleware(actorID: existingActorID, actorType: "admin", source: "internal_actor_header"),
                JWTAccessTokenAuthMiddleware(config: jwtConfig)
            ]
        )
        defer { app.shutdown() }

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: "bad.jwt")
        }, afterResponse: { response async in
            let payload = try response.content.decode(ProbePayload.self)
            XCTAssertTrue(payload.isAuthenticated)
            XCTAssertEqual(payload.actorID, existingActorID.uuidString)
            XCTAssertEqual(payload.actorType, "admin")
            XCTAssertEqual(payload.source, "internal_actor_header")
        })
    }

    func testJWTMiddlewareAfterAnonymousPassThroughStillAuthenticates() async throws {
        struct NoopMiddleware: AsyncMiddleware {
            func respond(to request: Request, chainingTo next: any AsyncResponder) async throws -> Response {
                return try await next.respond(to: request)
            }
        }

        let jwtConfig = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "jwt-secret"
        )
        let tokenActorID = UUID(uuidString: "eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee")!
        let app = try makeApp(middlewares: [NoopMiddleware(), JWTAccessTokenAuthMiddleware(config: jwtConfig)])
        defer { app.shutdown() }

        let token = try JWTManager.issueAccessToken(
            userID: tokenActorID,
            sessionID: UUID(),
            scope: ["auth:full"],
            config: jwtConfig
        )

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: token)
        }, afterResponse: { response async in
            let payload = try response.content.decode(ProbePayload.self)
            XCTAssertTrue(payload.isAuthenticated)
            XCTAssertEqual(payload.actorID, tokenActorID.uuidString)
            XCTAssertEqual(payload.source, "jwt_access_token")
        })
    }

    func testJWTMiddlewareDoesNotOverwriteExistingCorrelationSource() async throws {
        struct PreCorrelationOnlyMiddleware: AsyncMiddleware {
            func respond(to request: Request, chainingTo next: any AsyncResponder) async throws -> Response {
                request.authenticatedActor = AuthenticatedActor(id: UUID(), type: "service", isAuthenticated: true)
                var context = request.correlationContext
                context = CorrelationContext(
                    requestID: context.requestID,
                    traceID: context.traceID,
                    actorID: request.authenticatedActor.id,
                    actorType: "service",
                    source: "service_mesh"
                )
                request.correlationContext = context
                return try await next.respond(to: request)
            }
        }

        let jwtConfig = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "jwt-secret"
        )
        let token = try JWTManager.issueAccessToken(
            userID: UUID(),
            sessionID: UUID(),
            scope: ["auth:full"],
            config: jwtConfig
        )

        let app = try makeApp(middlewares: [PreCorrelationOnlyMiddleware(), JWTAccessTokenAuthMiddleware(config: jwtConfig)])
        defer { app.shutdown() }

        try await app.testing().test(.GET, "probe", beforeRequest: { req in
            req.headers.bearerAuthorization = BearerAuthorization(token: token)
        }, afterResponse: { response async in
            let payload = try response.content.decode(ProbePayload.self)
            XCTAssertTrue(payload.isAuthenticated)
            XCTAssertEqual(payload.actorType, "service")
            XCTAssertEqual(payload.source, "service_mesh")
        })
    }

    func testJWTMiddlewareSkipsWorkWhenRequestAlreadyAuthenticatedWithoutBearer() async throws {
        let jwtConfig = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: 900,
            signingSecret: "jwt-secret"
        )
        let existingActorID = UUID(uuidString: "ffffffff-ffff-ffff-ffff-ffffffffffff")!

        let app = try makeApp(
            middlewares: [
                PreAuthenticatedActorMiddleware(actorID: existingActorID, actorType: "internal", source: "internal_system"),
                JWTAccessTokenAuthMiddleware(config: jwtConfig)
            ]
        )
        defer { app.shutdown() }

        try await app.testing().test(.GET, "probe", afterResponse: { response async in
            let payload = try response.content.decode(ProbePayload.self)
            XCTAssertTrue(payload.isAuthenticated)
            XCTAssertEqual(payload.actorID, existingActorID.uuidString)
            XCTAssertEqual(payload.actorType, "internal")
            XCTAssertEqual(payload.source, "internal_system")
        })
    }
}
