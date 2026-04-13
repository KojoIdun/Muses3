import Foundation

enum SessionAuditEvent: String {
    case issued = "session.issued"
    case authenticated = "session.authenticated"
    case revokedConcurrentLimit = "session.revoked.concurrent_limit"
    case revokedUserRequest = "session.revoked.user_request"
    case revokedPolicy = "session.revoked.policy"

    var description: String {
        switch self {
        case .issued:
            return "A new session token was issued"
        case .authenticated:
            return "An existing session was used for request authentication"
        case .revokedConcurrentLimit:
            return "A session was revoked due to concurrent session limit"
        case .revokedUserRequest:
            return "A session was revoked by explicit user request"
        case .revokedPolicy:
            return "A session was revoked because auth policy lifetime constraints were exceeded"
        }
    }

    static var allEventTypes: [SessionAuditEvent] {
        [.issued, .authenticated, .revokedConcurrentLimit, .revokedUserRequest, .revokedPolicy]
    }

    static func isValid(_ raw: String) -> Bool {
        SessionAuditEvent(rawValue: raw) != nil
    }

    static func csvList() -> String {
        allEventTypes.map(\.rawValue).joined(separator: ",")
    }
}
