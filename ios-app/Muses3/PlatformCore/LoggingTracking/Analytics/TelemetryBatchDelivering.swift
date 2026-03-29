import Foundation

public nonisolated struct TelemetryBatchDeliveryResult: Sendable {
    public let deliveredIDs: [UUID]
    public let failedIDsByReason: [UUID: String]

    public init(
        deliveredIDs: [UUID] = [],
        failedIDsByReason: [UUID: String] = [:]
    ) {
        self.deliveredIDs = deliveredIDs
        self.failedIDsByReason = failedIDsByReason
    }
}

public protocol TelemetryBatchDelivering: Sendable {
    func deliver(_ batch: [PersistedTelemetryEnvelope]) async throws -> TelemetryBatchDeliveryResult
}

public nonisolated struct NoOpTelemetryBatchDeliverer: TelemetryBatchDelivering {
    public nonisolated init() {}

    public func deliver(_ batch: [PersistedTelemetryEnvelope]) async throws -> TelemetryBatchDeliveryResult {
        TelemetryBatchDeliveryResult(
            failedIDsByReason: Dictionary(
                uniqueKeysWithValues: batch.map { ($0.id, "delivery_unconfigured") }
            )
        )
    }
}
