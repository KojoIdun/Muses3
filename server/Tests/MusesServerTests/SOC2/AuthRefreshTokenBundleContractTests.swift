import XCTest
import XCTVapor
import Fluent
import FluentSQLiteDriver
import Foundation
@testable import MusesServer

final class AuthRefreshTokenBundleContractTests: XCTestCase {
    func testRotateAuthTokenBundleReturnsJWTAndRefreshTokenWithFutureExpirations() async throws {
        let app = try await makeRefreshBundleContractApp(registerRoutes: false)
        defer { app.shutdown() }

        let user = try await createRefreshBundleUser(on: app.db, username: "bundle-contract-1")
        let request = Request(application: app, on: app.eventLoopGroup.next())
        let issued = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(user.id),
            expiresAt: Date().addingTimeInterval(3600),
            req: request
        )

        let rotated = try await SessionSecurityService.rotateAuthTokenBundle(
            refreshToken: issued.plaintextToken,
            req: request
        )

        XCTAssertFalse(rotated.accessToken.isEmpty)
        XCTAssertFalse(rotated.refreshToken.isEmpty)
        XCTAssertNotEqual(rotated.refreshToken, issued.plaintextToken)
        XCTAssertTrue(rotated.accessTokenExpiresAt > Date().addingTimeInterval(-1))
        XCTAssertTrue(rotated.refreshTokenExpiresAt > Date().addingTimeInterval(-1))
    }

    func testRotateAuthTokenBundleIssuesJWTWhoseSIDIsUUID() async throws {
        let app = try await makeRefreshBundleContractApp(registerRoutes: false)
        defer { app.shutdown() }

        let user = try await createRefreshBundleUser(on: app.db, username: "bundle-contract-2")
        let request = Request(application: app, on: app.eventLoopGroup.next())
        let issued = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(user.id),
            expiresAt: Date().addingTimeInterval(3600),
            req: request
        )

        let rotated = try await SessionSecurityService.rotateAuthTokenBundle(
            refreshToken: issued.plaintextToken,
            req: request
        )
        let claims = try JWTManager.validateAccessToken(rotated.accessToken)

        XCTAssertEqual(claims.sub, try XCTUnwrap(user.id).uuidString)
        XCTAssertNotNil(UUID(uuidString: claims.sid))
    }

    func testRefreshRouteReturnsJWTBundleWithoutLegacyKeys() async throws {
        let app = try await makeRefreshBundleContractApp(registerRoutes: true)
        defer { app.shutdown() }

        let user = try await createRefreshBundleUser(on: app.db, username: "bundle-contract-3")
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
                let payload = try decodeRefreshJSONObject(response)

                XCTAssertNotNil(payload["accessToken"])
                XCTAssertNotNil(payload["accessTokenExpiresAt"])
                XCTAssertNotNil(payload["refreshToken"])
                XCTAssertNotNil(payload["refreshTokenExpiresAt"])
                XCTAssertNil(payload["token"], "Legacy token key must not appear on refresh responses")
                XCTAssertNil(payload["expiresAt"], "Legacy expiresAt key must not appear on refresh responses")
            }
        )
    }

    func testRotateAuthTokenBundleRejectsUnknownRefreshTokenWithoutStateMutation() async throws {
        let app = try await makeRefreshBundleContractApp(registerRoutes: false)
        defer { app.shutdown() }

        let user = try await createRefreshBundleUser(on: app.db, username: "bundle-contract-4")
        let request = Request(application: app, on: app.eventLoopGroup.next())
        _ = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(user.id),
            expiresAt: Date().addingTimeInterval(3600),
            req: request
        )

        let beforeRows = try await RefreshTokenFamily.query(on: app.db)
            .filter(\.$user.$id == try XCTUnwrap(user.id))
            .all()

        XCTAssertThrowsError(
            try await SessionSecurityService.rotateAuthTokenBundle(
                refreshToken: "rt_v1.unknown",
                req: request
            )
        ) { error in
            guard let abort = error as? Abort else {
                return XCTFail("Expected Abort, got \(error)")
            }
            XCTAssertEqual(abort.status, .unauthorized)
        }

        let afterRows = try await RefreshTokenFamily.query(on: app.db)
            .filter(\.$user.$id == try XCTUnwrap(user.id))
            .all()

        XCTAssertEqual(afterRows.count, beforeRows.count)
        XCTAssertEqual(afterRows.filter { $0.revokedAt == nil }.count, beforeRows.filter { $0.revokedAt == nil }.count)
    }

    func testRefreshRouteRejectsWhitespaceTokenWithBadRequest() async throws {
        let app = try await makeRefreshBundleContractApp(registerRoutes: true)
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
    }

    func testRefreshRouteRejectsUnknownTokenWithoutMutatingExistingRows() async throws {
        let app = try await makeRefreshBundleContractApp(registerRoutes: true)
        defer { app.shutdown() }

        let user = try await createRefreshBundleUser(on: app.db, username: "bundle-contract-5")
        let request = Request(application: app, on: app.eventLoopGroup.next())
        _ = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(user.id),
            expiresAt: Date().addingTimeInterval(3600),
            req: request
        )

        let beforeRows = try await RefreshTokenFamily.query(on: app.db)
            .filter(\.$user.$id == try XCTUnwrap(user.id))
            .all()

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

        let afterRows = try await RefreshTokenFamily.query(on: app.db)
            .filter(\.$user.$id == try XCTUnwrap(user.id))
            .all()

        XCTAssertEqual(afterRows.count, beforeRows.count)
        XCTAssertEqual(afterRows.filter { $0.revokedAt == nil }.count, beforeRows.filter { $0.revokedAt == nil }.count)
    }
}

private func makeRefreshBundleContractApp(registerRoutes: Bool) async throws -> Application {
    let app = Application(.testing)
    app.databases.use(.sqlite(.memory), as: .sqlite)
    app.migrations.add(CreateUser())
    app.migrations.add(CreateRefreshTokenFamily())
    try await app.autoMigrate()
    if registerRoutes {
        try app.register(collection: AuthController())
    }
    return app
}

@discardableResult
private func createRefreshBundleUser(on database: any Database, username: String) async throws -> User {
    let user = User(
        username: username,
        email: "\(username)@example.com",
        passwordHash: "bcrypt-hash"
    )
    try await user.create(on: database)
    return user
}

private func decodeRefreshJSONObject(_ response: XCTHTTPResponse) throws -> [String: Any] {
    let data = try XCTUnwrap(response.body.getData(at: 0, length: response.body.readableBytes))
    let raw = try JSONSerialization.jsonObject(with: data)
    return try XCTUnwrap(raw as? [String: Any])
}
