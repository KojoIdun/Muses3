import Foundation

public actor ObservabilityLifecycleCoordinator {
    private let analytics: AnalyticsEngine
    private let errorReporter: ErrorReporter
    private var hasStartedAnalytics = false
    private var inFlightSyncTask: Task<Void, Never>?

    public init(analytics: AnalyticsEngine, errorReporter: ErrorReporter) {
        self.analytics = analytics
        self.errorReporter = errorReporter
    }

    public func applicationDidLaunch() async {
        await startAnalyticsIfNeeded()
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
        await synchronizePendingObservabilityWork()
    }

    public func sceneDidEnterBackground() async {
        await synchronizePendingObservabilityWork()
    }

    private func startAnalyticsIfNeeded() async {
        guard hasStartedAnalytics == false else { return }
        hasStartedAnalytics = true
        await analytics.start()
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
