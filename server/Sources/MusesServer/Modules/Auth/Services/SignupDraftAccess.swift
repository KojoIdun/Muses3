import Fluent
import SQLKit
import Vapor

enum SignupDraftAccess {
    static let credentialHeader = "X-Signup-Draft-Token"
    private static let hashPrefix = "sha256:"

    static var allowsLegacyRequests: Bool {
        Environment.get("SIGNUP_ALLOW_LEGACY_DRAFT_REQUESTS") == "true"
    }

    static func load(
        _ id: UUID,
        on database: any Database,
        lock: Bool = false
    ) async throws -> SignupDraft? {
        if lock, let sql = database as? any SQLDatabase, sql.dialect.name == "postgresql" {
            _ = try await sql.raw("SELECT id FROM signup_drafts WHERE id = \(bind: id) FOR UPDATE").first()
        }
        return try await SignupDraft.find(id, on: database)
    }

    static func requireActive(
        _ id: UUID,
        request: Request,
        on database: any Database,
        lock: Bool = true
    ) async throws -> SignupDraft {
        guard let draft = try await load(id, on: database, lock: lock) else {
            throw Abort(.notFound, reason: "Signup draft not found.")
        }
        try authorize(draft, request: request)
        guard draft.status != .completed else {
            throw Abort(.conflict, reason: "Signup draft is already completed.")
        }
        guard isActive(draft, at: Date()) else {
            throw Abort(.gone, reason: "Signup draft is no longer available.")
        }
        return draft
    }

    static func authorize(_ draft: SignupDraft, request: Request) throws {
        let supplied = request.headers.first(name: credentialHeader)
        if supplied == nil, allowsLegacyRequests, !draft.draftToken.hasPrefix(hashPrefix) {
            return
        }
        guard matches(supplied, draft: draft) else {
            throw Abort(.notFound, reason: "Signup draft not found.")
        }
    }

    static func storedCredential(for token: String) -> String {
        hashPrefix + IntegrityHasher.sha256Hex(token)
    }

    static func matches(_ supplied: String?, draft: SignupDraft) -> Bool {
        guard let supplied else { return false }
        let expected = Array(draft.draftToken.utf8)
        let candidate = draft.draftToken.hasPrefix(hashPrefix) ? storedCredential(for: supplied) : supplied
        let actual = Array(candidate.utf8)
        guard actual.count == expected.count else { return false }
        return zip(expected, actual).reduce(UInt8.zero) { $0 | ($1.0 ^ $1.1) } == 0
    }

    static func isActive(_ draft: SignupDraft, at now: Date) -> Bool {
        switch draft.status {
        case .inProgress, .awaitingIdentifierVerification, .identifierVerified:
            return draft.expiresAt > now
        case .cancelled, .completed, .expired:
            return false
        }
    }
}
