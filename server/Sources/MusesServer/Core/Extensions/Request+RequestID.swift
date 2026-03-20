import Foundation
import Vapor

struct CorrelationContext: Content {
    let requestID: String
    let traceID: String
    let actorID: UUID?
    let actorType: String?
    let source: String

    static func worker(named name: String) -> CorrelationContext {
        .init(requestID: UUID().uuidString.lowercased(), traceID: UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased(), actorID: nil, actorType: nil, source: "worker:\(name)")
    }
}

struct AuthenticatedActor: Content {
    let id: UUID
    let type: String
    let isAuthenticated: Bool

    static let anonymous = AuthenticatedActor(id: UUID(uuidString: "00000000-0000-0000-0000-000000000000")!, type: "anonymous", isAuthenticated: false)
}
