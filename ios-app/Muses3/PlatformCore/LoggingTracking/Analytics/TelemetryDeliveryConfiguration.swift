import Foundation

public struct TelemetryDeliveryConfiguration: Sendable, Equatable {
    public let flushInterval: TimeInterval
    public let maxBatchesPerFlush: Int
    public let batchSize: Int
    public let maxBackoffSeconds: TimeInterval

    public init(
        flushInterval: TimeInterval = 30,
        maxBatchesPerFlush: Int = 5,
        batchSize: Int = 50,
        maxBackoffSeconds: TimeInterval = 300
    ) {
        self.flushInterval = max(1, flushInterval)
        self.maxBatchesPerFlush = max(1, maxBatchesPerFlush)
        self.batchSize = max(1, batchSize)
        self.maxBackoffSeconds = max(1, maxBackoffSeconds)
    }

    public nonisolated(unsafe) static let `default` = TelemetryDeliveryConfiguration()
}
