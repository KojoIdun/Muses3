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
        telemetry: InfrastructureTelemetry
    ) -> MainTabShellView {
        MainTabShellView(userID: userID, telemetry: telemetry)
    }
}
