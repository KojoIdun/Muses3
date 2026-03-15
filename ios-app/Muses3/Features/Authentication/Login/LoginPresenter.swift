//
//  LoginPresenter.swift
//  Muses3
//
//  Created by Kojo  on 3/2/26.
//
//  VIPER Presenter for Login.
//  Owns view state + maps errors into UX messages.
//

import Foundation // Needed for basic types and string building.
import SwiftUI // Needed for ObservableObject and SwiftUI integrations.
import Combine // Used by ObservableObject publishing and future cancellation.

protocol LoginPresenting: ObservableObject { // ObservableObject is required so SwiftUI observes @Published state.
    var username: String { get set } // Bound to username input field.
    var password: String { get set } // Bound to password input field.
    var isLoading: Bool { get } // Controls loading UI.
    var usernameErrorText: String? { get } // Field-level username errors.
    var passwordErrorText: String? { get } // Field-level password errors.
    var bannerErrorText: String? { get } // General error banner (server/network).
    func onTapLogin() // Action invoked by the Login button.
}

@MainActor // All published UI updates must occur on main actor.
final class LoginPresenter: LoginPresenting { // Concrete presenter for VIPER.

    // MARK: - Dependencies

    private let interactor: LoginInteracting // Interactor performs validation + API + session start.
    private let router: Routing

    // MARK: - Published UI State

    @Published var username: String // Two-way binding.
    @Published var password: String // Two-way binding.
    @Published private(set) var isLoading: Bool // Controlled by presenter only.
    @Published private(set) var usernameErrorText: String? // Controlled by presenter only.
    @Published private(set) var passwordErrorText: String? // Controlled by presenter only.
    @Published private(set) var bannerErrorText: String? // Controlled by presenter only.

    // MARK: - Init

    init(interactor: LoginInteracting, router: Routing) { // DI initializer.
        self.interactor = interactor // Store interactor so we can execute login use-case.
        self.router = router
        self.username = "" // Empty initial username.
        self.password = "" // Empty initial password.
        self.isLoading = false // Not loading initially.
        self.usernameErrorText = nil // No username error initially.
        self.passwordErrorText = nil // No password error initially.
        self.bannerErrorText = nil // No banner error initially.
    }

    // MARK: - Actions


    // MARK: - Live Input Boundary

    func updateUsernameInput(_ rawValue: String) { // Called on each username edit so invalid edits can be rejected without mutating field state.
        if bannerErrorText != nil { bannerErrorText = nil } // Clear stale banner-level errors while user is actively editing a field without triggering redundant publishes.

        let stableLocale = Locale(identifier: "en_US_POSIX") // Stable locale avoids language-specific casing behavior drift.
        let normalizedCandidate = rawValue.lowercased(with: stableLocale) // Keep login username normalization deterministic with submit-time rules.

        guard normalizedCandidate.count <= AuthInputPolicy.Username.maximumLength else { // Reject oversized typed/pasted usernames rather than truncating silently.
            usernameErrorText = "Username must be at most \(AuthInputPolicy.Username.maximumLength) characters."
            return // Keep previous valid value unchanged so the field does not accept out-of-policy edits.
        }

        guard isAllowedUsernameInput(normalizedCandidate) else { // Reject disallowed characters without mutating the field value.
            usernameErrorText = "Only lowercase letters, numbers, underscores, and periods are allowed."
            return // Keep previous valid value unchanged so invalid characters never enter the field state.
        }

        if username != normalizedCandidate { username = normalizedCandidate } // Publish only when value really changed to reduce avoidable view invalidations.
        if usernameErrorText != nil { usernameErrorText = nil } // Clear stale username error after an accepted edit while avoiding redundant publishes.
    }

    func updatePasswordInput(_ rawValue: String) { // Called on each password edit so oversized typed/pasted values are rejected without truncation.
        if bannerErrorText != nil { bannerErrorText = nil } // Clear stale banner-level errors while user is actively editing a field without triggering redundant publishes.

        guard rawValue.count <= AuthInputPolicy.Password.maximumLength else { // Reject oversized typed/pasted passwords rather than truncating silently.
            passwordErrorText = "Password must be at most \(AuthInputPolicy.Password.maximumLength) characters."
            return // Keep previous valid value unchanged so the field does not accept out-of-policy edits.
        }

        if password != rawValue { password = rawValue } // Publish only when value really changed to reduce avoidable view invalidations.
        if passwordErrorText != nil { passwordErrorText = nil } // Clear stale password error after an accepted edit while avoiding redundant publishes.
    }

    func handleRejectedUsernameInput(maximumLength: Int, reason: LoginUsernameInputField.RejectionReason) { // Called by UIKit-backed field when a keystroke/paste is blocked before mutation.
        if bannerErrorText != nil { bannerErrorText = nil } // Keep banner clean because this is a field-level boundary event while avoiding redundant publishes.

        switch reason {
        case .invalidCharacter:
            usernameErrorText = "Only lowercase letters, numbers, underscores, and periods are allowed."
        case .maximumLengthExceeded:
            usernameErrorText = "Username must be at most \(maximumLength) characters."
        }
    }

    func handleAcceptedUsernameInput() { // Called by UIKit-backed field after a valid edit is accepted.
        if usernameErrorText != nil { usernameErrorText = nil } // Clear stale username boundary errors once the user makes a valid edit.
        if bannerErrorText != nil { bannerErrorText = nil } // Clear stale banner errors while the user is actively correcting input.
    }

    func handleRejectedPasswordInput(maximumLength: Int, reason: LoginPasswordInputField.RejectionReason) { // Called by UIKit-backed secure field when a keystroke/paste is blocked before mutation.
        if bannerErrorText != nil { bannerErrorText = nil } // Keep banner clean because this is a field-level boundary event while avoiding redundant publishes.

        switch reason {
        case .maximumLengthExceeded:
            passwordErrorText = "Password must be at most \(maximumLength) characters."
        }
    }

    func handleAcceptedPasswordInput() { // Called by UIKit-backed secure field after a valid edit is accepted.
        if passwordErrorText != nil { passwordErrorText = nil } // Clear stale password boundary errors once the user makes a valid edit.
        if bannerErrorText != nil { bannerErrorText = nil } // Clear stale banner errors while the user is actively correcting input.
    }

    private func isAllowedUsernameInput(_ value: String) -> Bool { // Mirrors login username character policy for live field-boundary rejection.
        for scalar in value.unicodeScalars { // Scalar-level checks ensure hidden/control Unicode is blocked consistently.
            if scalar.properties.isJoinControl { return false } // Disallow join controls because they create invisible identifier variants.
            if CharacterSet.controlCharacters.contains(scalar) { return false } // Disallow control characters to keep input deterministic.
            if CharacterSet.whitespacesAndNewlines.contains(scalar) { return false } // Disallow whitespace anywhere in username.

            let v = scalar.value
            let isLowerAZ = (v >= 97 && v <= 122)
            let isDigit = (v >= 48 && v <= 57)
            let isUnderscore = (v == 95)
            let isPeriod = (v == 46)

            if !(isLowerAZ || isDigit || isUnderscore || isPeriod) { return false }
        }
        return true
    }

    func onTapLogin() { // Called by view on login tap.

        clearErrors() // Clear previous errors for clean attempt UX.
        isLoading = true // Disable UI and show progress.

        let currentUsername = username // Snapshot to avoid reading a changing value mid-request.
        let currentPassword = password // Snapshot to avoid reading a changing value mid-request.

        Task { // Run async interactor work without blocking main thread.
            defer { // Ensure loading stops even if errors occur.
                Task { @MainActor in // Explicitly ensure UI mutation on main.
                    self.isLoading = false // Stop loading after completion.
                }
            }

            do {
                let response = try await interactor.login(
                    rawUsername: currentUsername,
                    rawPassword: currentPassword
                )
                /// If server requires verification, route to verification screen.
                if response.verificationRequired {

                    guard let userID = UserID(response.userId) else {
                        throw LoginError.invalidServerResponse
                    }

                    await MainActor.run {

                        // Multiple verification methods available
                        if let methods = response.availableVerificationTypes, methods.count > 1 {

                            router.push(
                                .verificationMethodSelection(
                                    userID: userID,
                                    methods: methods
                                )
                            )

                            return
                        }

                        // Single verification method
                        if response.verificationType == "phone" {

                            router.push(
                                .phoneVerification(userID: userID)
                            )

                        } else {

                            router.push(
                                .emailVerification(userID: userID)
                            )
                        }
                    }

                    return
                }

                // On success, we DO NOT navigate here.
                // SessionManager updates should cause AppRoot routing to flip automatically.

            } catch {
                Task { @MainActor in // Ensure UI updates occur on main actor.
                    self.apply(error: error) // Convert internal errors to user-facing text.
                }
            }
        }
    }
    
    func onTapSignup() {
        router.push(.signupBirthday)
    }

    // MARK: - Error Mapping

    private func clearErrors() { // Centralized reset of error state.
        usernameErrorText = nil // Clear username field error.
        passwordErrorText = nil // Clear password field error.
        bannerErrorText = nil // Clear banner error.
    }

    private func apply(error: Error) { // Map different error types into field-level or banner errors.

        if let failures = error as? LoginEntity.ValidationFailures { // Multi-error wrapper from LoginEntity.validate.
            apply(validationFailures: failures) // Map each error to the correct field.
            return // Stop after mapping validation failures.
        }

        if let validationError = error as? LoginEntity.ValidationError { // Single validation error.
            apply(singleValidationError: validationError) // Map to username/password error text.
            return // Stop after mapping single validation error.
        }

        if let apiError = error as? APIClientError { // Typed errors from VaporAPIClient.
            switch apiError {
            case .invalidInput(let reason):
                bannerErrorText = reason // Show immediate input error.
            case .transport:
                bannerErrorText = "Network error. Check your connection and try again." // Friendly network messaging.
            case .server(_, let reason):
                bannerErrorText = reason // This is where "Wrong Password" will show.
            case .unauthorized:
                    bannerErrorText = "Your session expired. Please login again." // Covers expired or missing auth tokens.
            case .decoding:
                bannerErrorText = "App/server mismatch. Please update and try again." // Contract mismatch hint.
            }
            return // Stop after handling API client errors.
        }

        if let loginError = error as? LoginError { // Interactor mapping errors.
            switch loginError {
            case .invalidServerResponse:
                bannerErrorText = "Something went wrong. Please try again." // Safe generic message.
            }
            return // Stop after handling known interactor errors.
        }

        bannerErrorText = "Unable to login right now. Please try again." // Fallback for unknown errors.
    }

    private func apply(validationFailures: LoginEntity.ValidationFailures) { // Map multiple validation errors.
        for issue in validationFailures.errors { // Iterate each validation issue.
            apply(singleValidationError: issue) // Reuse single-error mapping.
        }
        if usernameErrorText == nil && passwordErrorText == nil { // Defensive fallback.
            bannerErrorText = "Please check your input and try again." // Generic validation message.
        }
    }

    private func apply(singleValidationError: LoginEntity.ValidationError) { // Map a single validation issue.
        switch singleValidationError {
        case .emptyUsername:
            usernameErrorText = "Username is required."
        case .usernameTooShort(let min):
            usernameErrorText = "Username must be at least \(min) characters."
        case .usernameTooLong(let max):
            usernameErrorText = "Username must be at most \(max) characters."
        case .invalidUsernameCharacters:
            usernameErrorText = "Only lowercase letters, numbers, underscores, and periods are allowed."
        case .emptyPassword:
            passwordErrorText = "Password is required."
        case .passwordTooShort(let min):
            passwordErrorText = "Password must be at least \(min) characters."
        case .passwordTooLong(let max):
            passwordErrorText = "Password must be at most \(max) characters."
        }
    }
}
