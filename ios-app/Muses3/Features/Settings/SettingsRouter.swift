//
//  SettingsRouter.swift
//  Muses3
//
//  VIPER Router for the Settings feature.
//  Navigation is session-driven via AppCoordinator for sign-out.
//  For sub-settings, routes are pushed through AppRouter.
//

import Foundation

protocol SettingsRouting: AnyObject {
    func navigateToNotificationSettings()
    func navigateToPrivacySettings()
    func navigateToAnalyticsSettings()
    func navigateToAccountCenter()
}

final class SettingsRouter: SettingsRouting {

    private let router: any Routing

    init(router: any Routing) {
        self.router = router
    }

    func navigateToNotificationSettings() {
        // Route when sub-screens are added to AppRoute
    }

    func navigateToPrivacySettings() {
        // Route when sub-screens are added to AppRoute
    }

    func navigateToAnalyticsSettings() {
        // Route when sub-screens are added to AppRoute
    }

    func navigateToAccountCenter() {
        // Route when AccountCenter is added to AppRoute
    }
}
