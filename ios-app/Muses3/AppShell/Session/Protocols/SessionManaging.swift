//
//  SessionManaging.swift
//  Muses3
//
//  Created by Kojo  on 3/1/26.
//

import Foundation
import Combine

/// Defines the contract for session lifecycle management.
///
/// This protocol lives in the Application layer because:
/// - A session is runtime connection state.
/// - It is not a domain aggregate.
/// - It coordinates authentication state across features.
///
/// IMPORTANT:
/// We DO NOT use `@Published` here.
/// Property wrappers cannot be required in protocols.
/// Instead, we expose a Combine publisher explicitly.
///
/// This keeps the protocol existential-safe when used as `any SessionManaging`.
public protocol SessionManaging: AnyObject {
    
    // MARK: - Publisher
    
    /// A publisher that emits whenever the session changes.
    ///
    /// Required because:
    /// - AppCoordinator must react to session transitions.
    /// - UI must update automatically.
    ///
    /// We expose AnyPublisher to:
    /// - Hide implementation details.
    /// - Prevent callers from sending values.
    var sessionPublisher: AnyPublisher<AuthSession?, Never> { get }
    
    
    // MARK: - Current Snapshot
    
    /// The current session snapshot.
    ///
    /// Synchronous access for quick checks.
    var currentSession: AuthSession? { get }
    
    
    // MARK: - Derived State
    
    /// Indicates whether the user is authenticated.
    ///
    /// Must derive from currentSession != nil.
    var isAuthenticated: Bool { get }
    
    
    // MARK: - Lifecycle
    
    /// Starts a new session for a given user.
    ///
    /// Creates AuthSession internally.
    func startSession(for userID: UserID, token: String)
    
    
    /// Ends the current session.
    ///
    /// Clears memory and publishes nil.
    func endSession()
}
