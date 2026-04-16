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
        apiClient: any APIClient,
        profileAPIClient: any ProfileAPIClient,
        telemetry: InfrastructureTelemetry
    ) -> MainTabShellView {
        MainTabShellView(
            userID: userID,
            sessionManager: sessionManager,
            apiClient: apiClient,
            profileAPIClient: profileAPIClient,
            telemetry: telemetry
        )
    }
}
