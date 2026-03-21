import Foundation

struct RequestTracePayload: Sendable {
    let requestID: String
    let traceID: String
    let routeName: String
    let method: String
    let userID: UUID?
    let statusCode: Int
    let startedAt: Date
    let endedAt: Date
    let durationMilliseconds: Int
    let rateLimited: Bool
    let errorFingerprint: String?
}

protocol RequestTraceWriter: Sendable {
    func write(_ trace: RequestTracePayload) async throws
}
