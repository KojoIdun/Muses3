import Foundation
import Vapor

public struct CorrelationContext: Content, Codable, Sendable {
    let requestID: String
    let traceID: String
    let actorID: UUID?
    let actorType: String?
    let source: String

    public init(requestID: String = UUID().uuidString.lowercased(), traceID: String = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased(), actorID: UUID? = nil, actorType: String? = nil, source: String = "server") {
        self.requestID = requestID
        self.traceID = traceID
        self.actorID = actorID
        self.actorType = actorType
        self.source = source
    }

    public static func worker(named name: String) -> CorrelationContext {
        .init(requestID: UUID().uuidString.lowercased(), traceID: UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased(), actorID: nil, actorType: nil, source: "worker:\(name)")
    }
}

struct AuthenticatedActor: Content, Sendable {
    let id: UUID
    let type: String
    let isAuthenticated: Bool

    static let anonymous = AuthenticatedActor(id: UUID(uuidString: "00000000-0000-0000-0000-000000000000")!, type: "anonymous", isAuthenticated: false)
}
