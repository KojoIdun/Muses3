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
    let scoreBand: String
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
    let retentionDays: Int
    let dryRun: Bool
    let executionMillis: Int
}

struct ComplianceEvidenceItemDTO: Content {
    let control: String
    let state: String
    let observedAt: Date
    let evidence: [String: String]
}

struct ComplianceEvidenceResponseDTO: Content {
    let generatedAt: Date
    let environment: String
    let items: [ComplianceEvidenceItemDTO]
}
