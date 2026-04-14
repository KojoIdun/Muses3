import Foundation

public actor OfflineQueueCoordinator {
    public typealias ReplayHandler = @Sendable (OfflineQueueItem) async throws -> Void

    private let queue: any OfflineQueue
    private let telemetry: OfflineQueueTelemetry
    private let replayHandler: ReplayHandler
    private let baseRetryDelay: TimeInterval
    private let maxAttempts: Int

    public init(
        queue: any OfflineQueue,
        telemetry: OfflineQueueTelemetry,
        baseRetryDelay: TimeInterval = 5,
        maxAttempts: Int = 5,
        replayHandler: @escaping ReplayHandler
    ) {
        self.queue = queue
        self.telemetry = telemetry
        self.replayHandler = replayHandler
        self.baseRetryDelay = max(1, baseRetryDelay)
        self.maxAttempts = max(1, maxAttempts)
    }

    public func enqueue(operation: String, payload: Data, featureArea: FeatureArea) async {
        await queue.enqueue(
            OfflineQueueItem(
                operation: operation,
                payload: payload,
                featureArea: featureArea
            )
        )
        await telemetry.operationQueued(operation: operation, featureArea: featureArea)
    }

    public func replayDueItems(now: Date = Date(), limit: Int = 20) async {
        let items = await queue.dueItems(now: now, limit: limit)
        for item in items {
            await telemetry.replayStarted(operation: item.operation, featureArea: item.featureArea, attemptCount: item.attemptCount)
            do {
                try await replayHandler(item)
                await queue.markSucceeded(id: item.id)
                await telemetry.replaySucceeded(operation: item.operation, featureArea: item.featureArea)
            } catch {
                let nextAttemptCount = item.attemptCount + 1
                let appError = await telemetry.replayFailed(operation: item.operation, featureArea: item.featureArea, attemptCount: nextAttemptCount, error: error)
                if item.attemptCount + 1 >= maxAttempts {
                    await queue.markSucceeded(id: item.id)
                    await telemetry.deadLettered(operation: item.operation, featureArea: item.featureArea, attemptCount: nextAttemptCount, reason: appError.code.rawValue)
                    continue
                }

                let retryDelay = baseRetryDelay * pow(2, Double(item.attemptCount))
                let retryAt = now.addingTimeInterval(retryDelay)
                await queue.markFailed(id: item.id, retryAt: retryAt)
                await telemetry.retryScheduled(operation: item.operation, featureArea: item.featureArea, attemptCount: nextAttemptCount, retryAt: retryAt)
            }
        }
    }
}
