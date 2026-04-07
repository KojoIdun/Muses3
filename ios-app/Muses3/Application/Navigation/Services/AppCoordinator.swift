//
//  AppCoordinator.swift
//  Muses3
//
//  Created by Kojo  on 3/1/26.
//
//  Bridges runtime session state to root navigation decisions.
//
//  Architectural role:
//  - Observe the application session boundary.
//  - Convert authenticated vs unauthenticated state into root routes.
//  - Keep navigation deterministic and free from feature-level auth guesses.
//

import Foundation // Kept for consistency and future coordinator expansion.
import Combine // Needed for AnyCancellable and reactive observation of session state.

@MainActor // Navigation mutations must happen on the main actor because SwiftUI state updates are UI-bound.
public final class AppCoordinator { // Final prevents subclassing that could introduce conflicting root-routing behavior.
    
    // MARK: - Dependencies
    
    /// Source of truth for runtime authentication state.
    ///
    /// We depend on the protocol so:
    /// - the coordinator stays testable,
    /// - session implementation details stay isolated,
    /// - clean architecture boundaries remain intact.
    private let sessionManager: any SessionManaging
    
    /// Root navigation manipulator.
    ///
    /// The coordinator does not own navigation storage directly.
    /// It tells the routing layer what the root should be.
    private let router: any Routing
    private let telemetry: InfrastructureTelemetry
    
    
    // MARK: - Combine Storage
    
    /// Retains reactive subscriptions for the lifetime of the coordinator.
    ///
    /// Without this storage, Combine subscriptions would deallocate immediately
    /// and root navigation would stop responding to auth changes.
    private var cancellables = Set<AnyCancellable>()
    
    
    // MARK: - Init
    
    /// Creates the coordinator and immediately binds auth state to root navigation.
    ///
    /// - Parameters:
    ///   - sessionManager: Session lifecycle source of truth.
    ///   - router: Root routing dependency.
    public init(
        sessionManager: any SessionManaging,
        router: any Routing,
        telemetry: InfrastructureTelemetry
    ) {
        self.sessionManager = sessionManager // Store injected session boundary because all root auth decisions depend on it.
        self.router = router // Store injected router because root transitions must be delegated instead of hardcoded.
        self.telemetry = telemetry
        
        routeFromCurrentSession() // Apply an immediate root decision so app launch starts from the current auth snapshot.
        observeSession() // Then observe future session changes so navigation stays synchronized over time.
    }
    
    
    // MARK: - Observation
    
    /// Observes runtime session changes and translates them into root route changes.
    ///
    /// This is intentionally the only subscription point so the auth-to-routing
    /// relationship remains centralized and easy to reason about.
    private func observeSession() {
        sessionManager.sessionPublisher // Observe the protocol-level auth publisher so the coordinator stays decoupled from concrete implementation details.
            .receive(on: DispatchQueue.main) // Force delivery on main in case upstream threading changes later.
            .sink { [weak self] (_: AuthSession?) in // We do not trust raw emitted values directly; we re-evaluate through the session contract.
                guard let self else { return } // Prevent retain cycles and avoid work after coordinator deallocation.
                self.routeFromCurrentSession() // Centralize all root decision-making in one method so init and updates behave identically.
            }
            .store(in: &cancellables) // Retain the subscription so observation remains active for coordinator lifetime.
    }
    
    
    // MARK: - Routing
    
    /// Routes the app from the current trusted session snapshot.
    ///
    /// Important:
    /// - The coordinator should not duplicate session-validity rules.
    /// - Session expiration handling belongs to the session layer.
    /// - The coordinator only consumes the already-derived truth.
    private func routeFromCurrentSession() {
        sessionManager.clearExpiredSessionIfNeeded() // Ensure expired runtime auth is purged before making any navigation decision.
        
        guard sessionManager.isAuthenticated, let session = sessionManager.currentSession else { // Unauthenticated or expired state must always collapse to the login root.
            router.setRoot(.landing) // Deterministically reset to the logged-out root to avoid stale authenticated stacks.
            Task { await telemetry.track(ObservabilityCatalog.Navigation.screenShown, type: .screenView, featureArea: .platformCore, metadata: ["screen": "landing"], outcome: "shown") }
            return
        }
        
        router.setRoot(.home(userID: session.userID)) // Authenticated runtime state maps to the home root for the signed-in user.
        Task { await telemetry.track(ObservabilityCatalog.Navigation.screenShown, type: .screenView, featureArea: .platformCore, metadata: ["screen": "home", "user_id": session.userID.stringValue], outcome: "shown") }
    }
}
