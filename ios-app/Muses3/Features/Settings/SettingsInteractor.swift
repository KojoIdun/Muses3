//
//  SettingsInteractor.swift
//  Muses3
//
//  VIPER Interactor for the Settings feature.
//

import Foundation

protocol SettingsInteracting: AnyObject {
    func loadSettings() async throws -> SettingsEntity.SettingsState
    func updateNotifications(enabled: Bool) async throws
    func updateAnalyticsOptOut(optOut: Bool) async throws
    func updatePrivacyMode(_ mode: SettingsEntity.PrivacyMode) async throws
    func signOut() async throws
}

final class SettingsInteractor: SettingsInteracting {

    private let sessionManager: any SessionManaging
    private let apiClient: any APIClient

    init(sessionManager: any SessionManaging, apiClient: any APIClient) {
        self.sessionManager = sessionManager
        self.apiClient = apiClient
    }

    func loadSettings() async throws -> SettingsEntity.SettingsState {
        .defaultState
    }

    func updateNotifications(enabled: Bool) async throws {
        // Will be implemented when settings endpoint is ready
    }

    func updateAnalyticsOptOut(optOut: Bool) async throws {
        // Will be implemented when analytics settings endpoint is ready
    }

    func updatePrivacyMode(_ mode: SettingsEntity.PrivacyMode) async throws {
        // Will be implemented when privacy settings endpoint is ready
    }

    func signOut() async throws {
        sessionManager.endSession(clearPersistedToken: true)
    }
}
