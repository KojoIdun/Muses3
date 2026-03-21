import Foundation

struct ErrorEventPayload: Sendable {
    let sourceRuntime: String
    let errorFamily: String
    let errorCode: String
    let errorCategory: String
    let fingerprint: String
    let severity: String
    let occurredAt: Date
    let receivedAt: Date
    let userID: UUID?
    let sessionID: String?
    let deviceID: String?
    let requestID: String?
    let traceID: String?
    let spanID: String?
    let routeOrScreen: String?
    let featureArea: String?
    let retryable: Bool
    let userVisible: Bool
    let appVersion: String?
    let buildNumber: String?
    let osVersion: String?
    let serverRelease: String?
    let messageSanitized: String
    let debugMessageSanitized: String?
    let metadata: [String: String]
}

protocol ErrorEventWriter: Sendable {
    func write(_ event: ErrorEventPayload) async throws
}
