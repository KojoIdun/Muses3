//
//  AppCoordinator.swift
//  Muses3
//
//  Created by Kojo  on 3/1/26.
//
//
//  AppCoordinator.swift // Bridges session state to navigation decisions (root routing).
//  Muses3               // Central “flow brain” for login vs home.
//                        //

// MARK: - Imports

import Foundation // Keeps module consistent; also used for base types if expanded later.
import Combine   // Required for AnyCancellable storage + Combine subscription to sessionPublisher.

// MARK: - Coordinator

@MainActor // Guarantees routing changes happen on the main thread to match SwiftUI navigation updates.
public final class AppCoordinator { // Final prevents subclass overrides that could cause inconsistent routing.
    
    // MARK: - Dependencies
    
    private let sessionManager: any SessionManaging // Existential typed with `any` to satisfy modern Swift requirements.
    private let router: any Routing                 // Existential typed with `any` so we can swap implementations in tests.
    
    // MARK: - Combine Storage
    
    private var cancellables = Set<AnyCancellable>() // Retains subscriptions; without this, Combine cancels immediately.
    
    // MARK: - Init
    
    public init( // Coordinator is constructed once and begins observation immediately.
        sessionManager: any SessionManaging, // Injected session source of truth.
        router: any Routing                  // Injected navigation stack manipulator.
    ) {
        self.sessionManager = sessionManager // Stores dependency so observation can read future session changes.
        self.router = router                 // Stores dependency so we can setRoot when auth state changes.
        observeSession()                     // Starts the single subscription that drives root navigation.
    }
    
    // MARK: - Observation
    
    private func observeSession() { // Single place where auth state transitions become route transitions.
        
        sessionManager.sessionPublisher // Uses the protocol requirement that fixes your compiler error.
            .receive(on: DispatchQueue.main) // Ensures sink executes on main even if upstream changes threads later.
            .sink { [weak self] (session: AuthSession?) in // Explicit type fixes inference issues and keeps intent clear.
                
                guard let self else { return } // Prevents crashes if coordinator deallocates while publisher still emits.
                
                if let session = session, !session.isExpired { // Valid non-expired session means authenticated flow.
                    self.router.setRoot(.home(userID: session.userID)) // Sets root deterministically to home for this user.
                } else { // Nil or expired session means logged-out flow.
                    self.router.setRoot(.login) // Sets root deterministically to login (no partial stacks).
                }
            }
            .store(in: &cancellables) // Retains the subscription for the lifetime of the coordinator.
    }
}
