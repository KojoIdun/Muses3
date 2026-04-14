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
    private let telemetry: InfrastructureTelemetry

    init(
        sessionManager: any SessionManaging,
        bootstrapService: SessionBootstrapService,
        telemetry: InfrastructureTelemetry
    ) {
        self.sessionManager = sessionManager
        self.bootstrapService = bootstrapService
        self.telemetry = telemetry
    }

    func handleAppLaunch() async {
        await bootstrapService.bootstrapSessionState()
    }

    func handleDidBecomeActive() async {
        sessionManager.clearExpiredSessionIfNeeded()
        await telemetry.trackSession(
            .restored,
            severity: .notice,
            metadata: ["source": "lifecycle", "phase": "active"],
            outcome: sessionManager.isAuthenticated ? "session_valid" : "session_missing"
        )
    }

    func handleDidEnterBackground() async {
        await telemetry.trackSession(
            .restored,
            severity: .notice,
            metadata: ["source": "lifecycle", "phase": "background"],
            outcome: sessionManager.isAuthenticated ? "session_cached" : "session_missing"
        )
    }
}
