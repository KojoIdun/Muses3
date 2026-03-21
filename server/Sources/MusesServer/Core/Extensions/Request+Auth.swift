import Foundation // Needed for UUID actor identities.
import Vapor // Needed because authenticated actor context is stored on Request.

struct AuthenticatedActor: Content, Sendable {
    let id: UUID
    let type: String
    let isAuthenticated: Bool

    static let anonymous = AuthenticatedActor(
        id: UUID(uuidString: "00000000-0000-0000-0000-000000000000")!,
        type: "anonymous",
        isAuthenticated: false
    )
}

private enum AuthenticatedActorStorageKey: StorageKey {
    typealias Value = AuthenticatedActor
}

extension Request {
    var authenticatedActor: AuthenticatedActor {
        get {
            storage[AuthenticatedActorStorageKey.self] ?? .anonymous
        }
        set {
            storage[AuthenticatedActorStorageKey.self] = newValue
        }
    }
}
