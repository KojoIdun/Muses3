import Vapor

struct ComplianceCheckResultDTO: Content {
    let key: String
    let status: String
    let details: String
}

struct ComplianceSnapshotDTO: Content {
    let generatedAt: Date
    let checks: [ComplianceCheckResultDTO]
}

struct RetentionRunResultDTO: Content {
    let tracesDeleted: Int
    let auditsDeleted: Int
    let errorsDeleted: Int
    let cutoffISO8601: String
}
