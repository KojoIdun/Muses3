import Foundation

public nonisolated struct PersistedTelemetryEnvelope: Codable, Sendable {
    public let id: UUID
    public let telemetry: TelemetryEventEnvelope
    public let createdAt: Date
    public let nextAttemptAt: Date
    public let attemptCount: Int
    public let lastFailureReason: String?

    public init(
        id: UUID = UUID(),
        telemetry: TelemetryEventEnvelope,
        createdAt: Date = Date(),
        nextAttemptAt: Date = Date(),
        attemptCount: Int = 0,
        lastFailureReason: String? = nil
    ) {
        self.id = id
        self.telemetry = telemetry
        self.createdAt = createdAt
        self.nextAttemptAt = nextAttemptAt
        self.attemptCount = attemptCount
        self.lastFailureReason = lastFailureReason
    }
}

public nonisolated struct TelemetryOutboxSnapshot: Sendable, Equatable {
    public let pendingCount: Int
    public let oldestPendingCreatedAt: Date?

    public init(pendingCount: Int, oldestPendingCreatedAt: Date?) {
        self.pendingCount = pendingCount
        self.oldestPendingCreatedAt = oldestPendingCreatedAt
    }
}

public nonisolated struct BreadcrumbRecord: Codable, Sendable {
    public let id: UUID
    public let category: String
    public let message: String
    public let metadata: [String: String]
    public let createdAt: Date

    public init(
        id: UUID = UUID(),
        category: String,
        message: String,
        metadata: [String: String] = [:],
        createdAt: Date = Date()
    ) {
        self.id = id
        self.category = category
        self.message = message
        self.metadata = metadata
        self.createdAt = createdAt
    }
}

public nonisolated struct FeatureStateSnapshotRecord: Codable, Sendable {
    public let featureKey: String
    public let payload: Data
    public let createdAt: Date
    public let updatedAt: Date
    public let expiresAt: Date?

    public init(
        featureKey: String,
        payload: Data,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        expiresAt: Date? = nil
    ) {
        self.featureKey = featureKey
        self.payload = payload
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.expiresAt = expiresAt
    }
}

public protocol TelemetryOutboxStoring: Sendable {
    func enqueue(_ envelope: PersistedTelemetryEnvelope) async throws
    func snapshot(asOf date: Date) async throws -> TelemetryOutboxSnapshot
    func nextBatch(limit: Int, asOf date: Date) async throws -> [PersistedTelemetryEnvelope]
    func markDelivered(ids: [UUID]) async throws
    func recordDeliveryFailure(ids: [UUID], reason: String, nextAttemptAt: Date) async throws
    func prune() async throws
}

public protocol BreadcrumbRingBufferStoring: Sendable {
    func append(_ breadcrumb: BreadcrumbRecord) async throws
    func recent(limit: Int) async throws -> [BreadcrumbRecord]
    func prune() async throws
}

public protocol FeatureStateSnapshotStoring: Sendable {
    func save(_ snapshot: FeatureStateSnapshotRecord) async throws
    func snapshot(for featureKey: String) async throws -> FeatureStateSnapshotRecord?
    func allSnapshots() async throws -> [FeatureStateSnapshotRecord]
    func removeSnapshot(for featureKey: String) async throws
    func prune() async throws
}
