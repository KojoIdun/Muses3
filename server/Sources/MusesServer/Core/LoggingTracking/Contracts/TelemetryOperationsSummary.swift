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

struct TelemetryNamedCount: Content, Equatable, Sendable {
    let name: String
    let count: Int
}

struct TelemetryRuntimeReleaseHealth: Content, Equatable, Sendable {
    let runtime: String
    let totalAttempts: Int
    let acceptedCount: Int
    let mismatchedCatalogCount: Int
    let missingCatalogCount: Int
    let failedCount: Int
}

struct TelemetryReleaseHealthSummary: Content, Equatable, Sendable {
    let windowStart: Date?
    let windowEnd: Date
    let totalAttempts: Int
    let acceptanceRate: Double
    let mismatchRate: Double
    let missingCatalogVersionRate: Double
    let failedIngestionRate: Double
    let status: String
    let topValidationFailures: [TelemetryNamedCount]
    let runtimeBreakdown: [TelemetryRuntimeReleaseHealth]
}

protocol TelemetryOperationsReporting: Sendable {
    func summarize(since: Date?) async throws -> TelemetryOperationsSummary
    func releaseHealth(since: Date?) async throws -> TelemetryReleaseHealthSummary
}
