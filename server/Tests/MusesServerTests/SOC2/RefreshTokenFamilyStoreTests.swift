import XCTest
import Fluent
import FluentSQLiteDriver
@testable import MusesServer

final class RefreshTokenFamilyStoreTests: XCTestCase {
    func testIssueTokenPersistsHashedRecordAndReturnsPlaintextToken() async throws {
        let app = try await makeFamilyStoreApp()
        defer { app.shutdown() }

        let user = try await createFamilyStoreUser(on: app.db, username: "family-issue")
        let request = Request(application: app, on: app.eventLoopGroup.next())

        let issued = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(user.id),
            expiresAt: Date().addingTimeInterval(3600),
            req: request
        )

        XCTAssertFalse(issued.plaintextToken.isEmpty)

        let rows = try await RefreshTokenFamily.query(on: app.db).all()
        XCTAssertEqual(rows.count, 1)
        XCTAssertNotEqual(rows[0].tokenHash, issued.plaintextToken)
        XCTAssertNil(rows[0].revokedAt)
        XCTAssertEqual(rows[0].familyID, issued.familyID)
    }

    func testFindActiveMatchReturnsMatchingRowForValidToken() async throws {
        let app = try await makeFamilyStoreApp()
        defer { app.shutdown() }

        let user = try await createFamilyStoreUser(on: app.db, username: "family-match")
        let request = Request(application: app, on: app.eventLoopGroup.next())

        let issued = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(user.id),
            expiresAt: Date().addingTimeInterval(3600),
            req: request
        )

        let matched = try await RefreshTokenFamilyStore.findActiveMatch(
            refreshToken: issued.plaintextToken,
            req: request
        )

        XCTAssertNotNil(matched)
        XCTAssertEqual(matched?.familyID, issued.familyID)
    }

    func testFindActiveMatchIgnoresRevokedOrExpiredRows() async throws {
        let app = try await makeFamilyStoreApp()
        defer { app.shutdown() }

        let user = try await createFamilyStoreUser(on: app.db, username: "family-expired")
        let request = Request(application: app, on: app.eventLoopGroup.next())

        let expired = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(user.id),
            expiresAt: Date().addingTimeInterval(-60),
            req: request
        )
        let active = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(user.id),
            expiresAt: Date().addingTimeInterval(3600),
            req: request
        )

        let expiredMatch = try await RefreshTokenFamilyStore.findActiveMatch(
            refreshToken: expired.plaintextToken,
            req: request
        )
        XCTAssertNil(expiredMatch)

        let activeMatch = try await RefreshTokenFamilyStore.findActiveMatch(
            refreshToken: active.plaintextToken,
            req: request
        )
        XCTAssertNotNil(activeMatch)

        guard let activeRow = activeMatch else {
            return XCTFail("Expected active token to resolve to stored family row")
        }

        try await RefreshTokenFamilyStore.markRotated(
            activeRow,
            replacementFamilyID: UUID(),
            req: request
        )

        let revokedMatch = try await RefreshTokenFamilyStore.findActiveMatch(
            refreshToken: active.plaintextToken,
            req: request
        )
        XCTAssertNil(revokedMatch)
    }

    func testMarkReuseDetectedRevokesEntireFamilyAndSetsReuseTimestamp() async throws {
        let app = try await makeFamilyStoreApp()
        defer { app.shutdown() }

        let user = try await createFamilyStoreUser(on: app.db, username: "family-reuse")
        let request = Request(application: app, on: app.eventLoopGroup.next())
        let familyID = UUID()

        _ = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(user.id),
            familyID: familyID,
            expiresAt: Date().addingTimeInterval(3600),
            req: request
        )
        _ = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(user.id),
            familyID: familyID,
            expiresAt: Date().addingTimeInterval(7200),
            req: request
        )

        let affected = try await RefreshTokenFamilyStore.markReuseDetected(
            familyID: familyID,
            req: request
        )
        XCTAssertEqual(affected, 2)

        let rows = try await RefreshTokenFamily.query(on: app.db)
            .filter(\.$familyID == familyID)
            .all()

        XCTAssertEqual(rows.count, 2)
        XCTAssertTrue(rows.allSatisfy { $0.revokedAt != nil })
        XCTAssertTrue(rows.allSatisfy { $0.reuseDetectedAt != nil })
    }

    func testRevokeAllForUserOnlyTouchesTargetUsersActiveRows() async throws {
        let app = try await makeFamilyStoreApp()
        defer { app.shutdown() }

        let firstUser = try await createFamilyStoreUser(on: app.db, username: "family-u1")
        let secondUser = try await createFamilyStoreUser(on: app.db, username: "family-u2")
        let request = Request(application: app, on: app.eventLoopGroup.next())

        _ = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(firstUser.id),
            expiresAt: Date().addingTimeInterval(3600),
            req: request
        )
        _ = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(firstUser.id),
            expiresAt: Date().addingTimeInterval(3600),
            req: request
        )
        _ = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(secondUser.id),
            expiresAt: Date().addingTimeInterval(3600),
            req: request
        )

        let revokedCount = try await RefreshTokenFamilyStore.revokeAllForUser(
            userID: try XCTUnwrap(firstUser.id),
            req: request
        )
        XCTAssertEqual(revokedCount, 2)

        let firstRows = try await RefreshTokenFamily.query(on: app.db)
            .filter(\.$user.$id == try XCTUnwrap(firstUser.id))
            .all()
        XCTAssertTrue(firstRows.allSatisfy { $0.revokedAt != nil })

        let secondRows = try await RefreshTokenFamily.query(on: app.db)
            .filter(\.$user.$id == try XCTUnwrap(secondUser.id))
            .all()
        XCTAssertTrue(secondRows.allSatisfy { $0.revokedAt == nil })
    }
}

private func makeFamilyStoreApp() async throws -> Application {
    let app = Application(.testing)
    app.databases.use(.sqlite(.memory), as: .sqlite)
    app.migrations.add(CreateUser())
    app.migrations.add(CreateRefreshTokenFamily())
    try await app.autoMigrate()
    return app
}

@discardableResult
private func createFamilyStoreUser(on database: any Database, username: String) async throws -> User {
    let user = User(
        username: username,
        email: "\(username)@example.com",
        passwordHash: "bcrypt-hash"
    )
    try await user.create(on: database)
    return user
}
