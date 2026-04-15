//
//  SidebarPresenter.swift
//  Muses3
//

import Foundation
import Combine


@MainActor
final class SidebarPresenter: ObservableObject {

    // Weak to avoid a retain cycle: shell owns sidebar presenter, sidebar references shell.
    weak var shellPresenter: MainTabShellPresenter?

    private let sessionManager: any SessionManaging

    /// Drives the logout confirmation prompt in the shell overlay.
    @Published var showLogoutConfirmation: Bool = false

    init(sessionManager: any SessionManaging) {
        self.sessionManager = sessionManager
    }

    func didTapItem(_ item: SidebarMenuItem) {
        shellPresenter?.navigate(to: item)
    }

    /// Closes the sidebar and raises the logout confirmation prompt.
    func didTapLogout() {
        shellPresenter?.closeSidebar()
        showLogoutConfirmation = true
    }

    /// Clears the local session and persisted token, returning the user to the
    /// landing screen. Works entirely offline — no network call is made.
    func confirmLogout() {
        showLogoutConfirmation = false
        sessionManager.endSession(clearPersistedToken: true)
    }

    func cancelLogout() {
        showLogoutConfirmation = false
    }
}
