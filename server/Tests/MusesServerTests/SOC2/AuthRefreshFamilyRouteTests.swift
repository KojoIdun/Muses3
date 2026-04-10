import XCTest
import XCTVapor
import Fluent
import FluentSQLiteDriver
@testable import MusesServer

final class AuthRefreshFamilyRouteTests: XCTestCase {
    func testRefreshRouteRotatesRefreshFamilyToken() async throws {
        let app = try await makeRefreshRouteApp()
        defer { app.shutdown() }

        let user = try await createRouteUser(on: app.db, username: "route-family")
        let request = Request(application: app, on: app.eventLoopGroup.next())

        let issued = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(user.id),
            expiresAt: Date().addingTimeInterval(3600),
            req: request
        )

        try await app.testing().test(
            .POST,
            "/auth/refresh",
            beforeRequest: { req in
                try req.content.encode(["refreshToken": issued.plaintextToken])
            },
            afterResponse: { response async throws in
                XCTAssertEqual(response.status, .ok)
                let payload = try response.content.decode(RefreshSessionResponseDTO.self)
                XCTAssertFalse(payload.accessToken.isEmpty)
                XCTAssertNotEqual(payload.refreshToken, issued.plaintextToken)
            }
        )

        let rows = try await RefreshTokenFamily.query(on: app.db)
            .filter(\.$familyID == issued.familyID)
            .all()
        XCTAssertEqual(rows.count, 2)
        XCTAssertEqual(rows.filter { $0.revokedAt == nil }.count, 1)
    }

    func testRefreshRouteRejectsReplayOfRotatedFamilyToken() async throws {
        let app = try await makeRefreshRouteApp()
        defer { app.shutdown() }

        let user = try await createRouteUser(on: app.db, username: "route-replay")
        let request = Request(application: app, on: app.eventLoopGroup.next())

        let issued = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(user.id),
            expiresAt: Date().addingTimeInterval(3600),
            req: request
        )

        try await app.testing().test(
            .POST,
            "/auth/refresh",
            beforeRequest: { req in
                try req.content.encode(["refreshToken": issued.plaintextToken])
            },
            afterResponse: { response async in
                XCTAssertEqual(response.status, .ok)
            }
        )

        try await app.testing().test(
            .POST,
            "/auth/refresh",
            beforeRequest: { req in
                try req.content.encode(["refreshToken": issued.plaintextToken])
            },
            afterResponse: { response async in
                XCTAssertEqual(response.status, .unauthorized)
            }
        )

        let rows = try await RefreshTokenFamily.query(on: app.db)
            .filter(\.$familyID == issued.familyID)
            .all()
        XCTAssertTrue(rows.contains { $0.reuseDetectedAt != nil })
    }

    func testRefreshRouteStillRejectsWhitespaceAndUnknownTokens() async throws {
        let app = try await makeRefreshRouteApp()
        defer { app.shutdown() }

        try await app.testing().test(
            .POST,
            "/auth/refresh",
            beforeRequest: { req in
                try req.content.encode(["refreshToken": "   "])
            },
            afterResponse: { response async in
                XCTAssertEqual(response.status, .badRequest)
            }
        )

        try await app.testing().test(
            .POST,
            "/auth/refresh",
            beforeRequest: { req in
                try req.content.encode(["refreshToken": "rt_v1.unknown"])
            },
            afterResponse: { response async in
                XCTAssertEqual(response.status, .unauthorized)
            }
        )
    }
}

private func makeRefreshRouteApp() async throws -> Application {
    let app = Application(.testing)
    app.databases.use(.sqlite(.memory), as: .sqlite)
    app.migrations.add(CreateUser())
    app.migrations.add(CreateRefreshTokenFamily())
    try await app.autoMigrate()
    try app.register(collection: AuthController())
    return app
}

@discardableResult
private func createRouteUser(on database: any Database, username: String) async throws -> User {
    let user = User(
        username: username,
        email: "\(username)@example.com",
        passwordHash: "bcrypt-hash"
    )
    try await user.create(on: database)
    return user
}
