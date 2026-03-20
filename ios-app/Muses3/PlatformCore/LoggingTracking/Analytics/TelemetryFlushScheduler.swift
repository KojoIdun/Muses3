import Combine
import Foundation

public actor TelemetryFlushScheduler {
    public typealias FlushOperation = @Sendable () async -> Void

    private let interval: TimeInterval
    private let operation: FlushOperation
    private var isRunning = false

    public init(interval: TimeInterval = 30, operation: @escaping FlushOperation) {
        self.interval = interval
        self.operation = operation
    }

    public func start() {
        guard isRunning == false else { return }
        isRunning = true
        Task {
            while await self.isRunning {
                try? await Task.sleep(nanoseconds: UInt64(self.interval * 1_000_000_000))
                guard await self.isRunning else { break }
                await self.operation()
            }
        }
    }

    public func stop() {
        isRunning = false
    }

    public func triggerNow() async {
        await operation()
    }
}
