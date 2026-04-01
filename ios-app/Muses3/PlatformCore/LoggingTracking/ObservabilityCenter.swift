import Foundation

public struct ObservabilityCenter: Sendable {
    public let logger: AppLogger
    public let analytics: AnalyticsEngine
    public let diagnostics: DiagnosticsCenter
    public let errorReporter: ErrorReporter
    public let errorPresenter: ErrorPresenter
    public let catalogVerifier: any TelemetryCatalogVerifying
    public let lifecycle: ObservabilityLifecycleCoordinator

    public init(
        logger: AppLogger,
        analytics: AnalyticsEngine,
        diagnostics: DiagnosticsCenter,
        errorReporter: ErrorReporter,
        catalogVerifier: (any TelemetryCatalogVerifying)? = nil,
        errorPresenter: ErrorPresenter = ErrorPresenter(),
        lifecycle: ObservabilityLifecycleCoordinator? = nil
    ) {
        self.logger = logger
        self.analytics = analytics
        self.diagnostics = diagnostics
        self.errorReporter = errorReporter
        let resolvedCatalogVerifier = catalogVerifier ?? HTTPTelemetryCatalogVerifier()
        self.catalogVerifier = resolvedCatalogVerifier
        self.errorPresenter = errorPresenter
        self.lifecycle = lifecycle ?? ObservabilityLifecycleCoordinator(
            analytics: analytics,
            diagnostics: diagnostics,
            errorReporter: errorReporter,
            catalogVerifier: resolvedCatalogVerifier,
            logger: logger
        )
    }

    public static func live(
        stores: ClientLocalPersistenceStores = ClientLocalPersistenceStores(),
        capabilities: ClientCapabilities = ClientCapabilities(),
        telemetryDeliveryConfiguration: TelemetryDeliveryConfiguration = .default
    ) -> ObservabilityCenter {
        let formatter = RedactedLogFormatter()
        let logger = AppLogger(destinations: [
            ConsoleLogDestination(formatter: formatter),
            LocalStoreLogDestination(outbox: stores.telemetryOutbox, formatter: formatter),
            UploadQueueLogDestination(outbox: stores.telemetryOutbox, formatter: formatter)
        ])
        let diagnostics = DiagnosticsCenter(
            breadcrumbStore: stores.breadcrumbRingBuffer,
            snapshotStore: stores.featureStateSnapshot,
            logger: logger,
            debugOverlayState: capabilities.supportsDebugOverlay ? DebugOverlayState() : nil
        )
        let deliveryDiagnostics = ObservabilityDeliveryDiagnostics(diagnostics: diagnostics, logger: logger)
        let analytics = AnalyticsEngine(
            filter: PrivacyAwareEventFilter(),
            samplingPolicy: AnalyticsSamplingPolicy(defaultRate: 1.0),
            outbox: stores.telemetryOutbox,
            deliverer: HTTPTelemetryBatchDeliverer(),
            deliveryDiagnostics: deliveryDiagnostics,
            logger: logger,
            deliveryConfiguration: telemetryDeliveryConfiguration
        )
        let errorReporter = ErrorReporter(
            crashStore: stores.crashStagingReport,
            breadcrumbs: stores.breadcrumbRingBuffer,
            deliverer: HTTPCrashReportDeliverer(),
            deliveryDiagnostics: deliveryDiagnostics
        )
        return ObservabilityCenter(
            logger: logger,
            analytics: analytics,
            diagnostics: diagnostics,
            errorReporter: errorReporter
        )
    }
}
