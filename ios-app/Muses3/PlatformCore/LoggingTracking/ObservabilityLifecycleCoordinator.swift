import Foundation

public actor ObservabilityLifecycleCoordinator {
    private let analytics: AnalyticsEngine
    private let diagnostics: DiagnosticsCenter
    private let errorReporter: ErrorReporter
    private let catalogVerifier: any TelemetryCatalogVerifying
    private let catalogVerificationInterval: TimeInterval
    private let logger: AppLogger?
    private var hasStartedAnalytics = false
    private var lastCatalogVerificationAt: Date?
    private var inFlightSyncTask: Task<Void, Never>?

    public init(
        analytics: AnalyticsEngine,
        diagnostics: DiagnosticsCenter,
        errorReporter: ErrorReporter,
        catalogVerifier: any TelemetryCatalogVerifying = HTTPTelemetryCatalogVerifier(),
        catalogVerificationInterval: TimeInterval = 300,
        logger: AppLogger? = nil
    ) {
        self.analytics = analytics
        self.diagnostics = diagnostics
        self.errorReporter = errorReporter
        self.catalogVerifier = catalogVerifier
        self.catalogVerificationInterval = catalogVerificationInterval
        self.logger = logger
    }

    public func applicationDidLaunch() async {
        await startAnalyticsIfNeeded()
        await verifyCatalogVersionIfNeeded()
        await synchronizePendingObservabilityWork()
    }

    public func sceneDidBecomeActive() async {
        await startAnalyticsIfNeeded()
        await analytics.track(
            AnalyticsEvent(
                name: ObservabilityCatalog.AppLifecycle.foregrounded,
                type: .stateTransition,
                context: AnalyticsContext(featureArea: .platformCore),
                outcome: "foregrounded"
            )
        )
        await verifyCatalogVersionIfNeeded()
        await synchronizePendingObservabilityWork()
    }

    public func sceneDidEnterBackground() async {
        await startAnalyticsIfNeeded()
        await analytics.track(
            AnalyticsEvent(
                name: ObservabilityCatalog.AppLifecycle.backgrounded,
                type: .stateTransition,
                context: AnalyticsContext(featureArea: .platformCore),
                outcome: "backgrounded"
            )
        )
        await synchronizePendingObservabilityWork()
    }

    private func startAnalyticsIfNeeded() async {
        guard hasStartedAnalytics == false else { return }
        hasStartedAnalytics = true
        await analytics.start()
    }

    private func verifyCatalogVersionIfNeeded() async {
        if let lastCatalogVerificationAt,
           Date().timeIntervalSince(lastCatalogVerificationAt) < catalogVerificationInterval {
            return
        }

        lastCatalogVerificationAt = Date()

        switch await catalogVerifier.verifyCatalogVersion(localVersion: ObservabilityCatalog.catalogVersion) {
        case .matching:
            await analytics.track(
                AnalyticsEvent(
                    name: ObservabilityCatalog.Observability.catalogVerified,
                    type: .stateTransition,
                    payload: AnalyticsPayload(attributes: [
                        "catalog_version": ObservabilityCatalog.catalogVersion,
                        "verification_interval_seconds": String(Int(catalogVerificationInterval))
                    ]),
                    context: AnalyticsContext(featureArea: .platformCore),
                    outcome: "matching"
                )
            )
            await diagnostics.captureBreadcrumb(
                category: "observability_catalog",
                message: "catalog_version_verified",
                metadata: [
                    "catalog_version": ObservabilityCatalog.catalogVersion,
                    "verification_interval_seconds": String(Int(catalogVerificationInterval))
                ]
            )
        case .mismatch(let remoteVersion):
            await analytics.track(
                AnalyticsEvent(
                    name: ObservabilityCatalog.Observability.catalogMismatchDetected,
                    type: .stateTransition,
                    severity: .warning,
                    payload: AnalyticsPayload(attributes: [
                        "local_version": ObservabilityCatalog.catalogVersion,
                        "remote_version": remoteVersion,
                        "severity": TelemetrySeverity.warning.rawValue
                    ]),
                    context: AnalyticsContext(featureArea: .platformCore),
                    outcome: "mismatch"
                )
            )
            await diagnostics.captureBreadcrumb(
                category: "observability_catalog",
                message: "catalog_version_mismatch",
                metadata: [
                    "local_version": ObservabilityCatalog.catalogVersion,
                    "remote_version": remoteVersion,
                    "verification_interval_seconds": String(Int(catalogVerificationInterval))
                ]
            )
            await logger?.log(
                .notice,
                "Telemetry catalog version mismatch detected",
                context: LogContext(
                    category: .analytics,
                    metadata: [
                        "local_version": ObservabilityCatalog.catalogVersion,
                        "remote_version": remoteVersion
                    ]
                )
            )
        case .failed(let reason):
            await analytics.track(
                AnalyticsEvent(
                    name: ObservabilityCatalog.Observability.catalogVerificationFailed,
                    type: .stateTransition,
                    severity: .error,
                    payload: AnalyticsPayload(attributes: [
                        "catalog_version": ObservabilityCatalog.catalogVersion,
                        "reason": reason,
                        "verification_interval_seconds": String(Int(catalogVerificationInterval)),
                        "severity": TelemetrySeverity.error.rawValue
                    ]),
                    context: AnalyticsContext(featureArea: .platformCore),
                    outcome: "failed"
                )
            )
            await diagnostics.captureBreadcrumb(
                category: "observability_catalog",
                message: "catalog_version_verification_failed",
                metadata: [
                    "catalog_version": ObservabilityCatalog.catalogVersion,
                    "reason": reason,
                    "verification_interval_seconds": String(Int(catalogVerificationInterval))
                ]
            )
            await logger?.log(
                .notice,
                "Telemetry catalog version verification failed",
                context: LogContext(
                    category: .analytics,
                    metadata: [
                        "catalog_version": ObservabilityCatalog.catalogVersion,
                        "reason": reason
                    ]
                )
            )
        }
    }

    private func synchronizePendingObservabilityWork() async {
        if let inFlightSyncTask {
            await inFlightSyncTask.value
            return
        }

        let task = Task {
            await analytics.triggerFlush()
            await errorReporter.uploadPendingReports()
        }

        inFlightSyncTask = task
        await task.value
        inFlightSyncTask = nil
    }
}
