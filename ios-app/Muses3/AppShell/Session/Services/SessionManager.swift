//
//  SessionManager.swift
//  Muses3
//
//  Concrete in-memory implementation of SessionManaging.
//

import Foundation
import Combine

@MainActor
public final class SessionManager: SessionManaging {

    // MARK: - Dependencies

    /// Responsible for securely persisting the auth token.
    /// This should use Keychain internally.
    private let tokenStore: AuthTokenStore

    // MARK: - Stored State

    @Published
    public private(set) var session: AuthSession?

    // MARK: - Init

    init(
        tokenStore: AuthTokenStore, // Inject token storage dependency.
        initialSession: AuthSession? = nil
    ) {
        self.tokenStore = tokenStore
        self.session = initialSession
    }

    // MARK: - Publisher Exposure

    public var sessionPublisher: AnyPublisher<AuthSession?, Never> {
        $session.eraseToAnyPublisher()
    }

    // MARK: - Snapshot

    public var currentSession: AuthSession? {
        session
    }

    // MARK: - Derived

    public var isAuthenticated: Bool {
        session != nil
    }

    // MARK: - Lifecycle

    public func startSession(for userID: UserID, token: String) {

        // Persist token first so networking can immediately use it.
        tokenStore.save(token)

        let now = Date()

        let expiresAt = Calendar.current.date(
            byAdding: .hour,
            value: 24,
            to: now
        ) ?? now

        let newSession = AuthSession(
            sessionID: SessionID(),
            userID: userID,
            issuedAt: now,
            expiresAt: expiresAt
        )

        session = newSession
    }

    public func endSession() {

        // Remove stored auth token
        tokenStore.clear()

        session = nil
    }
}

