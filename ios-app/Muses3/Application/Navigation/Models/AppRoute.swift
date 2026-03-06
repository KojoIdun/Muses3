//
//  AppRoute.swift
//  Muses3
//
//  Created by Kojo  on 3/1/26.
//

import Foundation

/// Represents every top-level navigation destination in the application.
///
/// This enum lives in the Application layer because it controls
/// application flow, not domain business logic.
///
/// It must remain technology-agnostic (no SwiftUI imports here).
/// The router and root view interpret this enum.
public enum AppRoute: Hashable, Sendable {
    
    /// The unauthenticated login screen.
    ///
    /// This is the root route when there is no session.
    case login
    
    /// The authenticated home screen.
    ///
    /// Requires a UserID because navigation must never occur
    /// without required context.
    ///
    /// Strong typing prevents invalid transitions.
    case home(userID: UserID)
    
    
    // Feeding the profile the user ID will help us determine
    // whether to load the personal or public profile versions
    case profile(userID: UserID)
    
    
    // Feed user ID to the feed for effective tracking maybe?
    case feed(userID: UserID)
    
    
    case emailVerification(identifier: String)
    
}
