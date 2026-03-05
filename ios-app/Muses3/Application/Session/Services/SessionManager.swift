//
//  SessionManager.swift
//  Muses3
//
//  Created by Kojo  on 3/1/26.
//
//  Concrete in-memory implementation of SessionManaging.
//  Application-layer runtime state holder (not Domain).
//

import Foundation // Needed for Date, Calendar, and time calculations used for expiration.
import Combine   // Needed for @Published and eraseToAnyPublisher for sessionPublisher exposure.

@MainActor // Ensures all session state changes happen on the main thread for SwiftUI + coordinator safety.
public final class SessionManager: SessionManaging { // Final prevents subclassing that could break invariants.
    
    // MARK: - Stored State
    
    /// The current auth session.
    ///
    /// `public private(set)` is critical:
    /// - public: Combine publishing is stable and observable across module/protocol boundaries.
    /// - private(set): Only SessionManager can mutate session (single-writer rule).
    @Published // Publishes changes so Combine subscribers (like AppCoordinator) get updates automatically.
    public private(set) var session: AuthSession? // Readable externally, writable only inside this type.
    
    // MARK: - Init
    
    public init(initialSession: AuthSession? = nil) { // Allows bootstrapping later (e.g., restore from keychain) without changing API.
        self.session = initialSession // Sets initial state and ensures future changes are published consistently.
    }
    
    // MARK: - Publisher Exposure
    
    public var sessionPublisher: AnyPublisher<AuthSession?, Never> { // Matches the protocol name used by AppCoordinator.
        $session.eraseToAnyPublisher() // Erases to AnyPublisher to hide @Published implementation and keep protocol stable.
    }
    
    // MARK: - Snapshot
    
    public var currentSession: AuthSession? { // Matches the protocol so callers can read the latest snapshot.
        session // Returns the backing value without exposing mutation.
    }
    
    // MARK: - Derived
    
    public var isAuthenticated: Bool { // Centralizes the “logged in?” check to avoid duplicated logic.
        session != nil // True whenever a non-nil session exists (expiration handled by coordinator/router rules).
    }
    
    // MARK: - Lifecycle
    
    public func startSession(for userID: UserID) { // Called by Auth/Login pipeline after successful auth.
        
        let now = Date() // Captures the issuance timestamp once to avoid drift across fields.
        
        let expiresAt = Calendar.current.date( // Uses Calendar so we can easily adjust expiration policy later.
            byAdding: .hour,                   // Adds hours as a simple placeholder policy for Phase 2.
            value: 24,                         // 24 hours is a safe default placeholder; can become server-driven later.
            to: now                            // Applies from the issuance moment.
        ) ?? now // Fallback guarantees a non-optional Date so we never crash if Calendar fails.
        
        let newSession = AuthSession( // Creates an immutable session snapshot value.
            sessionID: SessionID(),   // Generates a new strongly-typed session identifier.
            userID: userID,           // Associates the logged-in user identity for routing and feature gating.
            issuedAt: now,            // Stores issuance time for audit and refresh logic later.
            expiresAt: expiresAt      // Stores expiration time so coordinator can route to login when expired.
        )
        
        session = newSession // Assigning triggers @Published which triggers sessionPublisher emissions.
    }
    
    public func endSession() { // Called on logout or forced invalidation.
        session = nil // Setting nil triggers publisher emission so AppCoordinator routes back to .login deterministically.
    }
}
