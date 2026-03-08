//
//  AppRootView.swift
//  Muses3

//  Created by Kojo  on 3/1/26.
//
//
//  This file defines the root SwiftUI view for the application.
//
//  Responsibilities:
//  - Own AppRootState for lifetime of the app
//  - Bind NavigationStack to router path
//  - Switch over AppRoute enum
//  - Render correct feature root view
//  - Inject global services into environment
//
//  This view contains ZERO business logic.
//  It only reflects state.
//
//  Architecture Flow:
//
//  AppRootView
//      ↓ observes
//  AppRootState
//      ↓ owns
//  SessionManager + AppRouter
//      ↓ bridged by
//  AppCoordinator
//      ↓ mutates
//  Router.path
//      ↓ drives
//  NavigationStack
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
/// This view does not construct dependencies.
/// Those are injected from App entry point or DependencyContainer.
public struct AppRootView: View {
    
    // MARK: - Root State
    
    /// The global root state of the app.
    ///
    /// Owns session, router, coordinator.
    @StateObject
    private var rootState: AppRootState
    
    @ObservedObject
    private var router: AppRouter
    
    // MARK: - Initializer
    
    /// Explicit initializer required because
    /// @StateObject must be initialized manually.
    ///
    /// We inject the already-constructed AppRootState
    /// to preserve dependency injection boundaries.
    public init(rootState: AppRootState) {
        _rootState = StateObject(wrappedValue: rootState)
        self.router = rootState.router
    }
    
    // MARK: - Body
    
    public var body: some View {
        
        /// NavigationStack driven entirely by router path.
        ///
        /// The router is the single source of navigation truth.
        ///
        /// Views never call NavigationLink directly.
        /// They request routing via protocol.
        NavigationStack(path: bindingPath) {
            
            /// Root destination rendering.
            ///
            /// The coordinator ensures:
            /// - If no session → root = .login
            /// - If session → root = .home(userID)
            ///
            /// So here we just render what router says.
            rootDestinationView()
            
            /// Navigation destination for pushed routes.
            ///
            /// Whenever router.push() appends a route,
            /// this switch determines what view appears.
                .navigationDestination(for: AppRoute.self) { route in
                    destinationView(for: route)
                    
                }
        }
        
        /// Inject global services into environment.
        ///
        /// Features must depend on protocols,
        /// not concrete implementations.
        ///
        /// This keeps architecture clean.
        //.environment(\.sessionManager, rootState.sessionManager)
        //.environment(\.appRouter, rootState.router)
        
    }
    
    // MARK: - Path Binding
    
    /// Converts existential router into binding for NavigationStack.
    ///
    /// Required because:
    /// - Router protocol exposes path
    /// - SwiftUI requires Binding<[AppRoute]>
    ///
    /// We safely downcast because current implementation
    /// is AppRouter (ObservableObject).
    ///
    /// If router implementation changes,
    /// this binding must be updated accordingly.
    private var bindingPath: Binding<[AppRoute]> {
        Binding(
            get: {
                router.path
            },
            set: { newValue in
                router.path = newValue
            }
        )
    }
    
    // MARK: - Root Rendering
    
    /// Determines what the base root view should be.
    ///
    /// We assume router.path.first is the root route.
    ///
    /// If empty (edge case), default to login.
    ///
    /// This protects against corrupted navigation state.
    @ViewBuilder
    private func rootDestinationView() -> some View {
        destinationView(for: router.root)
    }
    
    // MARK: - Route Switch
    
    /// Maps AppRoute to actual feature root views.
    ///
    /// IMPORTANT:
    /// We are still in vertical login slice.
    /// Only login and home placeholder exist.
    ///
    /// Do not expand horizontally yet.\
    /// 
    @ViewBuilder
    private func destinationView(for route: AppRoute) -> some View {
        
        switch route {
            
        case .login:
            
            // Construct full Login VIPER module.
            // Dependencies are injected explicitly.
            LoginAssembly.build(
                sessionManager: rootState.sessionManager,
                apiClient: VaporAPIClient(
                    tokenStore: rootState.tokenStore
                ),
                router: router
            )
            
        case .home(let userID):
            
            // Minimal vertical-slice home placeholder.
            VStack {
                Text("Home Screen")
                Text("User: \(userID.stringValue)")
            }
            
        case .profile(let userID):
            
            Text("Profile Placeholder for \(userID.stringValue)")
            
        case .feed(let userID):
            
            Text("Feed Placeholder for \(userID.stringValue)")
            
        case .emailVerification(let userID):
            
            EmailVerificationAssembly.build(
                userID: userID,
                sessionManager: rootState.sessionManager,
                tokenStore: rootState.tokenStore
            )
        
            
        case .phoneVerification(let userID):

            PhoneVerificationAssembly.build(
                userID: userID,
                sessionManager: rootState.sessionManager,
                tokenStore: rootState.tokenStore
            )
            
        case .verificationMethodSelection(let userID, let methods):

            VerificationMethodSelectionAssembly.build(
                userID: userID,
                methods: methods,
                router:  router,
                sessionManager: rootState.sessionManager,
                tokenStore: rootState.tokenStore
            )
        }
    }
}
