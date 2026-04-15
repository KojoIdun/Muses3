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
        telemetry: InfrastructureTelemetry
    ) {
        self.sessionManager = sessionManager
        self.bootstrapService = bootstrapService
        self.pendingLogoutService = pendingLogoutService
        self.telemetry = telemetry
    }

    func handleAppLaunch() async {
        // Deliver any server-side revocation that was queued while offline.
        // This runs before session bootstrap so a pending logout token is
        // never mistakenly restored as an active session.
        await pendingLogoutService.drainIfNeeded()
        await bootstrapService.bootstrapSessionState()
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
            // App was in the background for 15+ minutes — re-run the full bootstrap
            // so we re-validate the session, drain any queued pending logouts, and
            // pick up any state changes that happened while suspended.
            await pendingLogoutService.drainIfNeeded()
            await bootstrapService.bootstrapSessionState()
            await telemetry.trackSession(
                .restored,
                severity: .notice,
                metadata: ["source": "lifecycle", "phase": "active", "trigger": "background_refresh"],
                outcome: sessionManager.isAuthenticated ? "session_valid" : "session_missing"
            )
        } else {
            // Short background — just clear any session that expired while suspended.
            sessionManager.clearExpiredSessionIfNeeded()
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
