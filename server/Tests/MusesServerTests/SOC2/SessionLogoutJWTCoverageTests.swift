import XCTest
import XCTVapor
import Fluent
import FluentSQLiteDriver
@testable import MusesServer

final class SessionLogoutJWTCoverageTests: XCTestCase {
    func testLogoutRouteRevokesJWTSessionAndRefreshFamilies() async throws {
        let app = try await makeLogoutJWTApp()
        defer { app.shutdown() }

        let user = try await createLogoutJWTUser(on: app.db, username: "logout-jwt-valid")
        let userID = try XCTUnwrap(user.id)
        let currentSession = try await createLogoutJWTSession(
            userID: userID,
            token: "legacy-session-token",
            on: app.db
        )
        let request = Request(application: app, on: app.eventLoopGroup.next())
        _ = try await RefreshTokenFamilyStore.issueToken(
            userID: userID,
            familyID: UUID(),
            expiresAt: Date().addingTimeInterval(3600),
            req: request
        )

        let jwt = try JWTManager.issueAccessToken(
            userID: userID,
            sessionID: try XCTUnwrap(currentSession.id),
            scope: ["auth:full"]
        )

        try await app.testing().test(
            .POST,
            "/auth/logout",
            beforeRequest: { req in
                req.headers.bearerAuthorization = BearerAuthorization(token: jwt)
                req.headers.replaceOrAdd(name: "x-test-user-id", value: userID.uuidString)
            },
            afterResponse: { response async throws in
                XCTAssertEqual(response.status, .ok)
                let payload = try response.content.decode(LogoutResponseDTO.self)
                XCTAssertTrue(payload.loggedOut)
                XCTAssertEqual(payload.reason, "user_requested_logout")
            }
        )

        let updatedSession = try await Session.find(try XCTUnwrap(currentSession.id), on: app.db)
        XCTAssertNotNil(updatedSession?.revokedAt)
        let familyRows = try await RefreshTokenFamily.query(on: app.db)
            .filter(\.$user.$id == userID)
            .all()
        XCTAssertTrue(familyRows.allSatisfy { $0.revokedAt != nil })
    }

    func testLogoutRouteRejectsNonJWTBearerAndDoesNotMutateState() async throws {
        let app = try await makeLogoutJWTApp()
        defer { app.shutdown() }

        let user = try await createLogoutJWTUser(on: app.db, username: "logout-jwt-invalid")
        let userID = try XCTUnwrap(user.id)
        let currentSession = try await createLogoutJWTSession(
            userID: userID,
            token: "legacy-session-token-2",
            on: app.db
        )
        let request = Request(application: app, on: app.eventLoopGroup.next())
        _ = try await RefreshTokenFamilyStore.issueToken(
            userID: userID,
            familyID: UUID(),
            expiresAt: Date().addingTimeInterval(3600),
            req: request
        )

        try await app.testing().test(
            .POST,
            "/auth/logout",
            beforeRequest: { req in
                req.headers.bearerAuthorization = BearerAuthorization(token: "opaque-token")
                req.headers.replaceOrAdd(name: "x-test-user-id", value: userID.uuidString)
            },
            afterResponse: { response async in
                XCTAssertEqual(response.status, .unauthorized)
            }
        )

        let updatedSession = try await Session.find(try XCTUnwrap(currentSession.id), on: app.db)
        XCTAssertNil(updatedSession?.revokedAt)
        let familyRows = try await RefreshTokenFamily.query(on: app.db)
            .filter(\.$user.$id == userID)
            .all()
        XCTAssertTrue(familyRows.allSatisfy { $0.revokedAt == nil })
    }

    func testCurrentSessionIdentityReturnsNilSessionForExpiredJWT() throws {
        let app = Application(.testing)
        defer { app.shutdown() }

        let expiredConfig = JWTManager.Configuration(
            issuer: "muses-server",
            audience: "muses-ios",
            accessTokenTTLSeconds: -1,
            signingSecret: AppConfig.Auth.JWT.activeSigningSecret,
            signingKeyID: AppConfig.Auth.JWT.activeKeyID,
            previousSecretsByKeyID: AppConfig.Auth.JWT.previousSecretsByKeyID
        )
        let token = try JWTManager.issueAccessToken(
            userID: UUID(),
            sessionID: UUID(),
            scope: ["auth:full"],
            now: Date().addingTimeInterval(-120),
            config: expiredConfig
        )
        let request = Request(application: app, on: app.eventLoopGroup.next())
        request.headers.bearerAuthorization = BearerAuthorization(token: token)

        let current = SessionSecurityService.currentSessionIdentity(from: request)
        XCTAssertNil(current.sessionID)
    }
}

private func makeLogoutJWTApp() async throws -> Application {
    let app = Application(.testing)
    app.middleware.use(TestLogoutJWTAuthenticatedActorMiddleware())
    app.databases.use(.sqlite(.memory), as: .sqlite)
    app.migrations.add(CreateUser())
    app.migrations.add(CreateSession())
    app.migrations.add(AddSessionSecurityColumns())
    app.migrations.add(CreateRefreshTokenFamily())
    try await app.autoMigrate()
    try app.register(collection: AuthController())
    return app
}

private struct TestLogoutJWTAuthenticatedActorMiddleware: AsyncMiddleware {
    func respond(to req: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        if let value = req.headers.first(name: "x-test-user-id"), let userID = UUID(uuidString: value) {
            req.auth.login(AuthenticatedActor(id: userID, type: "user"))
        }
        return try await next.respond(to: req)
    }
}

@discardableResult
private func createLogoutJWTUser(on database: any Database, username: String) async throws -> User {
    let user = User(
        username: username,
        email: "\(username)@example.com",
        passwordHash: "bcrypt-hash"
    )
    try await user.create(on: database)
    return user
}

@discardableResult
private func createLogoutJWTSession(userID: UUID, token: String, on database: any Database) async throws -> Session {
    let session = Session(
        userID: userID,
        token: token,
        expiresAt: Date().addingTimeInterval(3600)
    )
    try await session.create(on: database)
    return session
}
