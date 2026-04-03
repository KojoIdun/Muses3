import Fluent
import Vapor

enum SessionSecurityService {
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
}
