//
//  PendingLogoutService.swift
//  Muses3
//
//  Drains any bearer token that could not be revoked server-side because
//  the device was offline at the time the user explicitly logged out.
//
//  Lifecycle:
//  - On every app launch, AppLifecycleManager calls drainIfNeeded().
//  - If a pending revocation token exists in the Keychain, a single
//    POST /auth/logout attempt is made with that token.
//  - On success (or 401 — already expired), the slot is cleared.
//  - On any other network failure the slot is left intact and will be
//    retried on the next launch.
//
//  Security note:
//  - The pending token is stored in Keychain (not UserDefaults) to
//    prevent extraction via device backups.
//  - We do NOT retry indefinitely within a single launch; one attempt
//    per launch is enough to keep the server in sync without burning
//    battery on repeated retries.
//

import Foundation

@MainActor
final class PendingLogoutService {

    private let tokenStore: AuthTokenStore
    private let apiClient: any APIClient

    init(tokenStore: AuthTokenStore, apiClient: any APIClient) {
        self.tokenStore = tokenStore
        self.apiClient = apiClient
    }

    /// Attempts to deliver any queued server-side revocation.
    ///
    /// Safe to call at every app launch — exits immediately when there is
    /// nothing to drain.
    func drainIfNeeded() async {
        guard let pendingToken = tokenStore.readPendingRevocationToken(),
              pendingToken.isEmpty == false else {
            return // No pending revocation — nothing to do.
        }

        do {
            try await apiClient.logout(bearerToken: pendingToken)
            // Revocation delivered (or server already considers token
            // invalid) — clear the queued entry.
            tokenStore.clearPendingRevocationToken()
        } catch {
            // Network still unavailable — leave the token in place and
            // retry on the next launch.
        }
    }
}
