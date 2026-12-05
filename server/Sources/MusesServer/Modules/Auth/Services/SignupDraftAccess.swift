import Fluent
import SQLKit
import Vapor

enum SignupDraftAccess {
    static let credentialHeader = "X-Signup-Draft-Token"
    static let outcomeHeader = "X-Signup-Draft-Outcome"

    enum Unavailable: String, AbortError {
        case missing, expired, cancelled, completed

        var status: HTTPResponseStatus {
            switch self {
            case .missing: .notFound
            case .expired, .cancelled: .gone
            case .completed: .conflict
            }
        }

        var reason: String {
            switch self {
            case .missing: "Signup draft not found."
            case .expired: "Signup draft has expired."
            case .cancelled: "Signup draft was cancelled."
            case .completed: "Signup draft is already completed."
            }
        }
    }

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
            request.logger.debug("signup.draft_access.missing_row")
            throw Unavailable.missing
        }
        try authorize(draft, request: request)
        guard draft.status != .completed else {
            throw Unavailable.completed
        }
        guard isActive(draft, at: Date()) else {
            throw draft.status == .cancelled ? Unavailable.cancelled : Unavailable.expired
        }
        return draft
    }

    static func authorize(_ draft: SignupDraft, request: Request) throws {
        let supplied = request.headers.first(name: credentialHeader)
        if supplied == nil, allowsLegacyRequests, !draft.draftToken.hasPrefix(hashPrefix) {
            return
        }
        guard matches(supplied, draft: draft) else {
            request.logger.debug(supplied == nil ? "signup.draft_access.missing_credential" : "signup.draft_access.invalid_credential")
            throw Unavailable.missing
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
