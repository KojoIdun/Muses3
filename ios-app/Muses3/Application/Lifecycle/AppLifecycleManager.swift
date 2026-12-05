import Foundation

@MainActor
final class AppLifecycleManager {
    private let sessionManager: any SessionManaging
    private let bootstrapService: SessionBootstrapService
    private let pendingLogoutService: PendingLogoutService
    private let tokenRefreshService: TokenRefreshService
    private let pushNotificationService: PushNotificationService
    private let versionGateService: AppVersionGateService
    private let telemetry: InfrastructureTelemetry
    private let restoreSignup: @MainActor () async -> Void
    private var backgroundedAt: Date?
    private let backgroundRefreshThreshold: TimeInterval = 15 * 60
    // Prevents handleDidBecomeActive from racing handleAppLaunch at cold start.
    // SwiftUI can deliver scenePhase == .active and the root .task simultaneously,
    // which would run two concurrent bootstraps and corrupt token state.
    private var hasCompletedLaunch = false

    init(
        sessionManager: any SessionManaging,
        bootstrapService: SessionBootstrapService,
        pendingLogoutService: PendingLogoutService,
        tokenRefreshService: TokenRefreshService,
        pushNotificationService: PushNotificationService,
        versionGateService: AppVersionGateService,
        telemetry: InfrastructureTelemetry,
        restoreSignup: @escaping @MainActor () async -> Void
    ) {
        self.sessionManager = sessionManager
        self.bootstrapService = bootstrapService
        self.pendingLogoutService = pendingLogoutService
        self.tokenRefreshService = tokenRefreshService
        self.pushNotificationService = pushNotificationService
        self.versionGateService = versionGateService
        self.telemetry = telemetry
        self.restoreSignup = restoreSignup
    }

    func handleAppLaunch() async {
        defer { hasCompletedLaunch = true }
        let gateResult = await versionGateService.check()
        if case .forceUpdate(let minVersion) = gateResult {
            versionGateService.presentForceUpdateAlert(minimumVersion: minVersion)
            return
        }
        await pendingLogoutService.drainIfNeeded()
        await bootstrapService.bootstrapSessionState()
        if sessionManager.isAuthenticated {
            await pushNotificationService.requestAuthorizationAndRegister()
        } else {
            await restoreSignup()
        }
    }

    func handleDidBecomeActive() async {
        // Cold-launch guard: if handleAppLaunch has not finished yet, this call
        // arrived via scenePhase == .active racing the root .task. Skip to avoid
        // two concurrent bootstraps that can corrupt token state.
        guard hasCompletedLaunch else { return }
        defer { backgroundedAt = nil }
        let wasBackgroundedLong: Bool
        if let backgroundedAt {
            wasBackgroundedLong = Date().timeIntervalSince(backgroundedAt) >= backgroundRefreshThreshold
        } else {
            wasBackgroundedLong = false
        }
        if wasBackgroundedLong {
            let gateResult = await versionGateService.check()
            if case .forceUpdate(let minVersion) = gateResult {
                versionGateService.presentForceUpdateAlert(minimumVersion: minVersion)
                return
            }
            await pendingLogoutService.drainIfNeeded()
            await bootstrapService.bootstrapSessionState()
            await telemetry.trackSession(.restored, severity: .notice,
                metadata: ["source": "lifecycle", "phase": "active", "trigger": "background_refresh"],
                outcome: sessionManager.isAuthenticated ? "session_valid" : "session_missing")
        } else {
            if let current = sessionManager.currentSession, current.isExpired {
                // Session expired while app was idle — attempt silent token refresh before
                // forcing the user back to the login screen. Only clear if refresh fails.
                let refreshed = await tokenRefreshService.attemptRefresh(fallbackUserID: current.userID)
                if !refreshed {
                    sessionManager.clearExpiredSessionIfNeeded()
                }
            } else {
                sessionManager.clearExpiredSessionIfNeeded()
                if sessionManager.isAuthenticated, tokenRefreshService.isNearExpiry {
                    await tokenRefreshService.attemptRefresh()
                }
            }
            await telemetry.trackSession(.restored, severity: .notice,
                metadata: ["source": "lifecycle", "phase": "active", "trigger": "foreground"],
                outcome: sessionManager.isAuthenticated ? "session_valid" : "session_missing")
        }
        if !sessionManager.isAuthenticated {
            await restoreSignup()
        }
    }

    func handleDidEnterBackground() async {
        backgroundedAt = Date()
        await telemetry.trackSession(.restored, severity: .notice,
            metadata: ["source": "lifecycle", "phase": "background"],
            outcome: sessionManager.isAuthenticated ? "session_cached" : "session_missing")
    }
}
