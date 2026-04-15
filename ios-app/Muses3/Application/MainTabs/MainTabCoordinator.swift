//
//  MainTabCoordinator.swift
//  Muses3
//
//  Assembly point for the authenticated shell.
//  Wire additional tab-level service dependencies here as features mature.
//

import SwiftUI

enum MainTabCoordinator {

    static func makeShell(
        userID: UserID,
        sessionManager: any SessionManaging,
        telemetry: InfrastructureTelemetry
    ) -> MainTabShellView {
        MainTabShellView(userID: userID, sessionManager: sessionManager, telemetry: telemetry)
    }
}
