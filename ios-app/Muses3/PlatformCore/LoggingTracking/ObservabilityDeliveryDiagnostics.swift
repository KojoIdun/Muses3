import Foundation

public protocol ObservabilityDeliveryDiagnosing: Sendable {
    func recordTelemetryQueueSnapshot(pendingCount: Int, oldestAgeSeconds: TimeInterval?) async
    func recordTelemetryFlushStarted(batchSize: Int) async
    func recordTelemetryFlushSucceeded(batchSize: Int, deliveredCount: Int, failedCount: Int) async
    func recordTelemetryFlushFailed(batchSize: Int, reason: String) async
    func recordCrashUploadStarted(reportCount: Int) async
    func recordCrashUploadSucceeded(reportCount: Int, deliveredCount: Int, failedCount: Int) async
    func recordCrashUploadFailed(reportCount: Int, reason: String) async
}

public nonisolated struct NoOpObservabilityDeliveryDiagnostics: ObservabilityDeliveryDiagnosing {
    public nonisolated init() {}

    public func recordTelemetryQueueSnapshot(pendingCount _: Int, oldestAgeSeconds _: TimeInterval?) async {}
    public func recordTelemetryFlushStarted(batchSize _: Int) async {}
    public func recordTelemetryFlushSucceeded(batchSize _: Int, deliveredCount _: Int, failedCount _: Int) async {}
    public func recordTelemetryFlushFailed(batchSize _: Int, reason _: String) async {}
    public func recordCrashUploadStarted(reportCount _: Int) async {}
    public func recordCrashUploadSucceeded(reportCount _: Int, deliveredCount _: Int, failedCount _: Int) async {}
    public func recordCrashUploadFailed(reportCount _: Int, reason _: String) async {}
}

public actor ObservabilityDeliveryDiagnostics: ObservabilityDeliveryDiagnosing {
    private let diagnostics: DiagnosticsCenter
    private let logger: AppLogger?

    public init(diagnostics: DiagnosticsCenter, logger: AppLogger? = nil) {
        self.diagnostics = diagnostics
        self.logger = logger
    }

    public func recordTelemetryQueueSnapshot(pendingCount: Int, oldestAgeSeconds: TimeInterval?) async {
        var metadata: [String: String] = [
            "pending_count": String(pendingCount)
        ]
        if let oldestAgeSeconds {
            metadata["oldest_age_seconds"] = String(Int(oldestAgeSeconds.rounded()))
        }
        await record(
            category: "telemetry_delivery",
            message: "telemetry_queue_snapshot",
            severity: .info,
            metadata: metadata
        )
    }

    public func recordTelemetryFlushStarted(batchSize: Int) async {
        await record(
            category: "telemetry_delivery",
            message: "telemetry_flush_started",
            severity: .info,
            metadata: ["batch_size": String(batchSize)]
        )
    }

    public func recordTelemetryFlushSucceeded(batchSize: Int, deliveredCount: Int, failedCount: Int) async {
        let outcome = failedCount == 0 ? "telemetry_flush_succeeded" : "telemetry_flush_partially_failed"
        await diagnostics.captureStateTransition(
            featureKey: "observability.telemetry_delivery",
            from: "pending_flush",
            to: failedCount == 0 ? "delivered" : "retry_scheduled",
            metadata: [
                "batch_size": String(batchSize),
                "delivered_count": String(deliveredCount),
                "failed_count": String(failedCount)
            ]
        )
        await record(
            category: "telemetry_delivery",
            message: outcome,
            severity: failedCount == 0 ? .info : .notice,
            metadata: [
                "batch_size": String(batchSize),
                "delivered_count": String(deliveredCount),
                "failed_count": String(failedCount)
            ]
        )
    }

    public func recordTelemetryFlushFailed(batchSize: Int, reason: String) async {
        await diagnostics.captureStateTransition(
            featureKey: "observability.telemetry_delivery",
            from: "pending_flush",
            to: "failed",
            metadata: [
                "batch_size": String(batchSize),
                "reason": reason
            ]
        )
        await record(
            category: "telemetry_delivery",
            message: "telemetry_flush_failed",
            severity: .error,
            metadata: [
                "batch_size": String(batchSize),
                "reason": reason
            ]
        )
    }

    public func recordCrashUploadStarted(reportCount: Int) async {
        await record(
            category: "crash_delivery",
            message: "crash_upload_started",
            severity: .info,
            metadata: ["report_count": String(reportCount)]
        )
    }

    public func recordCrashUploadSucceeded(reportCount: Int, deliveredCount: Int, failedCount: Int) async {
        let outcome = failedCount == 0 ? "crash_upload_succeeded" : "crash_upload_partially_failed"
        await diagnostics.captureStateTransition(
            featureKey: "observability.crash_delivery",
            from: "pending_upload",
            to: failedCount == 0 ? "uploaded" : "retry_scheduled",
            metadata: [
                "report_count": String(reportCount),
                "delivered_count": String(deliveredCount),
                "failed_count": String(failedCount)
            ]
        )
        await record(
            category: "crash_delivery",
            message: outcome,
            severity: failedCount == 0 ? .info : .notice,
            metadata: [
                "report_count": String(reportCount),
                "delivered_count": String(deliveredCount),
                "failed_count": String(failedCount)
            ]
        )
    }

    public func recordCrashUploadFailed(reportCount: Int, reason: String) async {
        await diagnostics.captureStateTransition(
            featureKey: "observability.crash_delivery",
            from: "pending_upload",
            to: "failed",
            metadata: [
                "report_count": String(reportCount),
                "reason": reason
            ]
        )
        await record(
            category: "crash_delivery",
            message: "crash_upload_failed",
            severity: .error,
            metadata: [
                "report_count": String(reportCount),
                "reason": reason
            ]
        )
    }

    private func record(category: String, message: String, severity: LogSeverity, metadata: [String: String]) async {
        await diagnostics.captureBreadcrumb(category: category, message: message, metadata: metadata)
        await logger?.log(
            severity,
            message,
            context: LogContext(category: .analytics, metadata: metadata)
        )
    }
}
