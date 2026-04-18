import Fluent
import SQLKit
import Vapor

/// Persistence helper for hashed refresh-token family records.
enum RefreshTokenFamilyStore {

    // MARK: - Core Database API (accepts any Database — safe to use inside transactions)

    /// Creates and stores a new refresh-token family row and returns plaintext token.
    @discardableResult
    static func issueToken(
        userID: UUID,
        familyID: UUID = UUID(),
        expiresAt: Date,
        on db: any Database
    ) async throws -> IssuedRefreshToken {
        let pair = try TokenGenerator.issueHashedRefreshTokenPair()
        let lookupHash = TokenGenerator.lookupHash(forRefreshToken: pair.plaintextToken)

        let row = RefreshTokenFamily(
            userID: userID,
            familyID: familyID,
            tokenHash: pair.hashedToken,
            tokenLookupHash: lookupHash,
            issuedAt: Date(),
            expiresAt: expiresAt,
            revokedAt: nil,
            replacedByFamilyID: nil,
            reuseDetectedAt: nil
        )

        try await row.save(on: db)

        return IssuedRefreshToken(
            plaintextToken: pair.plaintextToken,
            userID: userID,
            familyID: row.familyID,
            recordID: row.id,
            expiresAt: row.expiresAt
        )
    }

    /// Matches an incoming plaintext refresh token against active family rows.
    ///
    /// Pass `lockForUpdate: true` when calling from inside a database transaction
    /// to acquire a row-level write lock, preventing concurrent rotations of the
    /// same token from both succeeding (TOCTOU race).
    static func findActiveMatch(
        refreshToken: String,
        on db: any Database,
        lockForUpdate: Bool = false
    ) async throws -> RefreshTokenFamily? {
        let normalized = refreshToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard normalized.isEmpty == false else { return nil }
        guard let parsed = TokenGenerator.parseRefreshToken(normalized) else { return nil }
        guard let lookupHash = TokenGenerator.lookupHash(forRefreshToken: parsed.raw) else { return nil }

        let indexedCandidates: [RefreshTokenFamily]

        if lockForUpdate, let sqlDb = db as? any SQLDatabase {
            // FluentKit has no QueryBuilder.lock() API; use raw SQL for SELECT FOR UPDATE.
            // This acquires row-level write locks to prevent TOCTOU races during token rotation.
            struct LockedRow: Decodable { let id: UUID }
            let locked = try await sqlDb
                .raw("SELECT id FROM refresh_token_families WHERE token_lookup_hash = \(bind: lookupHash) AND expires_at > NOW() AND revoked_at IS NULL FOR UPDATE")
                .all(decoding: LockedRow.self)
            guard !locked.isEmpty else { return nil }
            indexedCandidates = try await RefreshTokenFamily.query(on: db)
                .filter(\.$id ~~ locked.map(\.id))
                .all()
        } else {
            indexedCandidates = try await RefreshTokenFamily.query(on: db)
                .filter(\.$tokenLookupHash == lookupHash)
                .filter(\.$expiresAt > Date())
                .filter(\.$revokedAt == nil)
                .all()
        }

        for candidate in indexedCandidates {
            if try TokenGenerator.verifyRefreshToken(parsed.raw, matches: candidate.tokenHash) {
                return candidate
            }
        }

        return nil
    }

    /// Marks a token row as rotated and links it to replacement family ID.
    static func markRotated(
        _ row: RefreshTokenFamily,
        replacementFamilyID: UUID,
        revokedAt: Date = Date(),
        on db: any Database
    ) async throws {
        row.revokedAt = revokedAt
        row.replacedByFamilyID = replacementFamilyID
        try await row.save(on: db)
    }

    /// Marks all rows in a family as compromised/reused.
    ///
    /// Returns affected row count for diagnostics and telemetry assertions.
    @discardableResult
    static func markReuseDetected(
        familyID: UUID,
        detectedAt: Date = Date(),
        on db: any Database
    ) async throws -> Int {
        let familyRows = try await RefreshTokenFamily.query(on: db)
            .filter(\.$familyID == familyID)
            .all()

        for row in familyRows {
            if row.reuseDetectedAt == nil {
                row.reuseDetectedAt = detectedAt
            }
            if row.revokedAt == nil {
                row.revokedAt = detectedAt
            }
            try await row.save(on: db)
        }

        return familyRows.count
    }

    /// Returns the first-issued timestamp for a token family lineage.
    static func oldestIssuedAt(
        familyID: UUID,
        on db: any Database
    ) async throws -> Date? {
        let firstRow = try await RefreshTokenFamily.query(on: db)
            .filter(\.$familyID == familyID)
            .sort(\.$issuedAt, .ascending)
            .first()
        return firstRow?.issuedAt
    }

    /// Revokes all active rows for a user.
    ///
    /// This is designed for logout-all / account-security flows.
    @discardableResult
    static func revokeAllForUser(
        userID: UUID,
        reasonTimestamp: Date = Date(),
        on db: any Database
    ) async throws -> Int {
        let rows = try await RefreshTokenFamily.query(on: db)
            .filter(\.$user.$id == userID)
            .filter(\.$revokedAt == nil)
            .all()

        for row in rows {
            row.revokedAt = reasonTimestamp
            try await row.save(on: db)
        }

        return rows.count
    }

    // MARK: - Request-scoped convenience wrappers (thin pass-through to req.db, for tests and non-transactional callers)

    @discardableResult
    static func issueToken(userID: UUID, familyID: UUID = UUID(), expiresAt: Date, req: Request) async throws -> IssuedRefreshToken {
        try await issueToken(userID: userID, familyID: familyID, expiresAt: expiresAt, on: req.db)
    }

    static func findActiveMatch(refreshToken: String, req: Request) async throws -> RefreshTokenFamily? {
        try await findActiveMatch(refreshToken: refreshToken, on: req.db, lockForUpdate: false)
    }

    static func markRotated(_ row: RefreshTokenFamily, replacementFamilyID: UUID, revokedAt: Date = Date(), req: Request) async throws {
        try await markRotated(row, replacementFamilyID: replacementFamilyID, revokedAt: revokedAt, on: req.db)
    }

    @discardableResult
    static func markReuseDetected(familyID: UUID, detectedAt: Date = Date(), req: Request) async throws -> Int {
        try await markReuseDetected(familyID: familyID, detectedAt: detectedAt, on: req.db)
    }

    static func oldestIssuedAt(familyID: UUID, req: Request) async throws -> Date? {
        try await oldestIssuedAt(familyID: familyID, on: req.db)
    }

    @discardableResult
    static func revokeAllForUser(userID: UUID, reasonTimestamp: Date = Date(), req: Request) async throws -> Int {
        try await revokeAllForUser(userID: userID, reasonTimestamp: reasonTimestamp, on: req.db)
    }
}

struct IssuedRefreshToken: Sendable {
    let plaintextToken: String
    let userID: UUID
    let familyID: UUID
    let recordID: UUID?
    let expiresAt: Date
}
