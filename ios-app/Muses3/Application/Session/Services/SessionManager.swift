//
//  SessionManager.swift
//  Muses3
//
//  Concrete in-memory implementation of SessionManaging.
//
//  This object owns runtime authenticated session state.
//  It is responsible for:
//  - holding the current AuthSession in memory
//  - persisting the opaque auth token securely
//  - publishing session changes for navigation/state coordination
//  - refusing to report expired sessions as authenticated
//

import Foundation // Needed for Date and Calendar because session lifecycle depends on timestamps.
import Combine // Needed because session changes are published to coordinators and app state.

@MainActor // Session changes drive UI/navigation, so this manager must mutate state on the main actor.
public final class SessionManager: SessionManaging {
    
    // MARK: - Dependencies
    
    /// Responsible for securely persisting the auth token.
    ///
    /// This remains isolated from session logic so Keychain behavior stays
    /// in Infrastructure rather than leaking into the rest of the app.
    public let tokenStore: AuthTokenStore
    private let telemetry: InfrastructureTelemetry
    
    
    // MARK: - Stored State
    
    /// The in-memory authenticated runtime session snapshot.
    ///
    /// This is published so:
    /// - AppCoordinator can react to auth transitions.
    /// - Root navigation can stay in sync with runtime auth state.
    @Published
    public private(set) var session: AuthSession?
    
    
    // MARK: - Init
    
    /// Creates a session manager with injected secure token storage.
    ///
    /// - Parameters:
    ///   - tokenStore: Secure token persistence dependency.
    ///   - initialSession: Optional initial session for previews/tests.
    public init(
        tokenStore: AuthTokenStore,
        initialSession: AuthSession? = nil,
        telemetry: InfrastructureTelemetry
    ) {
        self.tokenStore = tokenStore // Store the secure token dependency because session start/end depends on it.
        self.session = initialSession // Seed initial runtime state so previews/tests can start from a known session.
        self.telemetry = telemetry
        if initialSession != nil {
            Task {
                await telemetry.trackSession(
                    .restored,
                    correlation: CorrelationContext(
                        sessionId: initialSession?.sessionID.stringValue,
                        userId: initialSession?.userID.stringValue
                    ),
                    metadata: ["source": "initial_session"],
                    outcome: "restored"
                )
            }
        }
    }
    
    
    // MARK: - Publisher Exposure
    
    /// Erases the publisher type so callers depend only on the protocol contract.
    public var sessionPublisher: AnyPublisher<AuthSession?, Never> {
        $session.eraseToAnyPublisher() // Hide implementation details while still exposing reactive session changes.
    }
    
    
    // MARK: - Snapshot
    
    /// Returns the current in-memory runtime session snapshot.
    public var currentSession: AuthSession? {
        session // Direct synchronous access is appropriate for already-loaded runtime state.
    }
    
    
    // MARK: - Derived
    
    /// True only when a non-expired runtime session exists.
    ///
    /// This keeps the contract honest because expired sessions must not
    /// be treated as authenticated.
    public var isAuthenticated: Bool {
        guard let session else { return false } // No session means no authenticated runtime state exists.
        return session.isExpired == false // Expired sessions must not count as authenticated.
    }
    
    
    // MARK: - Lifecycle
    
    /// Starts a session from a fully-defined runtime snapshot.
    ///
    /// This is the most trusted entry point because the caller can provide
    /// the exact issued/expiry values that should govern runtime auth state.
    public func startSession(_ session: AuthSession, token: String) {
        
        let sanitizedToken = token.trimmingCharacters(in: .whitespacesAndNewlines) // Trim outer whitespace so copied tokens do not persist malformed boundary values.
        
        guard sanitizedToken.isEmpty == false else { // Refuse to create runtime auth state from an empty token because downstream authenticated requests depend on this being valid.
            return // Silently refuse invalid session start so callers do not publish broken authenticated state.
        }
        
        guard session.isExpired == false else { // Never adopt an already-expired session because that would instantly put navigation into an inconsistent state.
            tokenStore.clear() // Defensive cleanup ensures no stale token remains persisted if an invalid session was attempted.
            self.session = nil // Clear in-memory session so auth state remains truthful.
            Task {
                await telemetry.trackSession(
                    .refreshFailed,
                    severity: .warning,
                    correlation: CorrelationContext(
                        sessionId: session.sessionID.stringValue,
                        userId: session.userID.stringValue
                    ),
                    metadata: ["reason": "expired_session"],
                    outcome: "failure")
            }
            return
        }
        
        Task {
            await telemetry.trackSession(
                .refreshStarted,
                correlation: CorrelationContext(
                    sessionId: session.sessionID.stringValue,
                    userId: session.userID.stringValue
                ),
                metadata: ["user_id": session.userID.stringValue],
                outcome: "started"
            )
        }
        tokenStore.save(sanitizedToken) // Persist token first so networking can immediately attach Authorization on subsequent requests.
        self.session = session // Publish the fully-defined runtime session once secure persistence succeeded.
        Task {
            await telemetry.trackSession(
                .refreshSucceeded,
                correlation: CorrelationContext(
                    sessionId: session.sessionID.stringValue,
                    userId: session.userID.stringValue
                ),
                metadata: ["user_id": session.userID.stringValue],
                outcome: "success"
            )
        }
    }
    
    /// Starts a session by constructing a runtime snapshot internally.
    ///
    /// This is the convenience overload used when the caller has a user ID,
    /// token, and trusted timestamps but not a pre-built AuthSession object.
    public func startSession(
        for userID: UserID,
        token: String,
        issuedAt: Date,
        expiresAt: Date
    ) {
        let constructedSession = AuthSession(
            sessionID: SessionID(), // Generate a fresh runtime session identifier because the client needs an application-level session snapshot.
            userID: userID, // Preserve the authenticated user identity for app routing and feature context.
            issuedAt: issuedAt, // Use caller-provided issue time so session timing is not silently rewritten.
            expiresAt: expiresAt // Use caller-provided expiration so auth lifetime stays explicit and testable.
        )
        
        startSession(constructedSession, token: token) // Delegate to the single trusted session-adoption path so validation/persistence logic stays centralized.
    }
    
    /// Backward-compatible convenience entry point for the current login flow.
    ///
    /// This preserves your existing call sites while still routing them
    /// through the stricter lifecycle behavior.
    public func startSession(for userID: UserID, token: String) {
        
        let now = Date() // Capture current time once so issued and derived expiry stay internally consistent.
        
        let defaultExpiresAt = Calendar.current.date(
            byAdding: .hour,
            value: 24,
            to: now
        ) ?? now // Preserve the current 24-hour fallback policy until the server begins sending trusted client-facing expiry metadata.
        
        startSession(
            for: userID,
            token: token,
            issuedAt: now,
            expiresAt: defaultExpiresAt
        ) // Delegate to the timestamp-aware overload so all validation/persistence logic stays in one path.
    }
    
    /// Ends the current runtime session.
    ///
    /// This supports both:
    /// - hard logout
    /// - future in-memory-only teardown scenarios
    public func endSession(clearPersistedToken: Bool = true) {
        
        if clearPersistedToken { // Only clear secure storage when the caller explicitly wants full auth teardown.
            let endingSession = session
            tokenStore.clear() // Remove the persisted token so future authenticated requests cannot continue.
            Task {
                await telemetry.trackSession(
                    .logout,
                    correlation: CorrelationContext(
                        sessionId: endingSession?.sessionID.stringValue,
                        userId: endingSession?.userID.stringValue
                    ),
                    metadata: [
                        "clear_persisted_token": String(clearPersistedToken),
                        "user_id": endingSession?.userID.stringValue ?? "unknown"
                    ],
                    outcome: "logout"
                )
            }
        }
        
        session = nil // Clear in-memory session and publish logged-out state to the rest of the app.
    }
    
    /// Removes the session if it has expired.
    ///
    /// This method is useful when:
    /// - app lifecycle events re-activate the app
    /// - coordinators/root state want to validate runtime auth before routing
    public func clearExpiredSessionIfNeeded() {
        
        guard let session else { return } // No session means there is nothing to validate or clear.
        
        guard session.isExpired else { return } // Only perform teardown when the current runtime session is actually expired.
        
        Task {
            await telemetry.trackSession(
                .forcedSignout,
                severity: .warning,
                correlation: CorrelationContext(
                    sessionId: session.sessionID.stringValue,
                    userId: session.userID.stringValue
                ),
                metadata: [
                    "reason": "expired_session",
                    "user_id": session.userID.stringValue
                ],
                outcome: "forced_signout"
            )
        }
        endSession(clearPersistedToken: true) // Expired authenticated state must be removed from both memory and token storage.
    }

    public func forceSignOutAfterAuthFailure(reason: String) {
        let current = session
        Task {
            await telemetry.trackSession(
                .forcedSignout,
                severity: .warning,
                correlation: CorrelationContext(
                    sessionId: current?.sessionID.stringValue,
                    userId: current?.userID.stringValue
                ),
                metadata: [
                    "reason": reason,
                    "source": "private_pipeline"
                ],
                outcome: "forced_signout"
            )
        }
        endSession(clearPersistedToken: true)
    }
}
