//
//  SidebarPresenter.swift
//  Muses3
//

import Foundation
import Combine


@MainActor
final class SidebarPresenter: BasePresenter {

    // Weak to avoid a retain cycle: shell owns sidebar presenter, sidebar references shell.
    weak var shellPresenter: MainTabShellPresenter?

    private let sessionManager: any SessionManaging
    private let apiClient: any APIClient

    /// Drives the logout confirmation prompt in the shell overlay.
    @Published var showLogoutConfirmation: Bool = false

    init(sessionManager: any SessionManaging, apiClient: any APIClient) {
        self.sessionManager = sessionManager
        self.apiClient = apiClient
        super.init()
    }

    func didTapItem(_ item: SidebarMenuItem) {
        shellPresenter?.navigate(to: item)
    }

    /// Closes the sidebar and raises the logout confirmation prompt.
    func didTapLogout() {
        shellPresenter?.closeSidebar()
        showLogoutConfirmation = true
    }

    /// Ends the local session immediately, then fires the server-side
    /// revocation in the background.
    ///
    /// Sequence:
    /// 1. Capture the current bearer token before the Keychain is wiped.
    /// 2. Dismiss the confirmation prompt.
    /// 3. End the local session (clears Keychain + in-memory state → user
    ///    sees the landing screen immediately, no network wait).
    /// 4. Attempt POST /auth/logout with the captured token.
    ///    - Online:  revocation succeeds, server marks session + refresh
    ///               families as revoked.
    ///    - Offline: token is written to the pending-revocation Keychain slot
    ///               so PendingLogoutService can retry on next launch.
    func confirmLogout() {
        // Capture the token BEFORE endSession() wipes the Keychain.
        let capturedToken = sessionManager.tokenStore.read()

        showLogoutConfirmation = false
        sessionManager.endSession(clearPersistedToken: true)

        guard let token = capturedToken, token.isEmpty == false else {
            return // Nothing to revoke — session had no persisted token.
        }

        // Fire-and-forget: the user is already on the landing screen.
        // Failure queues the token for replay on next launch.
        Task {
            do {
                try await apiClient.logout(bearerToken: token)
            } catch {
                // Network unavailable or transient failure — queue for replay.
                sessionManager.tokenStore.savePendingRevocationToken(token)
            }
        }
    }

    func cancelLogout() {
        showLogoutConfirmation = false
    }
}
