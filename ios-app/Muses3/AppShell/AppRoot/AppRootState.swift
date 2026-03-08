//
//  AppRootState.swift
//  Muses3
//
//  Created by Kojo  on 3/1/26.

//  This file defines the global runtime state container for the entire application.
//
//  It owns:
//  - SessionManaging implementation
//  - Routing implementation
//  - AppCoordinator
//
//  It ensures:
//  - Navigation state survives view reloads
//  - Session state survives feature transitions
//  - Coordinator is retained for app lifetime
//  - There is a single source of truth for global state
//
import Foundation
import Combine

@MainActor
public final class AppRootState: ObservableObject {

    // MARK: - Global Services
    
    /// Authentication state engine
    public let sessionManager: any SessionManaging
    
    /// Navigation router (must be concrete ObservableObject for SwiftUI)
    public let router: AppRouter
    
    // MARK: - Coordinator
    
    private let coordinator: AppCoordinator
    
    let tokenStore: AuthTokenStore
    
    
    // MARK: - Init
    
    public init(
        sessionManager: any SessionManaging,
        router: AppRouter
    ) {
        self.tokenStore = AuthTokenStore()
        self.sessionManager = sessionManager
        self.router = router
        
        self.coordinator = AppCoordinator(
            sessionManager: sessionManager,
            router: router
        )
    }
}
