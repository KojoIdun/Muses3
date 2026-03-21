import Foundation
import Vapor

struct TelemetryOperationsSummary: Content, Equatable, Sendable {
    let windowStart: Date?
    let windowEnd: Date
    let totalAttempts: Int
    let acceptedCount: Int
    let rejectedCount: Int
    let failedCount: Int
    let retryableCount: Int
    let latestReceivedAt: Date?
    let countsBySourceRuntime: [String: Int]
    let countsByCatalogVersionStatus: [String: Int]
    let countsByValidationResult: [String: Int]
    let countsByClientCatalogVersion: [String: Int]
    let countsByErrorCode: [String: Int]
    let mismatchedClientCatalogVersions: [String: Int]
}

protocol TelemetryOperationsReporting: Sendable {
    func summarize(since: Date?) async throws -> TelemetryOperationsSummary
}
