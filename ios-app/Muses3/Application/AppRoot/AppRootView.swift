//
//  AppRootView.swift
//  Muses3
//
//  Created by Kojo  on 3/1/26.
//
//  This file defines the root SwiftUI view for the application.
//
//  Responsibilities:
//  - Own AppRootState for lifetime of the app
//  - Bind NavigationStack to router path
//  - Switch over AppRoute enum
//  - Render correct feature root view
//  - Inject only app-root-safe dependencies downward
//
//  This view contains ZERO business logic.
//  It only reflects state and constructs root-level feature entry points.
//

import SwiftUI

/// The single root SwiftUI entry view for the entire app.
///
/// Why @StateObject?
/// Because:
/// - AppRootState must be created once.
/// - It must survive view redraws.
/// - It owns long-lived services.
///
/// If we used @ObservedObject:
/// - It could be recreated.
/// - Coordinator would deallocate.
/// - Navigation would break silently.
///
/// This view does not construct the app's long-lived global services.
/// Those are injected from the app entry point.
public struct AppRootView: View {
    
    // MARK: - Root State
    
    /// The global root state for the app lifetime.
    ///
    /// Owns:
    /// - session manager
    /// - router
    /// - coordinator retention
    @StateObject
    private var rootState: AppRootState
    
    /// Concrete router observed directly for NavigationStack binding.
    ///
    /// We keep this as a separate observed reference because:
    /// - NavigationStack needs a binding to router path
    /// - router is already owned by AppRootState
    /// - this view must react to router path/root changes
    @ObservedObject
    private var router: AppRouter
    
    
    // MARK: - Init
    
    /// Explicit initializer is required because `@StateObject`
    /// must be initialized from an already-constructed root state.
    ///
    /// - Parameter rootState: The long-lived app root state container.
    public init(rootState: AppRootState) {
        _rootState = StateObject(wrappedValue: rootState) // Preserve one stable root-state instance for the life of the root view.
        _router = ObservedObject(wrappedValue: rootState.router) // Observe the exact shared router owned by root state.
    }
    
    
    // MARK: - Body
    
    public var body: some View {
        NavigationStack(path: bindingPath) { // Bind stack navigation entirely to router-managed path so navigation stays centralized.
            rootDestinationView() // Render the root route chosen by the coordinator/router.
                .navigationDestination(for: AppRoute.self) { route in // Map pushed routes to concrete feature entry views.
                    destinationView(for: route) // Keep all route-to-view mapping centralized in one place.
                }
        }
    }
    
    
    // MARK: - Path Binding
    
    /// Converts router path into a `Binding<[AppRoute]>`
    /// for use by `NavigationStack`.
    ///
    /// This is required because SwiftUI navigation APIs
    /// want a binding while the router owns the source of truth.
    private var bindingPath: Binding<[AppRoute]> {
        Binding(
            get: {
                router.path // Read the current pushed-route stack from the shared router.
            },
            set: { newValue in
                router.path = newValue // Write stack mutations back into the shared router so navigation stays centralized.
            }
        )
    }
    
    
    // MARK: - Root Rendering
    
    /// Determines the root view from the router's current root route.
    ///
    /// We use `router.root` as the source of truth for the base screen.
    @ViewBuilder
    private func rootDestinationView() -> some View {
        destinationView(for: router.root) // Render the current root route selected by the app coordinator/router.
    }
    
    
    // MARK: - Route Switch
    
    /// Maps `AppRoute` values to actual feature entry views.
    ///
    /// Important:
    /// - This is route rendering only.
    /// - No business logic belongs here.
    /// - Root view should only pass dependencies downward that are
    ///   already available through clean boundaries.
    @ViewBuilder
    private func destinationView(for route: AppRoute) -> some View {
        switch route {
        case .login:
            LoginAssembly.build(
                sessionManager: rootState.sessionManager, // Pass the shared session boundary so login can create app-wide authenticated state.
                apiClient: rootState.authAPIClient, // Reuse shared auth API client so route rendering does not recreate transport dependencies.
                router: router // Pass the shared router so the login module can request navigation through the central routing system.
            )
            
        case .home(let userID):
            VStack {
                Text("Home Screen") // Placeholder root destination for the currently completed authenticated slice.
                Text("User: \(userID.stringValue)") // Show the signed-in user ID for temporary debugging visibility.
            }
            
        case .profile(let userID):
            Text("Profile Placeholder for \(userID.stringValue)") // Placeholder until the profile slice is implemented vertically.
            
        case .feed(let userID):
            Text("Feed Placeholder for \(userID.stringValue)") // Placeholder until the feed slice is implemented vertically.
            
        case .emailVerification(let userID):
            EmailVerificationAssembly.build(
                userID: userID, // Pass the verification target user identity required by the feature module.
                sessionManager: rootState.sessionManager, // Pass the shared session boundary so successful verification can establish authenticated app state.
                apiClient: rootState.authAPIClient // Reuse shared auth API client so route rendering does not recreate transport dependencies.
            )
            
        case .phoneVerification(let userID):
            PhoneVerificationAssembly.build(
                userID: userID, // Pass the verification target user identity required by the feature module.
                sessionManager: rootState.sessionManager, // Pass the shared session boundary so successful verification can establish authenticated app state.
                apiClient: rootState.authAPIClient // Reuse shared auth API client so route rendering does not recreate transport dependencies.
            )
            
        case .verificationMethodSelection(let userID, let methods):
            VerificationMethodSelectionAssembly.build(
                userID: userID, // Pass the authenticated-but-unverified user identity for method-selection continuation.
                methods: methods, // Pass the available verification methods the screen must display.
                router: router, // Pass the shared router so selection can route into the chosen verification module.
                apiClient: rootState.authAPIClient // Reuse shared auth API client so route rendering does not recreate transport dependencies.
            )
        
        case .signupBirthday:
            SignupAssembly.build(
                module: rootState.signupModule
            )

        case .forgotPasswordPlaceholder:
            Text("Forgot Password placeholder view") // Temporary placeholder until backend endpoint is available.
                .font(.headline)
                .multilineTextAlignment(.center)
                .padding()
        }
        
    }
}
