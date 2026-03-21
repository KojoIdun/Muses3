import Foundation
import Vapor

struct TelemetryEvent: Content, Sendable {
    let id: UUID?
    let name: String
    let kind: String
    let occurredAt: Date
    let payload: [String: String]
    let requestID: String?
    let traceID: String?
    let actorID: UUID?
}
