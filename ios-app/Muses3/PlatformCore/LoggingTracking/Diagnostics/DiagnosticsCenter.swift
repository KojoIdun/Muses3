import Foundation

public actor DiagnosticsCenter {
    private let redactor: SecretRedactor
    private let breadcrumbStore: BreadcrumbRingBufferStoring
    private let snapshotStore: FeatureStateSnapshotStoring
    private let logger: AppLogger?
    private let debugOverlayState: DebugOverlayState?

    public init(
        breadcrumbStore: BreadcrumbRingBufferStoring,
        snapshotStore: FeatureStateSnapshotStoring,
        logger: AppLogger? = nil,
        redactor: SecretRedactor = SecretRedactor(),
        debugOverlayState: DebugOverlayState? = nil
    ) {
        self.breadcrumbStore = breadcrumbStore
        self.snapshotStore = snapshotStore
        self.logger = logger
        self.redactor = redactor
        self.debugOverlayState = debugOverlayState
    }

    public func captureBreadcrumb(category: String, message: String, metadata: [String: String] = [:]) async {
        let record = BreadcrumbRecord(
            category: category,
            message: redactor.redact(message),
            metadata: redactor.redact(metadata: metadata)
        )
        try? await breadcrumbStore.append(record)
        await MainActor.run { debugOverlayState?.update(breadcrumb: record) }
    }

    public func captureStateTransition(featureKey: String, from oldState: String, to newState: String, metadata: [String: String] = [:]) async {
        let transition = "\(oldState)->\(newState)"
        let payload = redactor.redact(metadata: metadata).merging(["transition": transition], uniquingKeysWith: { _, new in new })
        let record = FeatureStateSnapshotRecord(featureKey: featureKey, payload: (try? JSONEncoder().encode(payload)) ?? Data())
        try? await snapshotStore.save(record)
        await logger?.log(.info, "State transition captured", context: LogContext(category: .diagnostics, metadata: ["feature": featureKey, "transition": transition]))
        await MainActor.run { debugOverlayState?.update(stateTransition: transition) }
    }

    public func captureRequestAudit(_ audit: RequestAudit) async {
        let sanitized = RequestAudit(
            id: audit.id,
            endpoint: redactor.redact(audit.endpoint),
            method: audit.method,
            statusCode: audit.statusCode,
            metadata: redactor.redact(metadata: audit.metadata),
            recordedAt: audit.recordedAt
        )
        await captureBreadcrumb(category: "request", message: "\(sanitized.method) \(sanitized.endpoint)", metadata: sanitized.metadata)
        await MainActor.run { debugOverlayState?.update(requestAudit: sanitized) }
    }

    public func overlayState() -> DebugOverlayState? {
        debugOverlayState
    }
}
