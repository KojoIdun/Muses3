import Foundation

public nonisolated struct RetryOperationRecord: Codable, Sendable {
    public let operationID: UUID
    public let operationName: String
    public let payload: Data
    public let idempotencyKey: String
    public let createdAt: Date
    public let nextRetryAt: Date
    public let attemptCount: Int
    public let lastFailureReason: String?

    public init(
        operationID: UUID = UUID(),
        operationName: String,
        payload: Data,
        idempotencyKey: String,
        createdAt: Date = Date(),
        nextRetryAt: Date,
        attemptCount: Int = 0,
        lastFailureReason: String? = nil
    ) {
        self.operationID = operationID
        self.operationName = operationName
        self.payload = payload
        self.idempotencyKey = idempotencyKey
        self.createdAt = createdAt
        self.nextRetryAt = nextRetryAt
        self.attemptCount = attemptCount
        self.lastFailureReason = lastFailureReason
    }
}

public nonisolated struct CrashStagingReportRecord: Codable, Sendable {
    public let reportID: UUID
    public let error: AppError
    public let breadcrumbs: [BreadcrumbRecord]
    public let attachmentPayloads: [String: Data]
    public let stagedAt: Date
    public let nextUploadAt: Date
    public let uploadAttemptCount: Int
    public let lastUploadFailureReason: String?

    public init(
        reportID: UUID = UUID(),
        error: AppError,
        breadcrumbs: [BreadcrumbRecord] = [],
        attachmentPayloads: [String: Data] = [:],
        stagedAt: Date = Date(),
        nextUploadAt: Date = Date(),
        uploadAttemptCount: Int = 0,
        lastUploadFailureReason: String? = nil
    ) {
        self.reportID = reportID
        self.error = error
        self.breadcrumbs = breadcrumbs
        self.attachmentPayloads = attachmentPayloads
        self.stagedAt = stagedAt
        self.nextUploadAt = nextUploadAt
        self.uploadAttemptCount = uploadAttemptCount
        self.lastUploadFailureReason = lastUploadFailureReason
    }
}

public protocol RetryOperationQueueStoring: Sendable {
    func enqueue(_ operation: RetryOperationRecord) async throws
    func dueOperations(asOf date: Date, limit: Int) async throws -> [RetryOperationRecord]
    func markRetryScheduled(operationIDs: [UUID], nextRetryAt: Date, reason: String) async throws
    func remove(operationIDs: [UUID]) async throws
    func prune() async throws
}

public protocol CrashStagingReportStoring: Sendable {
    func stage(_ report: CrashStagingReportRecord) async throws
    func pendingReports(asOf date: Date, limit: Int) async throws -> [CrashStagingReportRecord]
    func markUploadScheduled(reportIDs: [UUID], nextUploadAt: Date, reason: String) async throws
    func markUploaded(reportIDs: [UUID]) async throws
    func prune() async throws
}
