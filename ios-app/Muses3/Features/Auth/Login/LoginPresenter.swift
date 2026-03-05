//
//  LoginPresenter.swift
//  Muses3
//
//  Created by Kojo  on 3/2/26.z
//  VIPER Presenter for Login.
//  Responsibilities:
//  - Own view state (username/password text, loading state, error messages)
//  - Call Interactor for the login use-case
//  - Convert domain/use-case errors into view-friendly strings
//
// Needed for basic Swift types and localized strings
import Foundation
// Needed for ObservableObject and @MainActor to keep UI  updates safe.
import SwiftUI
import Combine
// MARK: - LoginPresenting

/// Presenter contract used by the View.
/// We keep this protocol small so the View only depends on what it needs.
protocol LoginPresenting: ObservableObject { // ObservableObject is required so SwiftUI can observe published state changes.

    // MARK: - User Input

    var username: String { get set } // Two-way bound to the username text field in the View.
    var password: String { get set } // Two-way bound to the password secure field in the View.

    // MARK: - UI State

    var isLoading: Bool { get } // Controls disabling fields/buttons and showing progress.
    var usernameErrorText: String? { get } // Optional field-level error message for username.
    var passwordErrorText: String? { get } // Optional field-level error message for password.
    var bannerErrorText: String? { get } // Optional general error message for non-field failures.

    // MARK: - Actions

    func onTapLogin() // Called by the View when the Login button is tapped.
}

/// Concrete Login presenter.
/// Lives on the main actor because it mutates @Published UI state.
@MainActor // Ensures all state mutations happen on the main thread for UI correctness.
final class LoginPresenter: LoginPresenting { // Final locks behavior and improves performance for SwiftUI observation.

    // MARK: - Dependencies

    private let interactor: LoginInteracting // The use-case executor that performs login and starts session.

    // MARK: - Published UI State

    @Published var username: String // Published so the View updates as the user types.
    @Published var password: String // Published so the View updates as the user types.

    @Published private(set) var isLoading: Bool // Published so the View can show loading UI and disable inputs.
    @Published private(set) var usernameErrorText: String? // Published so the View can show a username validation error.
    @Published private(set) var passwordErrorText: String? // Published so the View can show a password validation error.
    @Published private(set) var bannerErrorText: String? // Published so the View can show general errors (network/server).

    // MARK: - Init

    init(interactor: LoginInteracting) { // DI initializer so Assembly can provide a real or mock interactor.
        self.interactor = interactor // Store the interactor used to perform the login operation.
        self.username = "" // Start empty; View displays blank fields initially.
        self.password = "" // Start empty; View displays blank fields initially.
        self.isLoading = false // Not loading at startup because user hasn’t initiated a request.
        self.usernameErrorText = nil // No error shown at startup.
        self.passwordErrorText = nil // No error shown at startup.
        self.bannerErrorText = nil // No general error shown at startup.
    }

    // MARK: - Actions

    func onTapLogin() { // Called from the View when user taps “Login”.
        clearErrors() // Clear any previous errors so user sees the current attempt feedback cleanly.

        isLoading = true // Set loading immediately to disable UI and prevent double submits.

        let currentUsername = username // Snapshot current username so async tasks don’t read a moving target mid-request.
        let currentPassword = password // Snapshot current password so async tasks don’t read a moving target mid-request.

        Task { // Start async work without blocking the UI thread.
            defer { // Ensure loading always stops regardless of success/failure path.
                Task { @MainActor in // Hop back to main actor explicitly for safety.
                    self.isLoading = false // Stop loading after completion so UI re-enables.
                }
            }

            do { // Attempt the login use-case.
                try await interactor.login( // Call interactor boundary; interactor owns validation + API + session start.
                    rawUsername: currentUsername, // Pass raw user input; entity validator sanitizes/validates inside interactor.
                    rawPassword: currentPassword // Pass raw user input; entity validator sanitizes/validates inside interactor.
                )

                // Success path:
                // We do NOT navigate here.
                // The sessionManager will update, AppCoordinator will react, and routing will flip.
                // Presenter remains simple and does not own navigation.

            } catch { // Convert error into user-friendly UI state.
                Task { @MainActor in // Ensure UI updates happen on the main actor.
                    self.apply(error: error) // Map error to field/banners without exposing internal details.
                }
            }
        }
    }

    // MARK: - Error Mapping

    private func clearErrors() { // Helper to reset UI error state in one place.
        usernameErrorText = nil // Remove username error.
        passwordErrorText = nil // Remove password error.
        bannerErrorText = nil // Remove banner error.
    }

    private func apply(error: Error) { // Converts internal errors into user-facing messaging.

        // Handle “multiple validation errors” emitted by LoginEntity.validate(...)
        if let failures = error as? LoginEntity.ValidationFailures { // Detect our multi-error wrapper type.
            apply(validationFailures: failures) // Map each validation error to field messages.
            return // Stop after handling validation failures.
        }

        // Handle “single validation error” cases if they ever arise.
        if let validationError = error as? LoginEntity.ValidationError { // Detect a single validation error.
            apply(singleValidationError: validationError) // Map it to the right field.
            return // Stop after handling the single validation error.
        }

        // Handle other known errors from the interactor layer.
        if let loginError = error as? LoginError { // Detect our interactor-level mapping error.
            switch loginError { // Switch makes sure any added cases are handled explicitly.
            case .invalidServerResponse: // Backend gave us unusable data.
                bannerErrorText = "Something went wrong. Please try again." // Avoid leaking backend specifics to the user.
            }
            return // Stop after handling known interactor error.
        }

        // Fallback for unknown errors.
        bannerErrorText = "Unable to login right now. Please try again." // Generic safe message.
    }

    private func apply(validationFailures: LoginEntity.ValidationFailures) { // Maps multi-error list into field-level messages.

        // We may receive multiple errors; we want to prefer the “most helpful” message per field.
        for issue in validationFailures.errors { // Iterate in order; early checks usually appear first.
            apply(singleValidationError: issue) // Reuse mapping logic for each one.
        }

        // If both fields have errors, banner is unnecessary; keep UI focused.
        // If no field-specific messages were set (should be unlikely), use a banner as a safety net.
        if usernameErrorText == nil && passwordErrorText == nil { // Defensive check in case a new error type is added later.
            bannerErrorText = "Please check your input and try again." // Generic validation banner.
        }
    }

    private func apply(singleValidationError: LoginEntity.ValidationError) { // Maps one validation error into a specific UI message.

        switch singleValidationError { // Switch ensures every error becomes a message.
        case .emptyUsername: // Username field was blank.
            usernameErrorText = "Username is required." // Clear, actionable copy.
        case .usernameTooShort(let min): // Username too short.
            usernameErrorText = "Username must be at least \(min) characters." // Include numeric requirement.
        case .usernameTooLong(let max): // Username too long.
            usernameErrorText = "Username must be at most \(max) characters." // Include numeric requirement.
        case .invalidUsernameCharacters: // Username contained forbidden characters.
            usernameErrorText = "Only lowercase letters, numbers, underscores, and periods are allowed." // Matches policy in LoginEntity.
        case .emptyPassword: // Password field blank.
            passwordErrorText = "Password is required." // Clear, actionable copy.
        case .passwordTooShort(let min): // Password too short.
            passwordErrorText = "Password must be at least \(min) characters." // Include numeric requirement.
        case .passwordTooLong(let max): // Password too long.
            passwordErrorText = "Password must be at most \(max) characters." // Include numeric requirement.
        }
    }
}
