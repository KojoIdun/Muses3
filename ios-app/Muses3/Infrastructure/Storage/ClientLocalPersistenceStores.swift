import Foundation

public nonisolated struct ClientLocalStoreRetentionPolicy: Sendable {
    public let maxTelemetryOutboxEntries: Int
    public let telemetryMaxAge: TimeInterval
    public let maxBreadcrumbEntries: Int
    public let breadcrumbMaxAge: TimeInterval
    public let maxFeatureSnapshots: Int
    public let featureSnapshotMaxAge: TimeInterval
    public let maxRetryOperations: Int
    public let retryOperationMaxAge: TimeInterval
    public let maxCrashReports: Int
    public let crashReportMaxAge: TimeInterval

    public init(
        maxTelemetryOutboxEntries: Int = 500,
        telemetryMaxAge: TimeInterval = 7 * 24 * 60 * 60,
        maxBreadcrumbEntries: Int = 200,
        breadcrumbMaxAge: TimeInterval = 3 * 24 * 60 * 60,
        maxFeatureSnapshots: Int = 50,
        featureSnapshotMaxAge: TimeInterval = 30 * 24 * 60 * 60,
        maxRetryOperations: Int = 250,
        retryOperationMaxAge: TimeInterval = 14 * 24 * 60 * 60,
        maxCrashReports: Int = 25,
        crashReportMaxAge: TimeInterval = 14 * 24 * 60 * 60
    ) {
        self.maxTelemetryOutboxEntries = maxTelemetryOutboxEntries
        self.telemetryMaxAge = telemetryMaxAge
        self.maxBreadcrumbEntries = maxBreadcrumbEntries
        self.breadcrumbMaxAge = breadcrumbMaxAge
        self.maxFeatureSnapshots = maxFeatureSnapshots
        self.featureSnapshotMaxAge = featureSnapshotMaxAge
        self.maxRetryOperations = maxRetryOperations
        self.retryOperationMaxAge = retryOperationMaxAge
        self.maxCrashReports = maxCrashReports
        self.crashReportMaxAge = crashReportMaxAge
    }
}

public nonisolated struct ClientLocalPersistenceStores: Sendable {
    public let telemetryOutbox: TelemetryOutboxStoring
    public let breadcrumbRingBuffer: BreadcrumbRingBufferStoring
    public let featureStateSnapshot: FeatureStateSnapshotStoring
    public let retryOperationQueue: RetryOperationQueueStoring
    public let offlineQueue: OfflineQueue
    public let crashStagingReport: CrashStagingReportStoring

    public init(engine: LocalDatabaseEngine, retentionPolicy: ClientLocalStoreRetentionPolicy = .init()) {
        telemetryOutbox = ClientLocalTelemetryOutboxStore(engine: engine, retentionPolicy: retentionPolicy)
        breadcrumbRingBuffer = ClientLocalBreadcrumbRingBufferStore(engine: engine, retentionPolicy: retentionPolicy)
        featureStateSnapshot = ClientLocalFeatureStateSnapshotStore(engine: engine, retentionPolicy: retentionPolicy)
        retryOperationQueue = ClientLocalRetryOperationQueueStore(engine: engine, retentionPolicy: retentionPolicy)
        offlineQueue = ClientLocalOfflineQueueStore(retryStore: retryOperationQueue)
        crashStagingReport = ClientLocalCrashStagingReportStore(engine: engine, retentionPolicy: retentionPolicy)
    }

    /// Convenience initializer that resolves the persistence engine from the standard app-support
    /// directory and falls back to a temp-directory-backed engine if that fails (e.g. first-launch
    /// permission edge cases). The app-support path is always writable in the iOS sandbox, so the
    /// temp fallback is an extreme last resort — not a normal operating mode.
    public init(retentionPolicy: ClientLocalStoreRetentionPolicy = .init()) {
        let engine: LocalDatabaseEngine
        if let config = try? LocalDatabaseEngine.Configuration.default(),
           let e = try? LocalDatabaseEngine(configuration: config) {
            engine = e
        } else {
            let tempConfig = LocalDatabaseEngine.Configuration(
                rootDirectoryURL: FileManager.default.temporaryDirectory
                    .appendingPathComponent("Muses3/Persistence", isDirectory: true)
            )
            // The temp directory is always available. If this also fails the device is in a broken state.
            engine = try! LocalDatabaseEngine(configuration: tempConfig)
        }
        self.init(engine: engine, retentionPolicy: retentionPolicy)
    }
}

public final class ClientLocalTelemetryOutboxStore: TelemetryOutboxStoring {
    private let engine: LocalDatabaseEngine
    private let retentionPolicy: ClientLocalStoreRetentionPolicy
    public nonisolated init(engine: LocalDatabaseEngine, retentionPolicy: ClientLocalStoreRetentionPolicy) {
        self.engine = engine
        self.retentionPolicy = retentionPolicy
    }

    public func enqueue(_ envelope: PersistedTelemetryEnvelope) async throws {
        var records = try await loadRecords()
        records.removeAll { $0.id == envelope.id }
        records.append(envelope)
        try await saveRecords(records)
        try await prune()
    }

    public func nextBatch(limit: Int, asOf date: Date) async throws -> [PersistedTelemetryEnvelope] {
        try await loadRecords()
            .filter { $0.nextAttemptAt <= date }
            .sorted { $0.createdAt < $1.createdAt }
            .prefix(limit)
            .map { $0 }
    }

    public func snapshot() async throws -> TelemetryOutboxSnapshot {
        let pending = try await loadRecords()
            .sorted { $0.createdAt < $1.createdAt }
        return TelemetryOutboxSnapshot(
            pendingCount: pending.count,
            oldestPendingCreatedAt: pending.first?.createdAt
        )
    }

    public func markDelivered(ids: [UUID]) async throws {
        var records = try await loadRecords()
        records.removeAll { ids.contains($0.id) }
        try await saveRecords(records)
    }

    public func recordDeliveryFailure(ids: [UUID], reason: String, nextAttemptAt: Date) async throws {
        var records = try await loadRecords()
        records = records.map { record in
            guard ids.contains(record.id) else { return record }
            return PersistedTelemetryEnvelope(
                id: record.id,
                telemetry: record.telemetry,
                createdAt: record.createdAt,
                nextAttemptAt: nextAttemptAt,
                attemptCount: record.attemptCount + 1,
                lastFailureReason: reason
            )
        }
        try await saveRecords(records)
        try await prune()
    }

    public func prune() async throws {
        let cutoff = Date().addingTimeInterval(-retentionPolicy.telemetryMaxAge)
        var records = try await loadRecords().filter { $0.createdAt >= cutoff }
        records.sort { $0.createdAt > $1.createdAt }
        records = Array(records.prefix(retentionPolicy.maxTelemetryOutboxEntries)).sorted { $0.createdAt < $1.createdAt }
        try await saveRecords(records)
    }
}

public final class ClientLocalBreadcrumbRingBufferStore: BreadcrumbRingBufferStoring {
    private let engine: LocalDatabaseEngine
    private let retentionPolicy: ClientLocalStoreRetentionPolicy
    public nonisolated init(engine: LocalDatabaseEngine, retentionPolicy: ClientLocalStoreRetentionPolicy) {
        self.engine = engine
        self.retentionPolicy = retentionPolicy
    }

    public func append(_ breadcrumb: BreadcrumbRecord) async throws {
        var records = try await loadRecords()
        records.append(breadcrumb)
        try await saveRecords(records)
        try await prune()
    }

    public func recent(limit: Int) async throws -> [BreadcrumbRecord] {
        Array(try await loadRecords().sorted { $0.createdAt > $1.createdAt }.prefix(limit).reversed())
    }

    public func prune() async throws {
        let cutoff = Date().addingTimeInterval(-retentionPolicy.breadcrumbMaxAge)
        var records = try await loadRecords().filter { $0.createdAt >= cutoff }
        records.sort { $0.createdAt > $1.createdAt }
        records = Array(records.prefix(retentionPolicy.maxBreadcrumbEntries)).sorted { $0.createdAt < $1.createdAt }
        try await saveRecords(records)
    }
}

public final class ClientLocalFeatureStateSnapshotStore: FeatureStateSnapshotStoring {
    private let engine: LocalDatabaseEngine
    private let retentionPolicy: ClientLocalStoreRetentionPolicy
    public nonisolated init(engine: LocalDatabaseEngine, retentionPolicy: ClientLocalStoreRetentionPolicy) {
        self.engine = engine
        self.retentionPolicy = retentionPolicy
    }

    public func save(_ snapshot: FeatureStateSnapshotRecord) async throws {
        var records = try await loadRecords()
        records.removeAll { $0.featureKey == snapshot.featureKey }
        records.append(snapshot)
        try await saveRecords(records)
        try await prune()
    }

    public func snapshot(for featureKey: String) async throws -> FeatureStateSnapshotRecord? {
        try await loadRecords().first { $0.featureKey == featureKey }
    }

    public func allSnapshots() async throws -> [FeatureStateSnapshotRecord] {
        try await loadRecords().sorted { $0.updatedAt > $1.updatedAt }
    }

    public func removeSnapshot(for featureKey: String) async throws {
        var records = try await loadRecords()
        records.removeAll { $0.featureKey == featureKey }
        try await saveRecords(records)
    }

    public func prune() async throws {
        let ageCutoff = Date().addingTimeInterval(-retentionPolicy.featureSnapshotMaxAge)
        let now = Date()
        var records = try await loadRecords().filter { $0.updatedAt >= ageCutoff && ($0.expiresAt.map { $0 >= now } ?? true) }
        records.sort { $0.updatedAt > $1.updatedAt }
        records = Array(records.prefix(retentionPolicy.maxFeatureSnapshots)).sorted { $0.updatedAt > $1.updatedAt }
        try await saveRecords(records)
    }
}

public final class ClientLocalRetryOperationQueueStore: RetryOperationQueueStoring {
    private let engine: LocalDatabaseEngine
    private let retentionPolicy: ClientLocalStoreRetentionPolicy
    public nonisolated init(engine: LocalDatabaseEngine, retentionPolicy: ClientLocalStoreRetentionPolicy) {
        self.engine = engine
        self.retentionPolicy = retentionPolicy
    }

    public func enqueue(_ operation: RetryOperationRecord) async throws {
        var records = try await loadRecords()
        records.removeAll { $0.operationID == operation.operationID }
        records.append(operation)
        try await saveRecords(records)
        try await prune()
    }

    public func dueOperations(asOf date: Date, limit: Int) async throws -> [RetryOperationRecord] {
        try await loadRecords()
            .filter { $0.nextRetryAt <= date }
            .sorted { lhs, rhs in
                lhs.nextRetryAt == rhs.nextRetryAt ? lhs.createdAt < rhs.createdAt : lhs.nextRetryAt < rhs.nextRetryAt
            }
            .prefix(limit)
            .map { $0 }
    }

    public func markRetryScheduled(operationIDs: [UUID], nextRetryAt: Date, reason: String) async throws {
        var records = try await loadRecords()
        records = records.map { record in
            guard operationIDs.contains(record.operationID) else { return record }
            return RetryOperationRecord(
                operationID: record.operationID,
                operationName: record.operationName,
                payload: record.payload,
                idempotencyKey: record.idempotencyKey,
                createdAt: record.createdAt,
                nextRetryAt: nextRetryAt,
                attemptCount: record.attemptCount + 1,
                lastFailureReason: reason
            )
        }
        try await saveRecords(records)
        try await prune()
    }

    public func remove(operationIDs: [UUID]) async throws {
        var records = try await loadRecords()
        records.removeAll { operationIDs.contains($0.operationID) }
        try await saveRecords(records)
    }

    public func prune() async throws {
        let cutoff = Date().addingTimeInterval(-retentionPolicy.retryOperationMaxAge)
        var records = try await loadRecords().filter { $0.createdAt >= cutoff }
        records.sort { lhs, rhs in
            lhs.nextRetryAt == rhs.nextRetryAt ? lhs.createdAt > rhs.createdAt : lhs.nextRetryAt > rhs.nextRetryAt
        }
        records = Array(records.prefix(retentionPolicy.maxRetryOperations)).sorted { lhs, rhs in
            lhs.nextRetryAt == rhs.nextRetryAt ? lhs.createdAt < rhs.createdAt : lhs.nextRetryAt < rhs.nextRetryAt
        }
        try await saveRecords(records)
    }

    private func loadRecords() async throws -> [RetryOperationRecord] {
        try await engine.readCollection(named: "retry_operation_queue", as: RetryOperationRecord.self)
    }

    private func saveRecords(_ records: [RetryOperationRecord]) async throws {
        try await engine.writeCollection(records, named: "retry_operation_queue")
    }
}

public actor ClientLocalOfflineQueueStore: OfflineQueue {
    private let retryStore: RetryOperationQueueStoring
    /// In-memory buffer for items that failed to persist (e.g. disk write error).
    /// These items are still replayed during the current session; they are not durable
    /// across restarts, but at least they are not silently dropped at enqueue time.
    private var memoryFallback: [OfflineQueueItem] = []

    public init(retryStore: RetryOperationQueueStoring) {
        self.retryStore = retryStore
    }

    public func enqueue(_ item: OfflineQueueItem) async {
        let record = RetryOperationRecord(
            operationID: item.id,
            operationName: item.operation,
            payload: item.payload,
            idempotencyKey: item.featureArea.rawValue,
            createdAt: item.createdAt,
            nextRetryAt: item.nextAttemptAt,
            attemptCount: item.attemptCount
        )
        if (try? await retryStore.enqueue(record)) == nil {
            // Persistence failed — buffer in memory so the coordinator can still replay
            // this item during the current session.
            memoryFallback.append(item)
        }
    }

    public func dueItems(now: Date, limit: Int) async -> [OfflineQueueItem] {
        // Drain any in-memory buffered items first (they are session-scoped and highest priority).
        let fromMemory = memoryFallback
            .filter { $0.nextAttemptAt <= now }
            .sorted { $0.createdAt < $1.createdAt }
            .prefix(limit)
            .map { $0 }

        if !fromMemory.isEmpty {
            return fromMemory
        }

        guard let records = try? await retryStore.dueOperations(asOf: now, limit: limit) else { return [] }
        return records.map { record in
            OfflineQueueItem(
                id: record.operationID,
                operation: record.operationName,
                payload: record.payload,
                featureArea: FeatureArea(rawValue: record.idempotencyKey) ?? .platformCore,
                createdAt: record.createdAt,
                attemptCount: record.attemptCount,
                nextAttemptAt: record.nextRetryAt
            )
        }
    }

    public func markSucceeded(id: UUID) async {
        memoryFallback.removeAll { $0.id == id }
        try? await retryStore.remove(operationIDs: [id])
    }

    public func markFailed(id: UUID, retryAt: Date) async {
        if let index = memoryFallback.firstIndex(where: { $0.id == id }) {
            memoryFallback[index].attemptCount += 1
            memoryFallback[index].nextAttemptAt = retryAt
            return
        }
        try? await retryStore.markRetryScheduled(
            operationIDs: [id],
            nextRetryAt: retryAt,
            reason: "offline_queue_replay_failed"
        )
    }
}

public final class ClientLocalCrashStagingReportStore: CrashStagingReportStoring {
    private let engine: LocalDatabaseEngine
    private let retentionPolicy: ClientLocalStoreRetentionPolicy
    public nonisolated init(engine: LocalDatabaseEngine, retentionPolicy: ClientLocalStoreRetentionPolicy) {
        self.engine = engine
        self.retentionPolicy = retentionPolicy
    }

    public func stage(_ report: CrashStagingReportRecord) async throws {
        var records = try await loadRecords()
        records.removeAll { $0.reportID == report.reportID }
        records.append(report)
        try await saveRecords(records)
        try await prune()
    }

    public func pendingReports(asOf date: Date, limit: Int) async throws -> [CrashStagingReportRecord] {
        try await loadRecords()
            .filter { $0.nextUploadAt <= date }
            .sorted { $0.stagedAt < $1.stagedAt }
            .prefix(limit)
            .map { $0 }
    }

    public func markUploadScheduled(reportIDs: [UUID], nextUploadAt: Date, reason: String) async throws {
        var records = try await loadRecords()
        records = records.map { report in
            guard reportIDs.contains(report.reportID) else { return report }
            return CrashStagingReportRecord(
                reportID: report.reportID,
                error: report.error,
                breadcrumbs: report.breadcrumbs,
                attachmentPayloads: report.attachmentPayloads,
                stagedAt: report.stagedAt,
                nextUploadAt: nextUploadAt,
                uploadAttemptCount: report.uploadAttemptCount + 1,
                lastUploadFailureReason: reason
            )
        }
        try await saveRecords(records)
        try await prune()
    }

    public func markUploaded(reportIDs: [UUID]) async throws {
        var records = try await loadRecords()
        records.removeAll { reportIDs.contains($0.reportID) }
        try await saveRecords(records)
    }

    public func prune() async throws {
        let cutoff = Date().addingTimeInterval(-retentionPolicy.crashReportMaxAge)
        var records = try await loadRecords().filter { $0.stagedAt >= cutoff }
        records.sort { $0.stagedAt > $1.stagedAt }
        records = Array(records.prefix(retentionPolicy.maxCrashReports)).sorted { $0.stagedAt < $1.stagedAt }
        try await saveRecords(records)
    }

    private func loadRecords() async throws -> [CrashStagingReportRecord] {
        try await engine.readCollection(named: "crash_staging_report", as: CrashStagingReportRecord.self)
    }

    private func saveRecords(_ records: [CrashStagingReportRecord]) async throws {
        try await engine.writeCollection(records, named: "crash_staging_report")
    }
}


private extension ClientLocalTelemetryOutboxStore {
    func loadRecords() async throws -> [PersistedTelemetryEnvelope] {
        try await engine.readCollection(named: "telemetry_outbox", as: PersistedTelemetryEnvelope.self)
    }

    func saveRecords(_ records: [PersistedTelemetryEnvelope]) async throws {
        try await engine.writeCollection(records, named: "telemetry_outbox")
    }
}

private extension ClientLocalBreadcrumbRingBufferStore {
    func loadRecords() async throws -> [BreadcrumbRecord] {
        try await engine.readCollection(named: "breadcrumb_ring_buffer", as: BreadcrumbRecord.self)
    }

    func saveRecords(_ records: [BreadcrumbRecord]) async throws {
        try await engine.writeCollection(records, named: "breadcrumb_ring_buffer")
    }
}

private extension ClientLocalFeatureStateSnapshotStore {
    func loadRecords() async throws -> [FeatureStateSnapshotRecord] {
        try await engine.readCollection(named: "feature_state_snapshot", as: FeatureStateSnapshotRecord.self)
    }

    func saveRecords(_ records: [FeatureStateSnapshotRecord]) async throws {
        try await engine.writeCollection(records, named: "feature_state_snapshot")
    }
}
