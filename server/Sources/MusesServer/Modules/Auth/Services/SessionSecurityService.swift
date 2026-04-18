import Foundation
import Fluent
import Crypto
import Vapor

enum SessionSecurityService {
    struct CurrentSessionIdentity: Sendable {
        let sessionID: UUID?
    }

    struct IssuedAuthSessionBundle: Sendable {
        let sessionID: UUID
        let accessToken: String
        let accessTokenExpiresAt: Date
        let refreshToken: String
        let refreshTokenExpiresAt: Date
    }

    private static let sessionIssueReason = "issued"
    private static let sessionRefreshReason = "refresh_rotated"

    static func issueSession(userID: UUID, req: Request) async throws -> Session {
        let maxSessions = AppConfig.Auth.maxConcurrentSessions

        let activeSessions = try await Session.query(on: req.db)
            .filter(\.$user.$id == userID)
            .filter(\.$expiresAt > Date())
            .filter(\.$revokedAt == nil)
            .sort(\.$createdAt, .ascending)
            .all()

        let sessionsToRevokeCount = max(activeSessions.count - maxSessions + 1, 0)
        if sessionsToRevokeCount > 0 {
            let toRevoke = activeSessions.prefix(sessionsToRevokeCount)
            for session in toRevoke {
                session.revokedAt = Date()
                session.revokedReason = "concurrent_session_limit"
                try await session.save(on: req.db)
                await SessionAuditService.record(
                    userID: userID,
                    sessionID: session.id,
                    eventType: SessionAuditEvent.revokedConcurrentLimit.rawValue,
                    metadata: [
                        "reason": "concurrent_session_limit",
                        "max_sessions": String(maxSessions)
                    ],
                    on: req.db,
                    logger: req.logger
                )
            }
        }

        let token = TokenGenerator.issueSessionHandle()
        let now = Date()
        let expiresAt = sessionExpiryDate(from: now)
        let metadata = sessionRequestMetadata(from: req)
        let session = Session(
            userID: userID,
            token: token,
            expiresAt: expiresAt,
            lastSeenAt: now,
            deviceName: metadata.deviceName,
            clientPlatform: metadata.clientPlatform,
            clientVersion: metadata.clientVersion,
            lastIPHash: metadata.ipHash,
            lastUserAgentHash: metadata.userAgentHash
        )
        try await session.save(on: req.db)

        await SessionAuditService.record(
            userID: userID,
            sessionID: session.id,
            eventType: SessionAuditEvent.issued.rawValue,
            metadata: [
                "expires_at": ISO8601DateFormatter().string(from: expiresAt),
                "issued_reason": sessionIssueReason,
                "max_sessions": String(maxSessions)
            ],
            on: req.db,
            logger: req.logger
        )

        return session
    }

    static func issueAuthSessionBundle(userID: UUID, req: Request) async throws -> IssuedAuthSessionBundle {
        let session = try await issueSession(userID: userID, req: req)
        let sessionID = try unwrapSessionID(session.id)

        let refreshToken = try await RefreshTokenFamilyStore.issueToken(
            userID: userID,
            familyID: UUID(),
            expiresAt: TokenGenerator.defaultExpiry(),
            req: req
        )

        let accessToken = try JWTManager.issueAccessToken(
            userID: userID,
            sessionID: sessionID,
            scope: ["auth:full"]
        )
        let claims = try JWTManager.validateAccessToken(accessToken)
        let accessTokenExpiresAt = Date(timeIntervalSince1970: TimeInterval(claims.exp))

        return IssuedAuthSessionBundle(
            sessionID: sessionID,
            accessToken: accessToken,
            accessTokenExpiresAt: accessTokenExpiresAt,
            refreshToken: refreshToken.plaintextToken,
            refreshTokenExpiresAt: refreshToken.expiresAt
        )
    }

    static func listSessions(for userID: UUID, req: Request) async throws -> ListSessionsResponseDTO {
        let sessions = try await Session.query(on: req.db)
            .filter(\.$user.$id == userID)
            .sort(\.$createdAt, .descending)
            .limit(200)
            .all()

        let mapped = sessions.compactMap { session -> SessionListItemDTO? in
            guard let sessionID = session.id else { return nil }
            return SessionListItemDTO(
                sessionID: sessionID,
                expiresAt: session.expiresAt,
                createdAt: session.createdAt,
                lastSeenAt: session.lastSeenAt,
                deviceName: session.deviceName,
                clientPlatform: session.clientPlatform,
                clientVersion: session.clientVersion,
                revokedAt: session.revokedAt,
                revokedReason: session.revokedReason
            )
        }

        let activeCount = mapped.filter { $0.revokedAt == nil && $0.expiresAt > Date() }.count
        let revokedCount = mapped.filter { $0.revokedAt != nil }.count

        return ListSessionsResponseDTO(
            sessions: mapped,
            activeCount: activeCount,
            revokedCount: revokedCount
        )
    }

    static func revokeSession(
        userID: UUID,
        sessionID: UUID,
        reason: String?,
        req: Request
    ) async throws -> RevokeSessionResponseDTO {
        guard let session = try await Session.find(sessionID, on: req.db) else {
            throw Abort(.notFound, reason: "Session not found")
        }

        guard session.$user.id == userID else {
            throw Abort(.forbidden, reason: "Cannot revoke another user's session")
        }

        if session.revokedAt != nil {
            return RevokeSessionResponseDTO(
                sessionID: sessionID,
                revoked: true,
                reason: session.revokedReason ?? "already_revoked"
            )
        }

        let normalizedReason = normalizeRevocationReason(reason)
        session.revokedAt = Date()
        session.revokedReason = normalizedReason
        try await session.save(on: req.db)

        await SessionAuditService.record(
            userID: userID,
            sessionID: session.id,
            eventType: SessionAuditEvent.revokedUserRequest.rawValue,
            metadata: ["reason": normalizedReason],
            on: req.db,
            logger: req.logger
        )

        return RevokeSessionResponseDTO(
            sessionID: sessionID,
            revoked: true,
            reason: normalizedReason
        )
    }


    static func currentSessionIdentity(from req: Request) -> CurrentSessionIdentity {
        let token = req.headers.bearerAuthorization?.token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let token, token.isEmpty == false else {
            return CurrentSessionIdentity(sessionID: nil)
        }

        guard let claims = try? JWTManager.validateAccessToken(token) else {
            return CurrentSessionIdentity(sessionID: nil)
        }

        let sessionID = UUID(uuidString: claims.sid)
        return CurrentSessionIdentity(sessionID: sessionID)
    }

    static func revokeOtherSessions(
        userID: UUID,
        currentSessionID: UUID?,
        reason: String?,
        req: Request
    ) async throws -> RevokeOtherSessionsResponseDTO {
        guard currentSessionID != nil else {
            throw Abort(.unauthorized, reason: "Current JWT session is required")
        }
        let normalizedReason = normalizeRevocationReason(reason)

        // Bounded by concurrent session limit (AppConfig.Auth.maxConcurrentSessions)
        let sessions = try await Session.query(on: req.db)
            .filter(\.$user.$id == userID)
            .filter(\.$revokedAt == nil)
            .all()

        var revokedCount = 0
        var keptCurrent = false

        for session in sessions {
            if let currentSessionID, session.id == currentSessionID {
                keptCurrent = true
                continue
            }

            session.revokedAt = Date()
            session.revokedReason = normalizedReason
            try await session.save(on: req.db)
            revokedCount += 1

            await SessionAuditService.record(
                userID: userID,
                sessionID: session.id,
                eventType: SessionAuditEvent.revokedUserRequest.rawValue,
                metadata: ["reason": normalizedReason, "scope": "others_only"],
                on: req.db,
                logger: req.logger
            )
        }

        return RevokeOtherSessionsResponseDTO(
            revokedCount: revokedCount,
            keptCurrentSession: keptCurrent,
            reason: normalizedReason
        )
    }

    static func revokeAll(for userID: UUID, reason: String, req: Request) async throws -> Int {
        // Bounded by concurrent session limit (AppConfig.Auth.maxConcurrentSessions)
        let sessions = try await Session.query(on: req.db)
            .filter(\.$user.$id == userID)
            .filter(\.$revokedAt == nil)
            .all()

        for session in sessions {
            session.revokedAt = Date()
            session.revokedReason = reason
            try await session.save(on: req.db)

            await SessionAuditService.record(
                userID: userID,
                sessionID: session.id,
                eventType: SessionAuditEvent.revokedUserRequest.rawValue,
                metadata: ["reason": reason],
                on: req.db,
                logger: req.logger
            )
        }

        return sessions.count
    }

    static func normalizeRevocationReason(_ reason: String?) -> String {
        guard let reason else { return "user_requested_revoke" }

        let trimmed = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty == false else { return "user_requested_revoke" }

        let filtered = trimmed.lowercased().filter { char in
            char.isLetter || char.isNumber || char == "_" || char == "-" || char == " "
        }

        if filtered.isEmpty {
            return "user_requested_revoke"
        }

        return String(filtered.prefix(64)).replacingOccurrences(of: " ", with: "_")
    }

    static func rotateAuthTokenBundle(
        refreshToken: String,
        req: Request
    ) async throws -> RefreshSessionResponseDTO {
        let now = Date()
        let normalized = refreshToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard normalized.isEmpty == false else {
            throw Abort(.badRequest, reason: "Refresh token is required")
        }
        let rotatedFamilyToken = try await rotateRefreshFamilyToken(
            refreshToken: normalized,
            now: now,
            req: req
        )

        guard let familySessionID = rotatedFamilyToken.recordID else {
            throw Abort(.internalServerError, reason: "Refresh token row identifier missing after rotation")
        }
        let accessToken = try JWTManager.issueAccessToken(
            userID: rotatedFamilyToken.userID,
            sessionID: familySessionID,
            scope: ["auth:full"]
        )
        let claims = try JWTManager.validateAccessToken(accessToken)

        return RefreshSessionResponseDTO(
            accessToken: accessToken,
            accessTokenExpiresAt: Date(timeIntervalSince1970: TimeInterval(claims.exp)),
            refreshToken: rotatedFamilyToken.plaintextToken,
            refreshTokenExpiresAt: rotatedFamilyToken.expiresAt
        )
    }

    static func logoutCurrentSession(
        userID: UUID,
        currentSessionID: UUID?,
        req: Request
    ) async throws -> LogoutResponseDTO {
        guard let currentSessionID else {
            throw Abort(.unauthorized, reason: "Current JWT session is required")
        }

        let sessions = try await Session.query(on: req.db)
            .filter(\.$user.$id == userID)
            .filter(\.$id == currentSessionID)
            .filter(\.$revokedAt == nil)
            .all()

        for session in sessions {
            session.revokedAt = Date()
            session.revokedReason = "user_requested_logout"
            try await session.save(on: req.db)
        }

        // Additive migration behavior: revoke active hashed refresh-family rows too.
        let revokedFamilyCount = try await revokeRefreshFamiliesForUser(
            userID: userID,
            req: req
        )

        let reason: String
        if sessions.isEmpty && revokedFamilyCount == 0 {
            reason = "already_logged_out"
        } else {
            reason = "user_requested_logout"
        }

        return LogoutResponseDTO(loggedOut: true, reason: reason)
    }

    /// Rotates hashed refresh-family tokens.
    ///
    /// The critical section (lookup → reuse check → policy → issue → mark-rotated) runs
    /// inside a single database transaction with a FOR UPDATE row lock on the active token
    /// row. This prevents two concurrent requests carrying the same refresh token from both
    /// succeeding and triggering false reuse-detection (TOCTOU race).
    static func rotateRefreshFamilyToken(
        refreshToken: String,
        now: Date = Date(),
        req: Request
    ) async throws -> IssuedRefreshToken {
        let normalized = refreshToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard normalized.isEmpty == false else {
            throw Abort(.badRequest, reason: "Refresh token is required")
        }

        // All mutation of refresh-family rows happens atomically inside this transaction.
        // The FOR UPDATE lock in findActiveMatch prevents a second concurrent rotation of
        // the same token from reading a stale "active" state and issuing a duplicate token.
        let rotated: IssuedRefreshToken = try await req.db.transaction { db in
            guard let activeMatch = try await RefreshTokenFamilyStore.findActiveMatch(
                refreshToken: normalized,
                on: db,
                lockForUpdate: true
            ) else {
                throw Abort(.unauthorized, reason: "Invalid refresh token")
            }

            if activeMatch.reuseDetectedAt != nil || activeMatch.revokedAt != nil {
                _ = try await RefreshTokenFamilyStore.markReuseDetected(
                    familyID: activeMatch.familyID,
                    on: db
                )
                throw Abort(.unauthorized, reason: "Refresh token reuse detected")
            }

            let lineageIssuedAt = try await RefreshTokenFamilyStore.oldestIssuedAt(
                familyID: activeMatch.familyID,
                on: db
            ) ?? activeMatch.issuedAt

            do {
                let refreshSnapshot = AuthPolicy.RefreshFamilyLifetimeSnapshot(
                    lineageIssuedAt: lineageIssuedAt,
                    latestTokenIssuedAt: activeMatch.issuedAt,
                    tokenExpiresAt: activeMatch.expiresAt,
                    now: now
                )
                try AuthPolicy.enforceRefreshFamilyLifetime(refreshSnapshot)
            } catch {
                _ = try await RefreshTokenFamilyStore.markReuseDetected(
                    familyID: activeMatch.familyID,
                    on: db
                )
                throw error
            }

            do {
                try await enforceSessionLifetimesForRefreshRotation(
                    userID: activeMatch.$user.id,
                    db: db,
                    logger: req.logger,
                    now: now
                )
            } catch {
                _ = try await RefreshTokenFamilyStore.markReuseDetected(
                    familyID: activeMatch.familyID,
                    on: db
                )
                throw error
            }

            let newToken = try await RefreshTokenFamilyStore.issueToken(
                userID: activeMatch.$user.id,
                familyID: activeMatch.familyID,
                expiresAt: rotatedRefreshExpiry(from: activeMatch.expiresAt, now: now),
                on: db
            )

            try await RefreshTokenFamilyStore.markRotated(
                activeMatch,
                replacementFamilyID: newToken.familyID,
                on: db
            )

            return newToken
        }

        // Session activity update is intentionally outside the transaction — it is
        // a best-effort last-seen timestamp and must not gate the rotation result.
        try await upsertActiveSessionActivity(
            userID: rotated.userID,
            sessionID: try unwrapSessionID(rotated.recordID),
            req: req,
            now: now,
            reason: sessionRefreshReason
        )

        return rotated
    }

    @discardableResult
    static func revokeRefreshFamiliesForUser(
        userID: UUID,
        req: Request
    ) async throws -> Int {
        try await RefreshTokenFamilyStore.revokeAllForUser(
            userID: userID,
            req: req
        )
    }

}

private func unwrapSessionID(_ id: UUID?) throws -> UUID {
    guard let id else {
        throw Abort(.internalServerError, reason: "Session identifier missing after issuance")
    }
    return id
}

private extension SessionSecurityService {
    static func sessionExpiryDate(from now: Date) -> Date {
        now.addingTimeInterval(AuthPolicy.sessionIdleLifetime)
    }

    static func rotatedRefreshExpiry(from existing: Date, now: Date) -> Date {
        // Preserve original family expiry contract while avoiding extension beyond
        // current active token expiry.
        max(existing, now)
    }

    static func enforceSessionLifetimesForRefreshRotation(
        userID: UUID,
        db: any Database,
        logger: Logger,
        now: Date
    ) async throws {
        let activeSessions = try await Session.query(on: db)
            .filter(\.$user.$id == userID)
            .filter(\.$revokedAt == nil)
            .sort(\.$createdAt, .descending)
            .all()

        guard activeSessions.isEmpty == false else {
            throw Abort(.unauthorized, reason: "No active session available for refresh")
        }

        var hasPolicyCompliantSession = false
        for session in activeSessions {
            guard let createdAt = session.createdAt else {
                continue
            }
            let lastSeenAt = session.lastSeenAt ?? createdAt
            let snapshot = AuthPolicy.SessionLifetimeSnapshot(
                createdAt: createdAt,
                lastSeenAt: lastSeenAt,
                now: now
            )

            if let _ = try? AuthPolicy.enforceSessionLifetime(snapshot) {
                hasPolicyCompliantSession = true
                continue
            }

            session.revokedAt = now
            session.revokedReason = "session_lifetime_exceeded"
            try await session.save(on: db)

            await SessionAuditService.record(
                userID: userID,
                sessionID: session.id,
                eventType: SessionAuditEvent.revokedPolicy.rawValue,
                metadata: [
                    "reason": "session_lifetime_exceeded",
                    "created_at": ISO8601DateFormatter().string(from: createdAt),
                    "last_seen_at": ISO8601DateFormatter().string(from: lastSeenAt)
                ],
                on: db,
                logger: logger
            )
        }

        guard hasPolicyCompliantSession else {
            _ = try await RefreshTokenFamilyStore.revokeAllForUser(userID: userID, on: db)
            throw Abort(.unauthorized, reason: "Session lifetime exceeded")
        }
    }

    static func upsertActiveSessionActivity(
        userID: UUID,
        sessionID: UUID?,
        req: Request,
        now: Date,
        reason: String
    ) async throws {
        guard let sessionID else {
            return
        }

        if let existingSession = try await Session.find(sessionID, on: req.db), existingSession.$user.id == userID {
            let metadata = sessionRequestMetadata(from: req)
            existingSession.lastSeenAt = now
            existingSession.expiresAt = sessionExpiryDate(from: now)
            existingSession.deviceName = metadata.deviceName ?? existingSession.deviceName
            existingSession.clientPlatform = metadata.clientPlatform ?? existingSession.clientPlatform
            existingSession.clientVersion = metadata.clientVersion ?? existingSession.clientVersion
            existingSession.lastIPHash = metadata.ipHash ?? existingSession.lastIPHash
            existingSession.lastUserAgentHash = metadata.userAgentHash ?? existingSession.lastUserAgentHash
            try await existingSession.save(on: req.db)
            return
        }

        // Refresh rows are authoritative for user identity; if no matching session
        // exists for the rotated token row id, create a new deterministic session row
        // so lifetime policy and session-management surfaces remain coherent.
        let metadata = sessionRequestMetadata(from: req)
        let session = Session(
            id: sessionID,
            userID: userID,
            token: TokenGenerator.issueSessionHandle(),
            expiresAt: sessionExpiryDate(from: now),
            lastSeenAt: now,
            deviceName: metadata.deviceName,
            clientPlatform: metadata.clientPlatform,
            clientVersion: metadata.clientVersion,
            lastIPHash: metadata.ipHash,
            lastUserAgentHash: metadata.userAgentHash
        )
        try await session.save(on: req.db)
        await SessionAuditService.record(
            userID: userID,
            sessionID: session.id,
            eventType: SessionAuditEvent.issued.rawValue,
            metadata: [
                "issued_reason": reason,
                "expires_at": ISO8601DateFormatter().string(from: session.expiresAt)
            ],
            on: req.db,
            logger: req.logger
        )
    }

    private struct SessionRequestMetadata {
        let deviceName: String?
        let clientPlatform: String?
        let clientVersion: String?
        let ipHash: String?
        let userAgentHash: String?
    }

    private static func sessionRequestMetadata(from req: Request) -> SessionRequestMetadata {
        let deviceName = sanitizeMetadataHeader(req.headers.first(name: "X-Device-Name"), maxLength: 64)
        let clientPlatform = sanitizeMetadataHeader(req.headers.first(name: "X-Client-Platform"), maxLength: 32)
        let clientVersion = sanitizeMetadataHeader(req.headers.first(name: "X-Client-Version"), maxLength: 32)
        let ipHash = hashedMetadataValue(req.remoteAddress?.ipAddress)
        let userAgentHash = hashedMetadataValue(req.headers.first(name: .userAgent))

        return SessionRequestMetadata(
            deviceName: deviceName,
            clientPlatform: clientPlatform,
            clientVersion: clientVersion,
            ipHash: ipHash,
            userAgentHash: userAgentHash
        )
    }

    private static func sanitizeMetadataHeader(_ raw: String?, maxLength: Int) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty == false else { return nil }
        return String(trimmed.prefix(maxLength))
    }

    private static func hashedMetadataValue(_ raw: String?) -> String? {
        guard let sanitized = sanitizeMetadataHeader(raw, maxLength: 512) else {
            return nil
        }
        let digest = SHA256.hash(data: Data(sanitized.utf8))
        return digest.compactMap { String(format: "%02x", $0) }.joined()
    }
}
