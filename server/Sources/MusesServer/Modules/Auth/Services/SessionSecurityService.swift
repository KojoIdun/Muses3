import Fluent
import Vapor

enum SessionSecurityService {
    static func isLegacySessionRefreshEnabled() -> Bool {
        let raw = Environment.get("AUTH_DISABLE_LEGACY_SESSION_REFRESH")?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return raw != "1" && raw != "true" && raw != "yes"
    }

    static func issueSession(userID: UUID, req: Request) async throws -> Session {
        let maxSessions = max(1, Environment.get("MAX_CONCURRENT_SESSIONS").flatMap(Int.init) ?? 5)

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

        let token = try TokenGenerator.makeSessionToken()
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


    static func currentSessionToken(from req: Request) -> String? {
        req.headers.bearerAuthorization?.token.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func revokeOtherSessions(
        userID: UUID,
        currentToken: String?,
        reason: String?,
        req: Request
    ) async throws -> RevokeOtherSessionsResponseDTO {
        let normalizedReason = normalizeRevocationReason(reason)

        let sessions = try await Session.query(on: req.db)
            .filter(\.$user.$id == userID)
            .filter(\.$revokedAt == nil)
            .all()

        var revokedCount = 0
        var keptCurrent = false

        for session in sessions {
            if let currentToken, session.token == currentToken {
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

    static func rotateSessionTokens(
        refreshToken: String,
        req: Request
    ) async throws -> RefreshSessionResponseDTO {
        let normalized = refreshToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard normalized.isEmpty == false else {
            throw Abort(.badRequest, reason: "Refresh token is required")
        }

        if isLegacySessionRefreshEnabled() {
            if let existingSession = try await Session.query(on: req.db)
                .filter(\.$token == normalized)
                .filter(\.$expiresAt > Date())
                .filter(\.$revokedAt == nil)
                .first() {
                existingSession.revokedAt = Date()
                existingSession.revokedReason = "refresh_rotated"
                try await existingSession.save(on: req.db)

                let userID = existingSession.$user.id
                let newSession = try await issueSession(userID: userID, req: req)

                let sessionID = newSession.id ?? UUID()
                let accessToken = try JWTManager.issueAccessToken(
                    userID: userID,
                    sessionID: sessionID,
                    scope: ["auth:full"]
                )
                let claims = try JWTManager.validateAccessToken(accessToken)

                return RefreshSessionResponseDTO(
                    accessToken: accessToken,
                    accessTokenExpiresAt: Date(timeIntervalSince1970: TimeInterval(claims.exp)),
                    refreshToken: newSession.token,
                    refreshTokenExpiresAt: newSession.expiresAt
                )
            }
        }

        // Additive D6 path: allow hashed refresh-family tokens during migration.
        let rotatedFamilyToken = try await rotateRefreshFamilyToken(
            refreshToken: normalized,
            req: req
        )

        let familySessionID = rotatedFamilyToken.recordID ?? UUID()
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
        currentToken: String?,
        req: Request
    ) async throws -> LogoutResponseDTO {
        let normalizedToken = currentToken?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let normalizedToken, normalizedToken.isEmpty == false else {
            return LogoutResponseDTO(loggedOut: true, reason: "no_current_token")
        }

        let sessions = try await Session.query(on: req.db)
            .filter(\.$user.$id == userID)
            .filter(\.$token == normalizedToken)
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

    /// Additive D5 helper for rotating hashed refresh-family tokens.
    ///
    /// This is intentionally separate from legacy session-token rotation while
    /// migration is in progress.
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

    /// Additive D5 helper to revoke every hashed refresh-family token for user.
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
