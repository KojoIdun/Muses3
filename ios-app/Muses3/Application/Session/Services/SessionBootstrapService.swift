import Foundation
import Combine

@MainActor
final class SessionBootstrapService {
    private struct PersistedSessionSnapshot: Codable {
        let sessionID: UUID
        let userID: UUID
        let issuedAt: Date
        let expiresAt: Date
    }

    private let sessionManager: any SessionManaging
    private let tokenStore: AuthTokenStore
    private let tokenRefreshService: TokenRefreshService
    private let telemetry: InfrastructureTelemetry
    private let userDefaults: UserDefaults
    private let snapshotKey = "com.muses.auth.session_snapshot"
    private var cancellables = Set<AnyCancellable>()

    init(
        sessionManager: any SessionManaging,
        tokenStore: AuthTokenStore,
        tokenRefreshService: TokenRefreshService,
        telemetry: InfrastructureTelemetry,
        userDefaults: UserDefaults = .standard
    ) {
        self.sessionManager = sessionManager
        self.tokenStore = tokenStore
        self.tokenRefreshService = tokenRefreshService
        self.telemetry = telemetry
        self.userDefaults = userDefaults
        observeSessionSnapshots()
    }

    func bootstrapSessionState() async {
        let persistedToken = tokenStore.read()?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let persistedToken, persistedToken.isEmpty == false else {
            clearPersistedSnapshot()
            sessionManager.endSession(clearPersistedToken: true)
            await telemetry.trackSession(.forcedSignout, severity: .notice, metadata: ["source": "bootstrap", "reason": "missing_token"], outcome: "cleared")
            return
        }

        if sessionManager.isAuthenticated {
            sessionManager.clearExpiredSessionIfNeeded()
            if sessionManager.isAuthenticated == false {
                clearPersistedSnapshot()
                tokenStore.clearAll()
                await telemetry.trackSession(.forcedSignout, severity: .warning, metadata: ["source": "bootstrap", "reason": "expired_runtime_session"], outcome: "cleared")
            }
            return
        }

        guard let snapshot = readPersistedSnapshot() else {
            // Snapshot missing (backup restore, schema change, first upgrade) but a refresh token
            // may still be valid in the keychain. Attempt silent refresh before wiping everything.
            // Refresh must happen before clearAll() because clearAll() removes the refresh token.
            let refreshed = await tokenRefreshService.attemptRefresh()
            if !refreshed {
                clearPersistedSnapshot()
                tokenStore.clearAll()
                await telemetry.trackSession(.forcedSignout, severity: .warning, metadata: ["source": "bootstrap", "reason": "missing_snapshot_no_refresh"], outcome: "cleared")
            }
            return
        }

        let restoredSession = AuthSession(
            sessionID: SessionID(snapshot.sessionID),
            userID: UserID(snapshot.userID),
            issuedAt: snapshot.issuedAt,
            expiresAt: snapshot.expiresAt
        )
        guard restoredSession.isExpired == false else {
            // Session snapshot is expired — try silent token refresh before forcing re-login.
            // Refresh must happen before clearAll() because clearAll() removes the refresh token.
            let refreshed = await tokenRefreshService.attemptRefresh(fallbackUserID: restoredSession.userID)
            if !refreshed {
                clearPersistedSnapshot()
                tokenStore.clearAll()
                await telemetry.trackSession(.forcedSignout, severity: .warning, metadata: ["source": "bootstrap", "reason": "expired_snapshot"], outcome: "cleared")
            }
            return
        }

        sessionManager.startSession(restoredSession, token: persistedToken)
        await telemetry.trackSession(
            .restored,
            correlation: CorrelationContext(sessionId: restoredSession.sessionID.stringValue, userId: restoredSession.userID.stringValue),
            metadata: ["source": "bootstrap"],
            outcome: "restored"
        )
    }

    private func observeSessionSnapshots() {
        sessionManager.sessionPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] session in
                guard let self else { return }
                if let session {
                    self.persistSnapshot(session)
                } else {
                    self.clearPersistedSnapshot()
                }
            }
            .store(in: &cancellables)
    }

    private func persistSnapshot(_ session: AuthSession) {
        guard let sessionUUID = UUID(uuidString: session.sessionID.stringValue) else { return }
        let snapshot = PersistedSessionSnapshot(
            sessionID: sessionUUID,
            userID: session.userID.rawUUID,
            issuedAt: session.issuedAt,
            expiresAt: session.expiresAt
        )
        guard let encoded = try? JSONEncoder().encode(snapshot) else { return }
        userDefaults.set(encoded, forKey: snapshotKey)
    }

    private func readPersistedSnapshot() -> PersistedSessionSnapshot? {
        guard let data = userDefaults.data(forKey: snapshotKey) else { return nil }
        return try? JSONDecoder().decode(PersistedSessionSnapshot.self, from: data)
    }

    private func clearPersistedSnapshot() {
        userDefaults.removeObject(forKey: snapshotKey)
    }
}
