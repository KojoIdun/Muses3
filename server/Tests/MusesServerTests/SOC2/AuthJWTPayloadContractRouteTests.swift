import XCTest
import XCTVapor
import Fluent
import FluentSQLiteDriver
import Foundation
@testable import MusesServer

final class AuthJWTPayloadContractRouteTests: XCTestCase {
    func testLoginSuccessPayloadUsesJWTAndRefreshKeysOnly() async throws {
        let app = try await makeAuthPayloadContractApp()
        defer { app.shutdown() }

        let password = "Password123!"
        let user = try await createAuthPayloadUser(
            on: app.db,
            username: "jwt-login-user",
            password: password,
            emailVerified: true
        )
        try await createRecentVerifiedEmailCode(userID: try XCTUnwrap(user.id), on: app.db)

        try await app.testing().test(
            .POST,
            "/auth/login",
            beforeRequest: { req in
                try req.content.encode([
                    "username": "jwt-login-user",
                    "password": password
                ])
            },
            afterResponse: { response async throws in
                XCTAssertEqual(response.status, .ok)
                let payload = try decodeJSONObject(response)

                XCTAssertEqual(payload["verificationRequired"] as? Bool, false)
                XCTAssertNotNil(payload["accessToken"])
                XCTAssertNotNil(payload["accessTokenExpiresAt"])
                XCTAssertNotNil(payload["refreshToken"])
                XCTAssertNotNil(payload["refreshTokenExpiresAt"])
                XCTAssertNil(payload["token"], "Legacy token response key must remain removed")
                XCTAssertNil(payload["expiresAt"], "Legacy expiresAt response key must remain removed")
            }
        )
    }

    func testLoginVerificationRequiredPayloadStillOmitsLegacyFields() async throws {
        let app = try await makeAuthPayloadContractApp()
        defer { app.shutdown() }

        let password = "Password123!"
        _ = try await createAuthPayloadUser(
            on: app.db,
            username: "verify-required-user",
            password: password,
            emailVerified: false
        )

        try await app.testing().test(
            .POST,
            "/auth/login",
            beforeRequest: { req in
                try req.content.encode([
                    "username": "verify-required-user",
                    "password": password
                ])
            },
            afterResponse: { response async throws in
                XCTAssertEqual(response.status, .ok)
                let payload = try decodeJSONObject(response)

                XCTAssertEqual(payload["verificationRequired"] as? Bool, true)
                XCTAssertEqual(payload["verificationType"] as? String, "email")
                XCTAssertNil(payload["accessToken"])
                XCTAssertNil(payload["refreshToken"])
                XCTAssertNil(payload["token"], "Legacy token key must remain removed for verification-required responses")
                XCTAssertNil(payload["expiresAt"], "Legacy expiresAt key must remain removed for verification-required responses")
            }
        )
    }

    func testVerifySuccessPayloadUsesJWTAndRefreshKeysOnly() async throws {
        let app = try await makeAuthPayloadContractApp()
        defer { app.shutdown() }

        let password = "Password123!"
        let user = try await createAuthPayloadUser(
            on: app.db,
            username: "verify-complete-user",
            password: password,
            emailVerified: false
        )
        let userID = try XCTUnwrap(user.id)
        let rawCode = "123456"
        try await createPendingEmailCode(
            userID: userID,
            rawCode: rawCode,
            on: app.db
        )

        try await app.testing().test(
            .POST,
            "/auth/verify",
            beforeRequest: { req in
                try req.content.encode([
                    "userId": userID.uuidString,
                    "code": rawCode,
                    "type": "email"
                ])
            },
            afterResponse: { response async throws in
                XCTAssertEqual(response.status, .ok)
                let payload = try decodeJSONObject(response)

                XCTAssertEqual(payload["verificationRequired"] as? Bool, false)
                XCTAssertNotNil(payload["accessToken"])
                XCTAssertNotNil(payload["accessTokenExpiresAt"])
                XCTAssertNotNil(payload["refreshToken"])
                XCTAssertNotNil(payload["refreshTokenExpiresAt"])
                XCTAssertNil(payload["token"], "Legacy token response key must remain removed for /auth/verify")
                XCTAssertNil(payload["expiresAt"], "Legacy expiresAt response key must remain removed for /auth/verify")
            }
        )
    }
}

private func makeAuthPayloadContractApp() async throws -> Application {
    let app = Application(.testing)
    app.databases.use(.sqlite(.memory), as: .sqlite)
    app.migrations.add(CreateUser())
    app.migrations.add(CreateSession())
    app.migrations.add(AddSessionSecurityColumns())
    app.migrations.add(CreateVerificationCode())
    app.migrations.add(CreateRefreshTokenFamily())
    try await app.autoMigrate()
    try app.register(collection: AuthController())
    return app
}

@discardableResult
private func createAuthPayloadUser(
    on database: any Database,
    username: String,
    password: String,
    emailVerified: Bool
) async throws -> User {
    let hash = try PasswordHasher.hash(plaintext: password)
    let user = User(
        username: username,
        email: "\(username)@example.com",
        passwordHash: hash,
        emailVerified: emailVerified
    )
    try await user.create(on: database)
    return user
}

private func createRecentVerifiedEmailCode(
    userID: UUID,
    on database: any Database
) async throws {
    let code = VerificationCode(
        userID: userID,
        codeHash: try Bcrypt.hash("already-used"),
        type: "email",
        expiresAt: Date().addingTimeInterval(300),
        resendAfter: Date().addingTimeInterval(-60)
    )
    code.verified = true
    try await code.create(on: database)
}

private func createPendingEmailCode(
    userID: UUID,
    rawCode: String,
    on database: any Database
) async throws {
    let code = VerificationCode(
        userID: userID,
        codeHash: try Bcrypt.hash(rawCode),
        type: "email",
        expiresAt: Date().addingTimeInterval(300),
        resendAfter: Date().addingTimeInterval(-60)
    )
    try await code.create(on: database)
}

private func decodeJSONObject(_ response: XCTHTTPResponse) throws -> [String: Any] {
    let data = try XCTUnwrap(response.body.getData(at: 0, length: response.body.readableBytes))
    let raw = try JSONSerialization.jsonObject(with: data)
    return try XCTUnwrap(raw as? [String: Any])
}
