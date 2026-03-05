//
//  LoginRouter.swift
//  Muses3
//
//  Created by Kojo  on 3/2/26.
//
//
//  VIPER Router for Login.
//  In this vertical slice, navigation is session-driven,
//  so this router is intentionally minimal.
//
//  DO NOT perform global routing here.
//  Session changes drive navigation via AppCoordinator.
//

import Foundation // Required for basic Swift types.

// MARK: - LoginRouting

/// Defines navigation actions that the Login module can trigger.
/// Currently minimal because session state drives root navigation.
protocol LoginRouting: AnyObject { // AnyObject ensures reference semantics for routing.

    /// Placeholder for future navigation (e.g., Register screen).
    func navigateToRegister()

    /// Placeholder for future navigation (e.g., Forgot Password).
    func navigateToForgotPassword()
}

/// Concrete Login router.
/// Does not directly manipulate AppRouter in this vertical slice.
final class LoginRouter: LoginRouting { // Final locks routing behavior for predictability.

    // MARK: - Init

    init() { // Empty initializer because no dependencies are required yet.
        // Intentionally empty.
        // In future slices, we may inject AppRouter or Coordinator here.
    }

    // MARK: - Routing Actions

    func navigateToRegister() { // Stub for future extension.
        // Intentionally empty in vertical login slice.
        // Future implementation will push a .register route via AppRouter.
    }

    func navigateToForgotPassword() { // Stub for future extension.
        // Intentionally empty in vertical login slice.
        // Future implementation will push a .forgotPassword route via AppRouter.
    }
}
