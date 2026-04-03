import Vapor

struct ComplianceCheckResultDTO: Content {
    let key: String
    let status: String
    let details: String
}

struct ComplianceSummaryDTO: Content {
    let totalChecks: Int
    let passCount: Int
    let warnCount: Int
    let failCount: Int
    let scorePercent: Int
}

struct ComplianceSnapshotDTO: Content {
    let generatedAt: Date
    let checks: [ComplianceCheckResultDTO]
    let summary: ComplianceSummaryDTO
}

struct RetentionRunResultDTO: Content {
    let tracesDeleted: Int
    let auditsDeleted: Int
    let errorsDeleted: Int
    let cutoffISO8601: String
}
