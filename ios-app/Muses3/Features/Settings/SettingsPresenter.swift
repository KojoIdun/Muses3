//
//  SettingsPresenter.swift
//  Muses3
//
//  VIPER Presenter for the Settings feature.
//

import Foundation
import Combine

protocol SettingsPresenting: ObservableObject {
    var settings: SettingsEntity.SettingsState { get }
    var isLoading: Bool { get }
    var errorMessage: String? { get }
    func onViewAppeared()
    func onSignOutTapped()
    func onNotificationsToggled(_ enabled: Bool)
    func onAnalyticsOptOutToggled(_ optOut: Bool)
    func dismissError()
}

@MainActor
final class SettingsPresenter: BasePresenter, SettingsPresenting {

    @Published private(set) var settings: SettingsEntity.SettingsState = .defaultState
    @Published private(set) var errorMessage: String? = nil

    private let interactor: any SettingsInteracting
    private let router: any SettingsRouting

    init(interactor: any SettingsInteracting, router: any SettingsRouting) {
        self.interactor = interactor
        self.router = router
        self.settings = .defaultState
        self.errorMessage = nil
        super.init()
    }

    func onViewAppeared() {
        Task { [weak self] in
            do {
                let loaded = try await self?.interactor.loadSettings() ?? .defaultState
                await MainActor.run { [weak self] in
                    self?.settings = loaded
                }
            } catch {
                await MainActor.run { [weak self] in
                    self?.errorMessage = "Unable to load settings."
                }
            }
        }
    }

    func onSignOutTapped() {
        setLoading(true)
        Task { [weak self] in
            defer { Task { @MainActor [weak self] in self?.setLoading(false) } }
            do {
                try await self?.interactor.signOut()
                // SessionManager publishes end-of-session; AppCoordinator handles root navigation reset
            } catch {
                await MainActor.run { [weak self] in
                    self?.errorMessage = "Sign out failed. Please try again."
                }
            }
        }
    }

    func onNotificationsToggled(_ enabled: Bool) {
        Task { [weak self] in
            do {
                try await self?.interactor.updateNotifications(enabled: enabled)
            } catch {
                await MainActor.run { [weak self] in
                    self?.errorMessage = "Could not update notification settings."
                }
            }
        }
    }

    func onAnalyticsOptOutToggled(_ optOut: Bool) {
        Task { [weak self] in
            do {
                try await self?.interactor.updateAnalyticsOptOut(optOut: optOut)
            } catch {
                await MainActor.run { [weak self] in
                    self?.errorMessage = "Could not update analytics preferences."
                }
            }
        }
    }

    override func dismissError() {
        errorMessage = nil
    }
}
