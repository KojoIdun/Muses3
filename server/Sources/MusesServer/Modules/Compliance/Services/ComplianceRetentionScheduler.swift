import NIOCore
import Vapor

private enum RetentionSchedulerTaskKey: StorageKey {
    typealias Value = RepeatedTask
}

enum ComplianceRetentionScheduler {
    static func start(on app: Application) {
        guard app.storage[RetentionSchedulerTaskKey.self] == nil else {
            return
        }

        let enabled = Environment.get("OBSERVABILITY_RETENTION_SCHEDULER_ENABLED")?.lowercased()
        if enabled == "false" || enabled == "0" || enabled == "off" {
            app.logger.info("compliance.retention.scheduler.disabled")
            return
        }

        let everyHours = max(1, Environment.get("OBSERVABILITY_RETENTION_INTERVAL_HOURS").flatMap(Int.init) ?? 24)
        let retentionDays = max(1, Environment.get("OBSERVABILITY_RETENTION_DAYS").flatMap(Int.init) ?? 30)

        let task = app.eventLoopGroup.next().scheduleRepeatedTask(
            initialDelay: .hours(1),
            delay: .hours(Int64(everyHours))
        ) { _ in
            app.eventLoopGroup.next().makeFutureWithTask {
                do {
                    _ = try await DataRetentionService.run(on: app.db, logger: app.logger, retentionDays: retentionDays)
                } catch {
                    app.logger.error("compliance.retention.scheduler.failed", metadata: ["error": .string(String(describing: error))])
                }
            }
        }

        app.storage[RetentionSchedulerTaskKey.self] = task
        app.logger.info("compliance.retention.scheduler.started", metadata: [
            "interval_hours": .string(String(everyHours)),
            "retention_days": .string(String(retentionDays))
        ])
    }

    static func stop(on app: Application) {
        guard app.storage[RetentionSchedulerTaskKey.self] != nil else {
            return
        }
        app.storage[RetentionSchedulerTaskKey.self]?.cancel()
        app.storage[RetentionSchedulerTaskKey.self] = nil
        app.logger.info("compliance.retention.scheduler.stopped")
    }
}
