//
//  SessionManaging.swift
//  Muses3
//
//  Created by Kojo  on 3/1/26.
//
//  Defines the contract for runtime session lifecycle management.
//
//  This protocol lives in the Application layer because:
//  - A session is runtime connection state, not a domain aggregate.
//  - Multiple features depend on authentication state.
//  - Coordinators and root state must react to session changes without
//    depending on a concrete session manager type.
//

import Foundation // Needed for Date because session lifecycle APIs need trusted timestamps.
import Combine // Needed because the protocol exposes a session publisher to the rest of the app.

/// Defines the contract for session lifecycle management.
///
/// IMPORTANT:
/// We do not use `@Published` in protocols because property wrappers
/// cannot be required at protocol boundaries.
///
/// Instead we expose a publisher explicitly so:
/// - AppCoordinator can observe auth transitions.
/// - AppRootState can inject the dependency safely.
/// - Features can depend on abstraction instead of concrete storage details.
public protocol SessionManaging: AnyObject {
    
    // MARK: - Dependencies
    
    /// Secure token persistence boundary used by the networking layer.
    ///
    /// This is exposed at the protocol level because:
    /// - App assemblies currently need to build API clients from the root graph.
    /// - AppRootView/App assemblies may only know the session manager through
    ///   the `SessionManaging` abstraction.
    /// - Without exposing this dependency here, callers would need unsafe
    ///   downcasts to `SessionManager`, which would weaken the architecture.
    var tokenStore: AuthTokenStore { get }
    
    
    // MARK: - Publisher
    
    /// Emits whenever the runtime authenticated session changes.
    ///
    /// This is required because:
    /// - Global navigation depends on auth state.
    /// - SwiftUI-facing app state must react automatically.
    /// - The protocol must remain implementation-agnostic.
    var sessionPublisher: AnyPublisher<AuthSession?, Never> { get }
    
    
    // MARK: - Current Snapshot
    
    /// The current in-memory authenticated session snapshot.
    ///
    /// This is synchronous because:
    /// - Coordinators often need a quick state check.
    /// - Routing decisions should not need async access for already-loaded state.
    var currentSession: AuthSession? { get }
    
    
    // MARK: - Derived State
    
    /// True only when a non-expired authenticated session exists.
    ///
    /// This must not simply mean "session is non-nil" because an expired
    /// session must not be treated as authenticated.
    var isAuthenticated: Bool { get }
    
    
    // MARK: - Lifecycle
    
    /// Starts a session using a fully constructed session snapshot.
    ///
    /// This overload exists because:
    /// - Future server responses may provide trusted issued/expiry values.
    /// - Restore flows may reconstruct a runtime session from validated data.
    /// - We want to avoid forcing every caller into a hardcoded local expiry policy.
    ///
    /// - Parameters:
    ///   - session: The fully-defined runtime session to adopt in memory.
    ///   - token: The opaque auth token that must be persisted securely.
    func startSession(_ session: AuthSession, token: String)
    
    /// Starts a session by constructing an `AuthSession` internally.
    ///
    /// This convenience overload exists for the current login flow where
    /// the client may only know the authenticated user and token.
    ///
    /// - Parameters:
    ///   - userID: Strongly typed authenticated user identity.
    ///   - token: Opaque auth token issued by the backend.
    ///   - issuedAt: Trusted issue time for the runtime session.
    ///   - expiresAt: Trusted expiration time for the runtime session.
    func startSession(
        for userID: UserID,
        token: String,
        issuedAt: Date,
        expiresAt: Date
    )
    
    func startSession(for userID: UserID, token: String)
    
    /// Ends the current session.
    ///
    /// - Parameter clearPersistedToken:
    ///   When true, the persisted token is removed from secure storage.
    ///   This supports both:
    ///   - full logout flows
    ///   - future scenarios where only in-memory state should be dropped
    ///     before a refresh/revalidation step
    func endSession(clearPersistedToken: Bool)

    /// Forces sign-out when private authenticated pipeline cannot recover from auth failure.
    ///
    /// This is used by centralized networking auth-recovery flow (401/403 handling).
    func forceSignOutAfterAuthFailure(reason: String)
    
    /// Clears the session if it has already expired.
    ///
    /// This keeps auth state honest when the app returns to foreground or
    /// when a caller wants to re-validate local runtime state.
    func clearExpiredSessionIfNeeded()
}

public extension SessionManaging {
    func forceSignOutAfterAuthFailure(reason: String) {
        endSession(clearPersistedToken: true)
    }
}
