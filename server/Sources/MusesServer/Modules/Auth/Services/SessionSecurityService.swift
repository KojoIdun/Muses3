import Fluent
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
        let expiresAt = TokenGenerator.defaultExpiry()
        let session = Session(userID: userID, token: token, expiresAt: expiresAt, lastSeenAt: Date())
        try await session.save(on: req.db)

        await SessionAuditService.record(
            userID: userID,
            sessionID: session.id,
            eventType: SessionAuditEvent.issued.rawValue,
            metadata: [
                "expires_at": ISO8601DateFormatter().string(from: expiresAt),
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
            .all()

        let mapped = sessions.compactMap { session -> SessionListItemDTO? in
            guard let sessionID = session.id else { return nil }
            return SessionListItemDTO(
                sessionID: sessionID,
                expiresAt: session.expiresAt,
                createdAt: session.createdAt,
                lastSeenAt: session.lastSeenAt,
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
        let normalized = refreshToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard normalized.isEmpty == false else {
            throw Abort(.badRequest, reason: "Refresh token is required")
        }
        let rotatedFamilyToken = try await rotateRefreshFamilyToken(
            refreshToken: normalized,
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
    static func rotateRefreshFamilyToken(
        refreshToken: String,
        req: Request
    ) async throws -> IssuedRefreshToken {
        let normalized = refreshToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard normalized.isEmpty == false else {
            throw Abort(.badRequest, reason: "Refresh token is required")
        }

        guard let activeMatch = try await RefreshTokenFamilyStore.findActiveMatch(
            refreshToken: normalized,
            req: req
        ) else {
            throw Abort(.unauthorized, reason: "Invalid refresh token")
        }

        if activeMatch.reuseDetectedAt != nil || activeMatch.revokedAt != nil {
            _ = try await RefreshTokenFamilyStore.markReuseDetected(
                familyID: activeMatch.familyID,
                req: req
            )
            throw Abort(.unauthorized, reason: "Refresh token reuse detected")
        }

        try AuthPolicy.enforceNotExpired(
            expiresAt: activeMatch.expiresAt
        )

        let lineageIssuedAt = try await RefreshTokenFamilyStore.oldestIssuedAt(
            familyID: activeMatch.familyID,
            req: req
        ) ?? activeMatch.issuedAt

        do {
            try AuthPolicy.enforceRefreshFamilyAbsoluteLifetime(
                issuedAt: lineageIssuedAt
            )
        } catch {
            _ = try await RefreshTokenFamilyStore.markReuseDetected(
                familyID: activeMatch.familyID,
                req: req
            )
            throw error
        }

        let rotated = try await RefreshTokenFamilyStore.issueToken(
            userID: activeMatch.$user.id,
            familyID: activeMatch.familyID,
            expiresAt: activeMatch.expiresAt,
            req: req
        )

        try await RefreshTokenFamilyStore.markRotated(
            activeMatch,
            replacementFamilyID: rotated.familyID,
            req: req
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
