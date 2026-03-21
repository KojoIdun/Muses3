import Foundation

public struct ObservabilityCenter: Sendable {
    public let logger: AppLogger
    public let analytics: AnalyticsEngine
    public let diagnostics: DiagnosticsCenter
    public let errorReporter: ErrorReporter
    public let errorPresenter: ErrorPresenter
    public let lifecycle: ObservabilityLifecycleCoordinator

    public init(
        logger: AppLogger,
        analytics: AnalyticsEngine,
        diagnostics: DiagnosticsCenter,
        errorReporter: ErrorReporter,
        errorPresenter: ErrorPresenter = ErrorPresenter(),
        lifecycle: ObservabilityLifecycleCoordinator? = nil
    ) {
        self.logger = logger
        self.analytics = analytics
        self.diagnostics = diagnostics
        self.errorReporter = errorReporter
        self.errorPresenter = errorPresenter
        self.lifecycle = lifecycle ?? ObservabilityLifecycleCoordinator(analytics: analytics, errorReporter: errorReporter)
    }

    public static func live(
        stores: ClientLocalPersistenceStores = ClientLocalPersistenceStores(),
        capabilities: ClientCapabilities = ClientCapabilities()
    ) -> ObservabilityCenter {
        let formatter = RedactedLogFormatter()
        let logger = AppLogger(destinations: [
            ConsoleLogDestination(formatter: formatter),
            LocalStoreLogDestination(outbox: stores.telemetryOutbox, formatter: formatter),
            UploadQueueLogDestination(outbox: stores.telemetryOutbox, formatter: formatter)
        ])
        let analytics = AnalyticsEngine(
            filter: PrivacyAwareEventFilter(),
            samplingPolicy: AnalyticsSamplingPolicy(defaultRate: 1.0),
            outbox: stores.telemetryOutbox,
            deliverer: HTTPTelemetryBatchDeliverer(),
            logger: logger
        )
        let diagnostics = DiagnosticsCenter(
            breadcrumbStore: stores.breadcrumbRingBuffer,
            snapshotStore: stores.featureStateSnapshot,
            logger: logger,
            debugOverlayState: capabilities.supportsDebugOverlay ? DebugOverlayState() : nil
        )
        let errorReporter = ErrorReporter(
            crashStore: stores.crashStagingReport,
            breadcrumbs: stores.breadcrumbRingBuffer,
            deliverer: HTTPCrashReportDeliverer()
        )
        return ObservabilityCenter(
            logger: logger,
            analytics: analytics,
            diagnostics: diagnostics,
            errorReporter: errorReporter
        )
    }
}
