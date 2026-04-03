#if canImport(XCTest)
import XCTest
@testable import Muses3

final class TelemetryDeliveryConfigurationTests: XCTestCase {
    func testInitializerClampsInvalidValuesToSafeMinimums() {
        let configuration = TelemetryDeliveryConfiguration(
            flushInterval: 0,
            maxBatchesPerFlush: 0,
            batchSize: -10,
            maxBackoffSeconds: -1
        )

        XCTAssertEqual(configuration.flushInterval, 1)
        XCTAssertEqual(configuration.maxBatchesPerFlush, 1)
        XCTAssertEqual(configuration.batchSize, 1)
        XCTAssertEqual(configuration.maxBackoffSeconds, 1)
    }

    func testInitializerPreservesExplicitValidValues() {
        let configuration = TelemetryDeliveryConfiguration(
            flushInterval: 15,
            maxBatchesPerFlush: 7,
            batchSize: 125,
            maxBackoffSeconds: 60
        )

        XCTAssertEqual(configuration.flushInterval, 15)
        XCTAssertEqual(configuration.maxBatchesPerFlush, 7)
        XCTAssertEqual(configuration.batchSize, 125)
        XCTAssertEqual(configuration.maxBackoffSeconds, 60)
    }

    func testAnalyticsEngineFlushRecordsQueueSnapshotDiagnostics() async {
        let telemetry = TelemetryEventEnvelope(
            eventName: "navigation.route_transition",
            occurredAt: Date(timeIntervalSince1970: 1_710_000_000),
            featureArea: .feed,
            privacyClassification: .internalOnly,
            severity: .info,
            correlation: CorrelationContext()
        )
        let envelope = PersistedTelemetryEnvelope(
            telemetry: telemetry,
            createdAt: Date().addingTimeInterval(-12)
        )
        let outbox = StubTelemetryOutbox(batch: [envelope])
        let diagnostics = RecordingDeliveryDiagnostics()
        let engine = AnalyticsEngine(
            outbox: outbox,
            deliverer: StubTelemetryDeliverer(),
            deliveryDiagnostics: diagnostics
        )

        await engine.flush(maxBatches: 1, batchSize: 1)

        let snapshot = await diagnostics.latestSnapshot
        XCTAssertEqual(snapshot?.pendingCount, 1)
        XCTAssertNotNil(snapshot?.oldestAgeSeconds)
    }
}

private actor StubTelemetryOutbox: TelemetryOutboxStoring {
    private var batch: [PersistedTelemetryEnvelope]

    init(batch: [PersistedTelemetryEnvelope]) {
        self.batch = batch
    }

    func enqueue(_ envelope: PersistedTelemetryEnvelope) async throws {
        batch.append(envelope)
    }

    func nextBatch(limit: Int, asOf _: Date) async throws -> [PersistedTelemetryEnvelope] {
        Array(batch.prefix(limit))
    }

    func snapshot() async throws -> TelemetryOutboxSnapshot {
        TelemetryOutboxSnapshot(
            pendingCount: batch.count,
            oldestPendingCreatedAt: batch.map(\.createdAt).min()
        )
    }

    func markDelivered(ids _: [UUID]) async throws {}

    func recordDeliveryFailure(ids _: [UUID], reason _: String, nextAttemptAt _: Date) async throws {}

    func prune() async throws {}
}

private struct StubTelemetryDeliverer: TelemetryBatchDelivering {
    func deliver(_ batch: [PersistedTelemetryEnvelope]) async throws -> TelemetryBatchDeliveryResult {
        TelemetryBatchDeliveryResult(deliveredIDs: batch.map(\.id))
    }
}

private actor RecordingDeliveryDiagnostics: ObservabilityDeliveryDiagnosing {
    private(set) var latestSnapshot: (pendingCount: Int, oldestAgeSeconds: TimeInterval?)?

    func recordTelemetryQueueSnapshot(pendingCount: Int, oldestAgeSeconds: TimeInterval?) async {
        latestSnapshot = (pendingCount, oldestAgeSeconds)
    }

    func recordTelemetryFlushStarted(batchSize _: Int) async {}
    func recordTelemetryFlushSucceeded(batchSize _: Int, deliveredCount _: Int, failedCount _: Int) async {}
    func recordTelemetryFlushFailed(batchSize _: Int, reason _: String) async {}
    func recordCrashUploadStarted(reportCount _: Int) async {}
    func recordCrashUploadSucceeded(reportCount _: Int, deliveredCount _: Int, failedCount _: Int) async {}
    func recordCrashUploadFailed(reportCount _: Int, reason _: String) async {}
}

#endif
