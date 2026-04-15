//
//  AppLifecycleManager.swift
//  Muses3
//
//  Created by Kojo  on 3/8/26.
//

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

    /// Timestamp captured when the app moves to the background.
    /// Used to decide whether a full state refresh is needed on the next foreground.
    private var backgroundedAt: Date?

    /// After this many seconds in the background, re-run the full bootstrap on return
    /// so session validity, expiry, and pending logouts are re-checked.
    private let backgroundRefreshThreshold: TimeInterval = 15 * 60

    init(
        sessionManager: any SessionManaging,
        bootstrapService: SessionBootstrapService,
        pendingLogoutService: PendingLogoutService,
        tokenRefreshService: TokenRefreshService,
        pushNotificationService: PushNotificationService,
        versionGateService: AppVersionGateService,
        telemetry: InfrastructureTelemetry
    ) {
        self.sessionManager = sessionManager
        self.bootstrapService = bootstrapService
        self.pendingLogoutService = pendingLogoutService
        self.tokenRefreshService = tokenRefreshService
        self.pushNotificationService = pushNotificationService
        self.versionGateService = versionGateService
        self.telemetry = telemetry
    }

    func handleAppLaunch() async {
        // 1. Check whether the server requires a newer app version before anything
        //    else so we can block users on a forced-update screen immediately.
        let gateResult = await versionGateService.check()
        if case .forceUpdate(let minVersion) = gateResult {
            versionGateService.presentForceUpdateAlert(minimumVersion: minVersion)
            // Do not proceed with session bootstrap when a force-update is active.
            return
        }

        // 2. Deliver any server-side revocation queued while offline so a pending
        //    logout token is never mistakenly restored as an active session.
        await pendingLogoutService.drainIfNeeded()

        // 3. Restore session from Keychain / UserDefaults snapshot.
        await bootstrapService.bootstrapSessionState()

        // 4. If a valid session exists, register for push notifications so future
        //    app events can be delivered while the app is in the background.
        if sessionManager.isAuthenticated {
            await pushNotificationService.requestAuthorizationAndRegister()
        }
    }

    func handleDidBecomeActive() async {
        defer { backgroundedAt = nil }

        let wasBackgroundedLong: Bool
        if let backgroundedAt {
            wasBackgroundedLong = Date().timeIntervalSince(backgroundedAt) >= backgroundRefreshThreshold
        } else {
            wasBackgroundedLong = false
        }

        if wasBackgroundedLong {
            // App was suspended for 15+ minutes: re-run the full bootstrap to
            // revalidate the session, drain pending logouts, and check version gate.
            let gateResult = await versionGateService.check()
            if case .forceUpdate(let minVersion) = gateResult {
                versionGateService.presentForceUpdateAlert(minimumVersion: minVersion)
                return
            }
            await pendingLogoutService.drainIfNeeded()
            await bootstrapService.bootstrapSessionState()
            await telemetry.trackSession(
                .restored,
                severity: .notice,
                metadata: ["source": "lifecycle", "phase": "active", "trigger": "background_refresh"],
                outcome: sessionManager.isAuthenticated ? "session_valid" : "session_missing"
            )
        } else {
            // Short background: clear any expired session and proactively refresh
            // the access token if it is close to expiry.
            sessionManager.clearExpiredSessionIfNeeded()
            if sessionManager.isAuthenticated, tokenRefreshService.isNearExpiry {
                await tokenRefreshService.attemptRefresh()
            }
            await telemetry.trackSession(
                .restored,
                severity: .notice,
                metadata: ["source": "lifecycle", "phase": "active", "trigger": "foreground"],
                outcome: sessionManager.isAuthenticated ? "session_valid" : "session_missing"
            )
        }
    }

    func handleDidEnterBackground() async {
        backgroundedAt = Date()
        await telemetry.trackSession(
            .restored,
            severity: .notice,
            metadata: ["source": "lifecycle", "phase": "background"],
            outcome: sessionManager.isAuthenticated ? "session_cached" : "session_missing"
        )
    }
}
