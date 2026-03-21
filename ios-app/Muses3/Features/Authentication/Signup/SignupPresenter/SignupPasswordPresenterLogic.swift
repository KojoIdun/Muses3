//
//  SignupPasswordPresenterLogic.swift
//  Muses3
//
//  Created by Kojo  on 3/10/26.
//  Password-step presenter logic for the shared signup presenter.
//
//  This file exists so:
//  - SignupPresenter.swift can stop growing as one giant multi-step file,
//  - password behavior stays grouped by step,
//  - public API surface remains unchanged for all current callers.
//
//  Important:
//  - this file does not introduce a new presenter type,
//  - this file extends the existing SignupPresenter type,
//  - existing referencers should keep calling the same method names.
//

import Foundation // Needed for CharacterSet, Locale, and string normalization used by password-step logic.

extension SignupPresenter { // Extend the existing concrete presenter so public call sites do not need to change.

    // MARK: - Password Input

    func updatePasswordInput(_ rawValue: String) { // Called on every password-field change so local validation and indicator state stay live while typing.

        passwordInput = rawValue // Preserve exactly what the user typed so password entry remains faithful and predictable.
        errorMessage = nil // Clear any stale screen-level submission error because the user is actively correcting input.

        let sanitizedPassword = rawValue.trimmingCharacters(in: .whitespacesAndNewlines) // Trim accidental outer whitespace only for validation so copied values behave consistently with server policy.

        guard sanitizedPassword.isEmpty == false else { // Empty password should return the field to a neutral state rather than showing a noisy message immediately.
            passwordStatus = .idle // Neutral empty-state avoids showing an error before the user has meaningfully entered a password.
            updateConfirmPasswordStatus() // Confirm-password validity depends on the current password, so recalculate it whenever the password changes.
            return // Stop because deeper validation requires a non-empty value.
        }

        if let validationMessage = validatePasswordLocally(sanitizedPassword) { // Run local password validation so the user gets immediate feedback without a network round trip.
            passwordStatus = .invalid(message: validationMessage) // Publish invalid state so the view can show a red indicator and requirements message.
            updateConfirmPasswordStatus() // Confirm-password validity depends on the current password, so recalculate it whenever the password changes.
            return // Stop because invalid password should not become valid until all rules pass.
        }

        passwordStatus = .valid // Password now satisfies all current client-side rules, so the view can show a green acceptance indicator.
        updateConfirmPasswordStatus() // Confirm-password validity depends on the current password, so recalculate it whenever the password changes.
    }

    func updateConfirmPasswordInput(_ rawValue: String) { // Called on every confirm-password field change so mismatch feedback stays live while typing.

        confirmPasswordInput = rawValue // Preserve exactly what the user typed so confirm-password entry remains faithful and predictable.
        errorMessage = nil // Clear any stale screen-level submission error because the user is actively correcting input.
        updateConfirmPasswordStatus() // Recompute confirm-password state immediately so the view reflects current match status live.
    }

    // MARK: - Password Submission

    func submitSignupPassword() async { // Called by the password screen when the user taps continue.

        errorMessage = nil // Clear stale screen-level errors before new validation or networking work begins.
        trackSignupCTA("continue", screen: "password", draftID: flow.draftId, extra: ["operation": "signup_password"])

        guard let draftId = flow.draftId else { // Password submission is draft-bound, so the flow cannot proceed without an authoritative draft id.
            errorMessage = "Signup draft is missing. Please restart signup." // User-safe fallback keeps the UI deterministic instead of crashing on corrupt state.
            trackSignupUserVisibleError("draft_missing", screen: "password", extra: ["operation": "signup_password"])
            return // Stop because backend submission cannot succeed without a draft id.
        }

        let sanitizedPassword = passwordInput.trimmingCharacters(in: .whitespacesAndNewlines) // Trim accidental outer whitespace so submit-time behavior matches local validation and server policy.
        let sanitizedConfirm = confirmPasswordInput.trimmingCharacters(in: .whitespacesAndNewlines) // Trim accidental outer whitespace so submit-time match logic stays deterministic.

        if let validationMessage = validatePasswordLocally(sanitizedPassword) { // Re-check password locally at submit time so direct submit calls cannot bypass field-state logic.
            passwordStatus = .invalid(message: validationMessage) // Publish invalid state so the view remains synchronized with submit-time validation.
            trackSignupValidationFailure("password", reason: "local_validation_failed", screen: "password", draftID: draftId, extra: ["operation": "signup_password"])
            return // Stop because invalid password must not hit the network.
        }

        guard sanitizedConfirm == sanitizedPassword else { // Confirm field must exactly match before any request is sent.
            confirmPasswordStatus = .invalid(message: "Passwords do not match") // Publish mismatch state so the view remains synchronized with submit-time validation.
            trackSignupValidationFailure("confirm_password", reason: "mismatch", screen: "password", draftID: draftId, extra: ["operation": "signup_password"])
            return // Stop because mismatched passwords must not hit the network.
        }

        isLoading = true // Enter loading state so duplicate submissions are blocked while the request is in flight.
        defer { isLoading = false } // Always leave loading state when the request completes, whether it succeeds or fails.

        do { // Wrap network call in do/catch so typed and generic failures can become user-safe presenter state.

            let response = try await interactor.submitSignupPassword(
                draftId: draftId, // Preserve the authoritative draft identity created earlier in the signup flow.
                password: sanitizedPassword // Submit the sanitized password exactly once through the interactor boundary.
            )

            if response.nextStep == "display_name" { // Current backend contract says successful password submission advances the flow to display-name.
                flow.step = .displayName // Move the shared flow forward to the display-name screen because password is now complete.
                telemetry.presenterStateTransitionChanged(flow: "signup", screen: "password", from: "submitting", to: "displayName", metadata: signupPresenterMetadata(screen: "password", draftID: draftId, extra: ["operation": "signup_password", "next_step": response.nextStep]))
            } else { // Defensive fallback handles any unexpected but non-failing next-step response shape.
                errorMessage = "Unexpected signup step returned by server." // Loud but user-safe fallback helps catch contract drift without crashing.
                trackSignupUserVisibleError("unexpected_next_step", screen: "password", draftID: draftId, extra: ["operation": "signup_password", "next_step": response.nextStep])
            }

        } catch let clientError as APIClientError { // Typed client errors already reflect known input, server, decoding, or transport categories.

            switch clientError { // Map typed client errors into a user-safe screen-level message.
            case .invalidInput(let reason):
                errorMessage = reason // Preserve boundary-validation reason because it is already user-safe.
                trackSignupValidationFailure("password", reason: "invalid_input", screen: "password", draftID: draftId, extra: ["operation": "signup_password"])
            case .server(_, let reason):
                errorMessage = reason // Preserve backend reason because the auth service already returns user-safe password-policy text.
                trackSignupUserVisibleError("server_error", screen: "password", draftID: draftId, extra: ["operation": "signup_password"])
            case .transport(let reason):
                errorMessage = reason // Preserve transport reason so offline or timeout problems are visible to the user.
                trackSignupUserVisibleError("transport_error", screen: "password", draftID: draftId, extra: ["operation": "signup_password"])
            case .decoding(let reason):
                errorMessage = reason // Preserve decode failure reason because it helps detect contract drift during development.
                trackSignupUserVisibleError("decoding_error", screen: "password", draftID: draftId, extra: ["operation": "signup_password"])
            case .unauthorized(let reason):
                errorMessage = reason // Preserve unauthorized reason because signup draft expiry or invalidation should still be user-visible.
                trackSignupUserVisibleError("unauthorized", screen: "password", draftID: draftId, extra: ["operation": "signup_password"])
            }

        } catch { // Generic fallback prevents unknown errors from escaping the presenter into the UI layer.
            errorMessage = "Unable to save password right now. Please try again." // User-safe fallback keeps unexpected failures deterministic.
            trackSignupUserVisibleError("signup_password_failed", screen: "password", draftID: draftId, extra: ["operation": "signup_password"])
        }
    }

    // MARK: - Password Boundary Messaging

    func handleRejectedPasswordInput(
        reason: SignupSecureInputField.SecureFieldRejection, // Boundary event tells the presenter whether the field rejected a bad character or a max-length overflow.
        maximumLength: Int // Maximum length is injected from the view policy so the message always matches the active field cap.
    ) { // Called when UIKit blocks invalid password input before it appears in the field.

        guard passwordInput.isEmpty == false else { // Empty field should not keep showing a blocked-input message.
            passwordBoundaryMessage = nil // Clear message immediately when no entered value remains.
            return // Stop because empty input should look neutral.
        }

        switch reason { // Map the boundary event into the correct user-facing transient message.
        case .invalidCharacter:
            passwordBoundaryMessage = "Only letters, numbers, and approved special characters are allowed." // Character-policy rejection should explain exactly which class of input is accepted.
        case .maximumLengthExceeded:
            passwordBoundaryMessage = "Password must be \(maximumLength) characters or fewer." // Length-policy rejection should explain that the user has reached the active hard cap.
        }
    }

    func handleRejectedConfirmPasswordInput(
        reason: SignupSecureInputField.SecureFieldRejection, // Boundary event tells the presenter whether the field rejected a bad character or a max-length overflow.
        maximumLength: Int // Maximum length is injected from the view policy so the message always matches the active field cap.
    ) { // Called when UIKit blocks invalid confirm-password input before it appears in the field.

        guard confirmPasswordInput.isEmpty == false else { // Empty field should not keep showing a blocked-input message.
            confirmPasswordBoundaryMessage = nil // Clear message immediately when no entered value remains.
            return // Stop because empty input should look neutral.
        }

        switch reason { // Map the boundary event into the correct user-facing transient message.
        case .invalidCharacter:
            confirmPasswordBoundaryMessage = "Only letters, numbers, and approved special characters are allowed." // Character-policy rejection should explain exactly which class of input is accepted.
        case .maximumLengthExceeded:
            confirmPasswordBoundaryMessage = "Password must be \(maximumLength) characters or fewer." // Length-policy rejection should explain that the user has reached the active hard cap.
        }
    }

    func clearPasswordInputBoundaryMessageIfNeeded() { // Called after accepted password edits so stale blocked-input messaging disappears as soon as the field becomes valid or empty.
        if passwordInput.isEmpty { // Empty field should never show a blocked-input message.
            passwordBoundaryMessage = nil // Clear immediately for neutral empty-state behavior.
            return // Stop because there is nothing entered anymore.
        }

        if validatePasswordLocally(passwordInput.trimmingCharacters(in: .whitespacesAndNewlines)) == nil { // Fully valid password should not keep showing an old blocked-input warning.
            passwordBoundaryMessage = nil // Clear because the current input is now valid.
        }
    }

    func clearConfirmPasswordInputBoundaryMessageIfNeeded() { // Called after accepted confirm-password edits so stale blocked-input messaging disappears as soon as the field becomes valid or empty.
        if confirmPasswordInput.isEmpty { // Empty field should never show a blocked-input message.
            confirmPasswordBoundaryMessage = nil // Clear immediately for neutral empty-state behavior.
            return // Stop because there is nothing entered anymore.
        }

        let trimmedConfirm = confirmPasswordInput.trimmingCharacters(in: .whitespacesAndNewlines) // Trim comparison value so empty or valid checks match the rest of presenter behavior.
        let trimmedPassword = passwordInput.trimmingCharacters(in: .whitespacesAndNewlines) // Trim source password so equality check matches current presenter policy.

        if trimmedConfirm == trimmedPassword, case .valid = passwordStatus { // Matching a valid password means the field is now in a good state.
            confirmPasswordBoundaryMessage = nil // Clear because the current input is now valid.
        }
    }

    // MARK: - Password Status Helpers

    func updateConfirmPasswordStatus() { // Centralized helper keeps confirm-password rendering deterministic whenever either related field changes.

        let trimmedConfirm = confirmPasswordInput.trimmingCharacters(in: .whitespacesAndNewlines) // Trim accidental outer whitespace only for validation so copied values behave consistently.
        let trimmedPassword = passwordInput.trimmingCharacters(in: .whitespacesAndNewlines) // Trim accidental outer whitespace only for validation so comparison matches submit-time behavior.

        guard trimmedConfirm.isEmpty == false else { // Empty confirm field should remain neutral instead of showing a mismatch too early.
            confirmPasswordStatus = .idle // Neutral empty-state avoids noisy mismatch messaging before the user types into the confirm field.
            return // Stop because equality checks require an entered confirm value.
        }

        guard case .valid = passwordStatus else { // Confirm-password cannot be valid if the original password itself is still invalid.
            confirmPasswordStatus = .invalid(message: "Passwords do not match") // Keep the second field red until the first field is fully acceptable.
            return // Stop because a valid match state is impossible while the primary password is invalid.
        }

        guard trimmedConfirm == trimmedPassword else { // Confirm field must exactly match the current password after the same boundary trimming rules.
            confirmPasswordStatus = .invalid(message: "Passwords do not match") // Publish mismatch state so the view can show a red indicator and inline message.
            return // Stop because equality is required before the flow may continue.
        }

        confirmPasswordStatus = .valid // Confirm field now exactly matches the valid password, so the view can show a green acceptance indicator.
    }

    func validatePasswordLocally(_ password: String) -> String? { // Centralized local password validation keeps presenter and view behavior consistent.

        guard password.count >= SignupInputPolicy.minimumPasswordLength else { // Minimum length should fail locally so the user sees feedback immediately.
            return "Password must contain at least 8 characters, one uppercase letter, one lowercase letter, one number, and one symbol." // Requirements-style message matches the desired password-screen UX.
        }

        guard password.count <= SignupInputPolicy.maximumPasswordLength else { // Maximum length should fail locally so oversized values do not proceed to submit and stay aligned with the active password-field cap.
            return "Password is too long." // Separate long-password message keeps overflow cases clearer.
        }

        guard password.unicodeScalars.contains(where: { CharacterSet.uppercaseLetters.contains($0) }) else { // At least one uppercase letter is required by the current product rule.
            return "Password must contain at least 8 characters, one uppercase letter, one lowercase letter, one number, and one symbol." // Reuse one stable requirements string for all composition failures.
        }

        guard password.unicodeScalars.contains(where: { CharacterSet.lowercaseLetters.contains($0) }) else { // At least one lowercase letter is required by the current product rule.
            return "Password must contain at least 8 characters, one uppercase letter, one lowercase letter, one number, and one symbol." // Reuse one stable requirements string for all composition failures.
        }

        guard password.unicodeScalars.contains(where: { CharacterSet.decimalDigits.contains($0) }) else { // At least one digit is required by the current product rule.
            return "Password must contain at least 8 characters, one uppercase letter, one lowercase letter, one number, and one symbol." // Reuse one stable requirements string for all composition failures.
        }

        guard password.unicodeScalars.contains(where: { CharacterSet.symbols.contains($0) || CharacterSet.punctuationCharacters.contains($0) }) else { // At least one symbol or punctuation character is required by the current product rule.
            return "Password must contain at least 8 characters, one uppercase letter, one lowercase letter, one number, and one symbol." // Reuse one stable requirements string for all composition failures.
        }

        return nil // Nil means the password satisfies all current local rules and can be shown as accepted.
    }
}
