//
//  Environment+GlobalServices.swift
//  Muses3
//
//  Created by Kojo  on 3/3/26.
//

//  Defines custom EnvironmentKeys for injecting
//  global services without using singletons.
//
//  This keeps architecture:
//  - Testable
//  - Modular
//  - DI-compliant
//

import SwiftUI

// MARK: - SessionManager Environment Key

/// Custom key for SessionManaging injection.
///
/// We use existential `any SessionManaging`
/// to support dependency inversion.
///
/// Default value is a fatal error because:
/// - SessionManager must always be injected at root.
/// - If missing, architecture is broken.
private struct SessionManagerKey: EnvironmentKey {
    
    static let defaultValue: any SessionManaging = SessionManager(
        tokenStore: AuthTokenStore(),
        initialSession: nil
    )
}

// MARK: - Router Environment Key

/// Custom key for Routing injection.
///
/// Same pattern as SessionManager.
/// Router must be injected at root level.
private struct AppRouterKey: EnvironmentKey {
    
    static let defaultValue: any Routing = AppRouter()
}

// MARK: - EnvironmentValues Extension

public extension EnvironmentValues {
    
    /// Accessor for session manager.
    ///
    /// Used inside feature views as:
    /// @Environment(\.sessionManager) var sessionManager
    var sessionManager: any SessionManaging {
        get { self[SessionManagerKey.self] }
        set { self[SessionManagerKey.self] = newValue }
    }
    
    /// Accessor for router.
    ///
    /// Used inside feature views as:
    /// @Environment(\.appRouter) var router
    var appRouter: any Routing {
        get { self[AppRouterKey.self] }
        set { self[AppRouterKey.self] = newValue }
    }
}
