import Foundation
import XCTest
import Fluent
import FluentSQLiteDriver
import Vapor
@testable import MusesServer

final class RefreshTokenLookupHashTests: XCTestCase {
    func testLookupHashDeterministicForSameToken() {
        let token = TokenGenerator.issueRefreshToken()
        let first = TokenGenerator.lookupHash(forRefreshToken: token)
        let second = TokenGenerator.lookupHash(forRefreshToken: token)

        XCTAssertNotNil(first)
        XCTAssertEqual(first, second)
        XCTAssertEqual(first?.count, 64)
    }

    func testLookupHashDiffersAcrossDifferentTokens() {
        let firstToken = TokenGenerator.issueRefreshToken()
        let secondToken = TokenGenerator.issueRefreshToken()

        let firstHash = TokenGenerator.lookupHash(forRefreshToken: firstToken)
        let secondHash = TokenGenerator.lookupHash(forRefreshToken: secondToken)

        XCTAssertNotNil(firstHash)
        XCTAssertNotNil(secondHash)
        XCTAssertNotEqual(firstHash, secondHash)
    }

    func testLookupHashReturnsNilForInvalidTokenFormat() {
        XCTAssertNil(TokenGenerator.lookupHash(forRefreshToken: "legacy-session-token"))
        XCTAssertNil(TokenGenerator.lookupHash(forRefreshToken: "rt_v2.bad"))
        XCTAssertNil(TokenGenerator.lookupHash(forRefreshToken: "rt_v1.short"))
    }

    func testIssueTokenPersistsLookupHash() async throws {
        let app = try await makeLookupApp()
        defer { app.shutdown() }

        let user = try await createLookupUser(on: app.db, username: "lookup-issue")
        let request = Request(application: app, on: app.eventLoopGroup.next())

        let issued = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(user.id),
            expiresAt: Date().addingTimeInterval(3600),
            req: request
        )

        let rows = try await RefreshTokenFamily.query(on: app.db).all()
        XCTAssertEqual(rows.count, 1)

        let expectedLookup = TokenGenerator.lookupHash(forRefreshToken: issued.plaintextToken)
        XCTAssertEqual(rows[0].tokenLookupHash, expectedLookup)
    }

    func testFindActiveMatchUsesLookupHashPath() async throws {
        let app = try await makeLookupApp()
        defer { app.shutdown() }

        let user = try await createLookupUser(on: app.db, username: "lookup-match")
        let request = Request(application: app, on: app.eventLoopGroup.next())

        let issued = try await RefreshTokenFamilyStore.issueToken(
            userID: try XCTUnwrap(user.id),
            expiresAt: Date().addingTimeInterval(3600),
            req: request
        )

        // Insert additional active rows that should be excluded by lookup hash.
        for index in 0..<10 {
            _ = try await RefreshTokenFamilyStore.issueToken(
                userID: try XCTUnwrap(user.id),
                familyID: UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", index + 1)) ?? UUID(),
                expiresAt: Date().addingTimeInterval(7200),
                req: request
            )
        }

        let matched = try await RefreshTokenFamilyStore.findActiveMatch(
            refreshToken: issued.plaintextToken,
            req: request
        )

        XCTAssertNotNil(matched)
        XCTAssertEqual(matched?.familyID, issued.familyID)
    }

    func testFindActiveMatchFallsBackToLegacyRowsWithoutLookupHash() async throws {
        let app = try await makeLookupApp()
        defer { app.shutdown() }

        let user = try await createLookupUser(on: app.db, username: "lookup-legacy")
        let request = Request(application: app, on: app.eventLoopGroup.next())

        let pair = try TokenGenerator.issueHashedRefreshTokenPair()
        let familyID = UUID()

        let legacyRow = RefreshTokenFamily(
            userID: try XCTUnwrap(user.id),
            familyID: familyID,
            tokenHash: pair.hashedToken,
            tokenLookupHash: nil,
            issuedAt: Date(),
            expiresAt: Date().addingTimeInterval(3600)
        )
        try await legacyRow.save(on: app.db)

        let matched = try await RefreshTokenFamilyStore.findActiveMatch(
            refreshToken: pair.plaintextToken,
            req: request
        )

        XCTAssertNotNil(matched)
        XCTAssertEqual(matched?.familyID, familyID)
        XCTAssertNil(matched?.tokenLookupHash)
    }

    func testFindActiveMatchReturnsNilWhenLookupHashMatchesButBcryptDoesNot() async throws {
        let app = try await makeLookupApp()
        defer { app.shutdown() }

        let user = try await createLookupUser(on: app.db, username: "lookup-mismatch")
        let request = Request(application: app, on: app.eventLoopGroup.next())

        let validToken = TokenGenerator.issueRefreshToken()
        let validLookup = try XCTUnwrap(TokenGenerator.lookupHash(forRefreshToken: validToken))

        // Save row with matching lookup hash but hash for a different token.
        let differentToken = TokenGenerator.issueRefreshToken()
        let differentHash = try TokenGenerator.hashRefreshToken(differentToken)

        let row = RefreshTokenFamily(
            userID: try XCTUnwrap(user.id),
            familyID: UUID(),
            tokenHash: differentHash,
            tokenLookupHash: validLookup,
            issuedAt: Date(),
            expiresAt: Date().addingTimeInterval(3600)
        )
        try await row.save(on: app.db)

        let matched = try await RefreshTokenFamilyStore.findActiveMatch(
            refreshToken: validToken,
            req: request
        )

        XCTAssertNil(matched)
    }

    func testLookupHashNormalizationHandlesWhitespaceInput() {
        let token = TokenGenerator.issueRefreshToken()
        let trimmedHash = TokenGenerator.lookupHash(forRefreshToken: token)
        let wrappedHash = TokenGenerator.lookupHash(forRefreshToken: "  \(token)  ")

        XCTAssertEqual(trimmedHash, wrappedHash)
    }

    func testLookupHashRejectsBodyWithInvalidCharacters() {
        let fake = "rt_v1." + String(repeating: "*", count: 44)
        XCTAssertNil(TokenGenerator.lookupHash(forRefreshToken: fake))
    }
}

private func makeLookupApp() async throws -> Application {
    let app = Application(.testing)
    app.databases.use(.sqlite(.memory), as: .sqlite)
    app.migrations.add(CreateUser())
    app.migrations.add(CreateRefreshTokenFamily())
    app.migrations.add(AddRefreshTokenLookupHashToFamily())
    try await app.autoMigrate()
    return app
}

@discardableResult
private func createLookupUser(on database: any Database, username: String) async throws -> User {
    let user = User(
        username: username,
        email: "\(username)@example.com",
        passwordHash: "bcrypt-hash"
    )
    try await user.create(on: database)
    return user
}
