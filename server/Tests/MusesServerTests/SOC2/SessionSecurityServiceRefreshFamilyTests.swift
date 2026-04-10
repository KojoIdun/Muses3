import XCTest
import Fluent
import FluentSQLiteDriver
@testable import MusesServer

final class SessionSecurityServiceRefreshFamilyTests: XCTestCase {
    func testRotateRefreshFamilyTokenRejectsWhitespaceInput() async throws {
        let app = try await makeFamilyServiceApp()
        defer { app.shutdown() }

        let request = Request(application: app, on: app.eventLoopGroup.next())

        do {
            _ = try await SessionSecurityService.rotateRefreshFamilyToken(refreshToken: "   ", req: request)
            XCTFail("Expected whitespace refresh token to fail")
        } catch let abort as Abort {
            XCTAssertEqual(abort.status, .badRequest)
        }
    }

    func testRotateRefreshFamilyTokenRejectsUnknownToken() async throws {
        let app = try await makeFamilyServiceApp()
        defer { app.shutdown() }

        let request = Request(application: app, on: app.eventLoopGroup.next())

        do {
            _ = try await SessionSecurityService.rotateRefreshFamilyToken(refreshToken: "rt_v1.unknown", req: request)
            XCTFail("Expected unknown refresh token to fail")
        } catch let abort as Abort {
            XCTAssertEqual(abort.status, .unauthorized)
        }
    }

    func testRotateRefreshFamilyTokenIssuesReplacementAndRevokesOriginal() async throws {
        let app = try await makeFamilyServiceApp()
        defer { app.shutdown() }

        let user = try await createFamilyServiceUser(on: app.db, username: "rotate-family")
        let request = Request(application: app, on: app.eventLoopGroup.next())

        let issued = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(user.id),
            familyID: UUID(),
            expiresAt: Date().addingTimeInterval(3600),
            req: request
        )

        let rotated = try await SessionSecurityService.rotateRefreshFamilyToken(
            refreshToken: issued.plaintextToken,
            req: request
        )

        XCTAssertFalse(rotated.plaintextToken.isEmpty)
        XCTAssertEqual(rotated.familyID, issued.familyID)
        XCTAssertNotEqual(rotated.plaintextToken, issued.plaintextToken)

        let rows = try await RefreshTokenFamily.query(on: app.db)
            .filter(\.$familyID == issued.familyID)
            .all()
        XCTAssertEqual(rows.count, 2)

        let revokedRows = rows.filter { $0.revokedAt != nil }
        let activeRows = rows.filter { $0.revokedAt == nil }
        XCTAssertEqual(revokedRows.count, 1)
        XCTAssertEqual(activeRows.count, 1)
    }

    func testRotateRefreshFamilyTokenRejectsExpiredToken() async throws {
        let app = try await makeFamilyServiceApp()
        defer { app.shutdown() }

        let user = try await createFamilyServiceUser(on: app.db, username: "expired-family")
        let request = Request(application: app, on: app.eventLoopGroup.next())

        let issued = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(user.id),
            familyID: UUID(),
            expiresAt: Date().addingTimeInterval(-30),
            req: request
        )

        do {
            _ = try await SessionSecurityService.rotateRefreshFamilyToken(
                refreshToken: issued.plaintextToken,
                req: request
            )
            XCTFail("Expected expired token to fail")
        } catch let abort as Abort {
            XCTAssertEqual(abort.status, .unauthorized)
        }

        let rows = try await RefreshTokenFamily.query(on: app.db)
            .filter(\.$familyID == issued.familyID)
            .all()
        XCTAssertEqual(rows.count, 1)
    }

    func testRotateRefreshFamilyTokenMarksFamilyOnReuseDetection() async throws {
        let app = try await makeFamilyServiceApp()
        defer { app.shutdown() }

        let user = try await createFamilyServiceUser(on: app.db, username: "reuse-family")
        let request = Request(application: app, on: app.eventLoopGroup.next())
        let familyID = UUID()

        let first = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(user.id),
            familyID: familyID,
            expiresAt: Date().addingTimeInterval(3600),
            req: request
        )

        _ = try await SessionSecurityService.rotateRefreshFamilyToken(
            refreshToken: first.plaintextToken,
            req: request
        )

        // Replay the old token. It should now be treated as reuse.
        do {
            _ = try await SessionSecurityService.rotateRefreshFamilyToken(
                refreshToken: first.plaintextToken,
                req: request
            )
            XCTFail("Expected reused token to fail")
        } catch let abort as Abort {
            XCTAssertEqual(abort.status, .unauthorized)
        }

        let rows = try await RefreshTokenFamily.query(on: app.db)
            .filter(\.$familyID == familyID)
            .all()
        XCTAssertTrue(rows.allSatisfy { $0.reuseDetectedAt != nil || $0.revokedAt != nil })
    }

    func testRevokeRefreshFamiliesForUserRevokesOnlyTargetUserRows() async throws {
        let app = try await makeFamilyServiceApp()
        defer { app.shutdown() }

        let userA = try await createFamilyServiceUser(on: app.db, username: "revoke-a")
        let userB = try await createFamilyServiceUser(on: app.db, username: "revoke-b")
        let request = Request(application: app, on: app.eventLoopGroup.next())

        _ = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(userA.id),
            familyID: UUID(),
            expiresAt: Date().addingTimeInterval(3600),
            req: request
        )
        _ = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(userA.id),
            familyID: UUID(),
            expiresAt: Date().addingTimeInterval(3600),
            req: request
        )
        _ = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(userB.id),
            familyID: UUID(),
            expiresAt: Date().addingTimeInterval(3600),
            req: request
        )

        let count = try await SessionSecurityService.revokeRefreshFamiliesForUser(
            userID: try XCTUnwrap(userA.id),
            req: request
        )
        XCTAssertEqual(count, 2)

        let rowsA = try await RefreshTokenFamily.query(on: app.db)
            .filter(\.$user.$id == try XCTUnwrap(userA.id))
            .all()
        XCTAssertTrue(rowsA.allSatisfy { $0.revokedAt != nil })

        let rowsB = try await RefreshTokenFamily.query(on: app.db)
            .filter(\.$user.$id == try XCTUnwrap(userB.id))
            .all()
        XCTAssertTrue(rowsB.allSatisfy { $0.revokedAt == nil })
    }

    func testRotateRefreshFamilyTokenRejectsWhenFamilyAbsoluteLifetimeExceeded() async throws {
        let app = try await makeFamilyServiceApp()
        defer { app.shutdown() }

        let user = try await createFamilyServiceUser(on: app.db, username: "old-family")
        let request = Request(application: app, on: app.eventLoopGroup.next())
        let familyID = UUID()

        let oldHash = try TokenGenerator.hashRefreshToken("rt_v1.oldtoken")
        let oldRow = RefreshTokenFamily(
            userID: try XCTUnwrap(user.id),
            familyID: familyID,
            tokenHash: oldHash,
            issuedAt: Date().addingTimeInterval(-(60 * 60 * 24 * 400)),
            expiresAt: Date().addingTimeInterval(3600)
        )
        try await oldRow.save(on: app.db)

        let activeIssued = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(user.id),
            familyID: familyID,
            expiresAt: Date().addingTimeInterval(3600),
            req: request
        )

        do {
            _ = try await SessionSecurityService.rotateRefreshFamilyToken(
                refreshToken: activeIssued.plaintextToken,
                req: request
            )
            XCTFail("Expected lifetime-exceeded family to fail")
        } catch let abort as Abort {
            XCTAssertEqual(abort.status, .unauthorized)
        }

        let rows = try await RefreshTokenFamily.query(on: app.db)
            .filter(\.$familyID == familyID)
            .all()
        XCTAssertTrue(rows.allSatisfy { $0.revokedAt != nil })
    }
}

private func makeFamilyServiceApp() async throws -> Application {
    let app = Application(.testing)
    app.databases.use(.sqlite(.memory), as: .sqlite)
    app.migrations.add(CreateUser())
    app.migrations.add(CreateRefreshTokenFamily())
    try await app.autoMigrate()
    return app
}

@discardableResult
private func createFamilyServiceUser(on database: any Database, username: String) async throws -> User {
    let user = User(
        username: username,
        email: "\(username)@example.com",
        passwordHash: "bcrypt-hash"
    )
    try await user.create(on: database)
    return user
}
