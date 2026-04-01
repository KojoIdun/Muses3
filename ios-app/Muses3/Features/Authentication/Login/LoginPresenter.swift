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
    private let telemetry: AuthenticationFeatureTelemetry

    // MARK: - Published UI State

    @Published var username: String // Two-way binding.
    @Published var password: String // Two-way binding.
    @Published private(set) var isLoading: Bool // Controlled by presenter only.
    @Published private(set) var usernameErrorText: String? // Controlled by presenter only.
    @Published private(set) var passwordErrorText: String? // Controlled by presenter only.
    @Published private(set) var bannerErrorText: String? // Controlled by presenter only.

    // MARK: - Init

    init(interactor: LoginInteracting, router: Routing, telemetry: AuthenticationFeatureTelemetry) { // DI initializer.
        self.interactor = interactor // Store interactor so we can execute login use-case.
        self.router = router
        self.telemetry = telemetry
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

        let normalizedCandidate = normalizeLoginIdentifier(rawValue) // Keep login identifier normalization deterministic with submit-time rules while accepting uppercase typing.

        guard normalizedCandidate.count <= AuthInputPolicy.LoginIdentifier.maximumLength else { // Reject oversized typed/pasted identifiers rather than truncating silently.
            usernameErrorText = "Login identifier must be at most \(AuthInputPolicy.LoginIdentifier.maximumLength) characters."
            return // Keep previous valid value unchanged so the field does not accept out-of-policy edits.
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

    func handleRejectedUsernameInput(maximumLength: Int, reason: LoginUsernameInputField.RejectionReason) { // Called by UIKit-backed field when an oversize keystroke/paste is blocked before mutation.
        if bannerErrorText != nil { bannerErrorText = nil } // Keep banner clean because this is a field-level boundary event while avoiding redundant publishes.

        switch reason {
        case .maximumLengthExceeded:
            usernameErrorText = "Login identifier must be at most \(maximumLength) characters."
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


    private func presenterIdentifierKind(for value: String) -> AuthenticationFeatureTelemetry.LoginIdentifierKind {
        let normalized = normalizeLoginIdentifier(value)
        if normalized.contains("@") { return .email }
        if normalized.isEmpty == false && normalized.allSatisfy(\.isNumber) { return .phone }
        return .username
    }

    private func normalizeLoginIdentifier(_ rawValue: String) -> String { // Shared normalization keeps live edits and submit-time behavior deterministic.
        let stableLocale = Locale(identifier: "en_US_POSIX")
        let stripped = rawValue.unicodeScalars.filter { scalar in
            if scalar.properties.isJoinControl { return false }
            if CharacterSet.controlCharacters.contains(scalar) { return false }
            if CharacterSet.whitespacesAndNewlines.contains(scalar) { return false }
            return true
        }

        let cleaned = String(String.UnicodeScalarView(stripped)).trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.lowercased(with: stableLocale)
    }

    func onScreenEntered() {
        telemetry.presenterScreenEntered(flow: "login", screen: "login", metadata: ["identifier_kind": presenterIdentifierKind(for: username).rawValue])
    }

    func onTapLogin() { // Called by view on login tap.
        let identifierKind = presenterIdentifierKind(for: username)
        telemetry.presenterCTATapped(flow: "login", screen: "login", cta: "login", metadata: ["identifier_kind": identifierKind.rawValue])
        telemetry.presenterStateTransitionChanged(flow: "login", screen: "login", from: "idle", to: "submitting", metadata: ["identifier_kind": identifierKind.rawValue])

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

                    let normalizedVerificationType = normalizedVerificationType(from: response.verificationType)
                    let normalizedVerificationOptions = normalizedVerificationOptions(from: response.availableVerificationTypes)

                    await MainActor.run {

                        // Multiple verification methods available
                        if let methods = normalizedVerificationOptions, methods.count > 1 {

                            telemetry.presenterStateTransitionChanged(flow: "login", screen: "login", from: "submitting", to: "verification_method_selection", metadata: ["identifier_kind": identifierKind.rawValue, "verification_options": methods.joined(separator: ",")])
                            router.push(
                                .verificationMethodSelection(
                                    userID: userID,
                                    methods: methods
                                )
                            )

                            return
                        }

                        // Single verification method
                        if normalizedVerificationType == "phone" {

                            telemetry.presenterStateTransitionChanged(flow: "login", screen: "login", from: "submitting", to: "phone_verification", metadata: ["identifier_kind": identifierKind.rawValue, "verification_type": "phone"])
                            router.push(
                                 .phoneVerification(userID: userID, challenge: verificationChallenge(from: response, channel: "phone"))
                            )

                        } else if normalizedVerificationType == "email" {

                            telemetry.presenterStateTransitionChanged(flow: "login", screen: "login", from: "submitting", to: "email_verification", metadata: ["identifier_kind": identifierKind.rawValue, "verification_type": "email"])
                            router.push(
                                 .emailVerification(userID: userID, challenge: verificationChallenge(from: response, channel: "email"))
                            )
                        } else {
                            bannerErrorText = "App/server mismatch. Please update and try again." // Fail safely if the backend returns an unsupported single verification type.
                            telemetry.presenterUserVisibleErrorShown(flow: "login", screen: "login", reason: "unsupported_verification_type", metadata: ["identifier_kind": identifierKind.rawValue])
                            telemetry.presenterStateTransitionChanged(flow: "login", screen: "login", from: "submitting", to: "failed", metadata: ["identifier_kind": identifierKind.rawValue])
                        }
                    }

                    return
                }

                // On success, we DO NOT navigate here.
                // SessionManager updates should cause AppRoot routing to flip automatically.
                telemetry.presenterStateTransitionChanged(flow: "login", screen: "login", from: "submitting", to: "authenticated", metadata: ["identifier_kind": identifierKind.rawValue, "verification_required": String(response.verificationRequired)])

            } catch {
                Task { @MainActor in // Ensure UI updates occur on main actor.
                    self.apply(error: error) // Convert internal errors to user-facing text.
                }
            }
        }
    }
    
    private func verificationChallenge(from response: LoginResponseDTO, channel: String) -> VerificationChallengeState? {
        guard response.verificationExpiresAt != nil || response.verificationResendAvailableAt != nil else { return nil }

        return VerificationChallengeState(
            channel: channel,
            expiresAt: response.verificationExpiresAt,
            resendAvailableAt: response.verificationResendAvailableAt
        )
    }

    private func normalizedVerificationType(from rawValue: String?) -> String? {
        guard let rawValue else { return nil }

        let normalized = rawValue
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased(with: Locale(identifier: "en_US_POSIX"))

        guard normalized == "email" || normalized == "phone" else { return nil }
        return normalized
    }

    private func normalizedVerificationOptions(from rawValues: [String]?) -> [String]? {
        guard let rawValues else { return nil }

        let normalized = rawValues
            .map {
                $0.trimmingCharacters(in: .whitespacesAndNewlines)
                    .lowercased(with: Locale(identifier: "en_US_POSIX"))
            }
            .filter { $0 == "email" || $0 == "phone" }

        guard normalized.isEmpty == false else { return nil }
        return Array(NSOrderedSet(array: normalized)) as? [String] ?? normalized
    }

    func onTapSignup() {
        telemetry.presenterCTATapped(flow: "login", screen: "login", cta: "signup")
        router.push(.signupBirthday)
    }

    func onTapForgotPassword() { // Route to a temporary placeholder until a real forgot-password endpoint is implemented.
        telemetry.presenterCTATapped(flow: "login", screen: "login", cta: "forgot_password", metadata: ["identifier_kind": presenterIdentifierKind(for: username).rawValue])
        router.push(.forgotPasswordPlaceholder)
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


        if let appError = error as? AppError { // Networking pipeline commonly normalizes API errors into AppError before the presenter sees them.
            switch appError.code {
            case .networkUnavailable:
                bannerErrorText = "Network error. Check your connection and try again." // Keep network guidance actionable.
            case .validationFailed, .authVerificationFailed, .authSessionExpired:
                bannerErrorText = normalizedLoginFailureMessage(from: appError.message) // Ensure credential failures never surface raw backend payloads.
            default:
                bannerErrorText = normalizedFallbackMessage(from: appError.message)
            }
            telemetry.presenterUserVisibleErrorShown(flow: "login", screen: "login", reason: "app_error", metadata: ["identifier_kind": presenterIdentifierKind(for: username).rawValue, "error_code": appError.code.rawValue])
            telemetry.presenterStateTransitionChanged(flow: "login", screen: "login", from: "submitting", to: "failed", metadata: ["identifier_kind": presenterIdentifierKind(for: username).rawValue, "error_code": appError.code.rawValue])
            return
        }

        if let apiError = error as? APIClientError { // Typed errors from VaporAPIClient.
            switch apiError {
            case .invalidInput(let reason):
                bannerErrorText = normalizedLoginFailureMessage(from: reason) // Ensure login failures never leak raw backend payloads.
            case .transport:
                bannerErrorText = "Network error. Check your connection and try again." // Friendly network messaging.
            case .server(_, let reason):
                bannerErrorText = normalizedLoginFailureMessage(from: reason) // Ensure login failures never leak raw backend payloads.
            case .unauthorized(let reason):
                bannerErrorText = normalizedLoginFailureMessage(from: reason) // Ensure login failures never leak raw backend payloads.
            case .decoding:
                bannerErrorText = "App/server mismatch. Please update and try again." // Contract mismatch hint.
            }
            telemetry.presenterUserVisibleErrorShown(flow: "login", screen: "login", reason: "api_error", metadata: ["identifier_kind": presenterIdentifierKind(for: username).rawValue])
            telemetry.presenterStateTransitionChanged(flow: "login", screen: "login", from: "submitting", to: "failed", metadata: ["identifier_kind": presenterIdentifierKind(for: username).rawValue])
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

    private func normalizedLoginFailureMessage(from rawReason: String) -> String { // Guard login UX against raw backend payloads while preserving safe server-authored copy.
        let trimmedReason = rawReason.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedReason.isEmpty == false else {
            return "Unable to login right now. Please try again."
        }

        if looksLikeBackendPayload(trimmedReason) || looksLikeCredentialFailure(trimmedReason) {
            return "Invalid username or password"
        }

        return trimmedReason
    }

    private func looksLikeBackendPayload(_ reason: String) -> Bool { // Detect JSON/object payload leaks that should never be shown directly in the login banner.
        let normalized = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        guard normalized.isEmpty == false else { return false }
        return (normalized.hasPrefix("{") && normalized.hasSuffix("}"))
            || normalized.contains("\"error\"")
            || normalized.contains("\"reason\"")
            || normalized.contains("\"message\"")
    }

    private func looksLikeCredentialFailure(_ reason: String) -> Bool { // Normalize common backend auth phrasing into one deterministic message for wrong-credential attempts.
        let normalized = reason.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(with: Locale(identifier: "en_US_POSIX"))
        guard normalized.isEmpty == false else { return false }
        return normalized.contains("invalid credential")
            || normalized.contains("invalid username")
            || normalized.contains("invalid password")
            || normalized.contains("wrong password")
            || normalized.contains("incorrect password")
            || normalized.contains("unauthorized")
    }

    private func normalizedFallbackMessage(from rawReason: String) -> String { // Prevent accidental JSON/object payload leaks on non-credential error paths.
        let trimmedReason = rawReason.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedReason.isEmpty == false, looksLikeBackendPayload(trimmedReason) == false else {
            return "Unable to login right now. Please try again."
        }
        return trimmedReason
    }

    private func apply(validationFailures: LoginEntity.ValidationFailures) { // Map multiple validation errors.
        for issue in validationFailures.errors { // Iterate each validation issue.
            apply(singleValidationError: issue) // Reuse single-error mapping.
        }
        telemetry.presenterValidationFailed(flow: "login", screen: "login", field: "multiple", reason: "validation_failures", metadata: ["identifier_kind": presenterIdentifierKind(for: username).rawValue])
        telemetry.presenterStateTransitionChanged(flow: "login", screen: "login", from: "submitting", to: "validation_failed", metadata: ["identifier_kind": presenterIdentifierKind(for: username).rawValue])
        if usernameErrorText == nil && passwordErrorText == nil { // Defensive fallback.
            bannerErrorText = "Please check your input and try again." // Generic validation message.
        }
    }

    private func apply(singleValidationError: LoginEntity.ValidationError) { // Map a single validation issue.
        switch singleValidationError {
        case .emptyUsername:
            usernameErrorText = "Username, email, or phone is required."
        case .usernameTooShort(let min):
            usernameErrorText = "Login identifier must be at least \(min) characters."
        case .usernameTooLong(let max):
            usernameErrorText = "Login identifier must be at most \(max) characters."
        case .emptyPassword:
            passwordErrorText = "Password is required."
        case .passwordTooShort(let min):
            passwordErrorText = "Password must be at least \(min) characters."
        case .passwordTooLong(let max):
            passwordErrorText = "Password must be at most \(max) characters."
        }
    }
}
