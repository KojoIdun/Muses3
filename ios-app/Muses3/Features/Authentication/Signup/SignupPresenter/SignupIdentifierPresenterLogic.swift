//
//  SignupIdentifierPresenterLogic.swift
//  Muses
//
//  Created by Kojo  on 3/10/26.
//  Identifier-step presenter logic for the shared signup presenter.
//
//  This file exists so:
//  - SignupPresenter.swift can stop growing as one giant multi-step file,
//  - identifier and method-selection behavior stays grouped by step,
//  - public API surface remains unchanged for all current callers.
//
//  Important:
//  - this file does not introduce a new presenter type,
//  - this file extends the existing SignupPresenter type,
//  - existing referencers should keep calling the same method names.
//

import Foundation // Needed for Date, Locale, and string normalization used by identifier-step logic.

extension SignupPresenter { // Extend the existing concrete presenter so public call sites do not need to change.

    // MARK: - Method-Step Derived UI State

    var canContinueFromMethodSelection: Bool { // Derived UI state keeps method-step enablement deterministic and testable.
        guard isLoading == false else { return false } // Block continue while any submit flow is already in flight.
        guard let method = flow.method else { return false } // Method step cannot continue when no method has been selected yet.
        return method == "email" || method == "phone" // Only backend-supported identifier channels are considered valid here.
    }

    // MARK: - Live Input Sanitization

    func updateIdentifierInput(_ rawValue: String) { // Called on every identifier field change so invalid characters are rejected immediately at the UI boundary.

        guard let method = flow.method else { // If method is unavailable, keep a safe trimmed fallback so field state remains deterministic.
            identifierInput = rawValue.trimmingCharacters(in: .whitespacesAndNewlines) // Trim accidental edge whitespace in fallback mode.
            return // Stop because method-specific formatting depends on a known method.
        }

        if method == "phone" { // Phone path must act like a hard input mask.
            let digits = extractPhoneDigits(from: rawValue) // Convert arbitrary typed or pasted input into digit-only content.
            let formatted = formatUSPhoneFromDigits(digits) // Convert the normalized digits into a dashed display string.
            identifierInput = formatted // Update the field with the masked value so letters and extra characters never persist.
            if errorMessage == "Enter a valid 10-digit phone number." { errorMessage = nil } // Clear this specific identifier error as the user continues editing toward a valid phone.
            return // Stop because phone-specific handling is complete.
        }

        if method == "email" { // Email path should keep only simple boundary normalization while the user types.
            identifierInput = String( // Keep email field state bounded so long pastes cannot exceed policy and create drift from submit-time checks.
                rawValue // Boundary input is still untrusted and should be normalized consistently.
                    .trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental edge whitespace so pasted emails behave predictably.
                    .lowercased(with: Locale(identifier: "en_US_POSIX")) // Lowercase email because backend comparisons are case-insensitive.
                    .prefix(SignupInputPolicy.maximumEmailLength) // Enforce the same practical email cap at typing boundary as submit-time validation.
            )
            if errorMessage == "Enter a valid email address." { errorMessage = nil } // Clear this specific identifier error as the user edits toward a valid email.
            return // Stop because email-specific handling is complete.
        }

        identifierInput = rawValue.trimmingCharacters(in: .whitespacesAndNewlines) // Defensive fallback preserves deterministic behavior for unsupported methods.
    }

    // MARK: - Method Selection

    func selectMethod(_ rawMethod: String) { // Called by the method screen when the user selects email or phone.

        let sanitizedMethod = sanitizeMethod(rawMethod) // Normalize the method string so only supported values enter the flow state.

        guard sanitizedMethod == "email" || sanitizedMethod == "phone" else { // Defensive guard prevents corrupt flow state from unsupported values.
            errorMessage = "Please choose email or phone." // User-safe message helps recover from invalid UI state without crashing.
            trackSignupValidationFailure("method", reason: "unsupported", screen: "method", extra: ["operation": "select_method"])
            return // Stop because unsupported values should never advance the flow.
        }

        errorMessage = nil // Clear prior errors because the new selection is valid.
        trackSignupCTA("select_\(sanitizedMethod)", screen: "method", extra: ["operation": "select_method", "method": sanitizedMethod])
        flow.method = sanitizedMethod // Persist selected method to shared flow state because later identifier and verification steps depend on it.
        identifierInput = "" // Reset the shared identifier field whenever the method changes so stale values do not cross between email and phone modes.

        if sanitizedMethod == "email" { // Switching to email should clear conflicting phone data from the draft-in-progress.
            flow.phone = nil // Clear phone because email path should not carry stale phone values into signup start.
        } else { // Switching to phone should clear conflicting email data from the draft-in-progress.
            flow.email = nil // Clear email because phone path should not carry stale email values into signup start.
        }
    }

    func continueFromMethodSelection() { // Called when the user taps continue on the method screen.
        trackSignupCTA("continue", screen: "method", extra: ["operation": "continue_from_method", "selected_method": flow.method ?? "missing"])

        guard let method = flow.method, method == "email" || method == "phone" else { // A valid method must exist before entering the identifier screen.
            errorMessage = "Please choose email or phone." // Keep the UI deterministic and user-safe.
            trackSignupValidationFailure("method", reason: "missing", screen: "method", extra: ["operation": "continue_from_method"])
            return // Do not advance without a valid selected method.
        }

        errorMessage = nil // Clear prior errors because the flow can proceed safely.
        telemetry.presenterStateTransitionChanged(flow: "signup", screen: "method", from: "method", to: "identifier", metadata: signupPresenterMetadata(screen: "method", extra: ["operation": "continue_from_method", "selected_method": method]))
        flow.next() // Move from .method to .identifier because the next screen collects the chosen identifier.
    }

    // MARK: - Identifier Submission

    func submitIdentifier() async { // Called by the identifier screen when the user submits email or phone.
        trackSignupCTA("continue", screen: "identifier", extra: ["operation": "signup_start", "selected_method": flow.method ?? "missing"])

        errorMessage = nil // Clear stale errors before beginning new validation or networking work.

        guard let birthday = flow.birthday else { // Backend signup start requires birthday, so the flow cannot proceed if that step somehow failed.
            errorMessage = "Birthday is required before continuing." // User-safe message helps recover from inconsistent flow state.
            trackSignupUserVisibleError("birthday_missing", screen: "identifier", extra: ["operation": "signup_start"])
            return // Stop because this screen depends on earlier birthday completion.
        }

        guard let method = flow.method, method == "email" || method == "phone" else { // Backend signup start also requires a valid selected method.
            errorMessage = "Please choose email or phone." // User-safe message helps recover from inconsistent flow state.
            trackSignupValidationFailure("method", reason: "missing", screen: "identifier", extra: ["operation": "signup_start"])
            return // Stop because this screen depends on valid method selection.
        }

        let sanitizedIdentifier = sanitizeIdentifier(identifierInput, for: method) // Normalize raw user input according to the selected identifier path.

        if method == "phone" { // Phone path requires a full 10-digit number before continue is allowed.
            guard sanitizedIdentifier.count == PhoneInputPolicy.maximumDigits else { // Partial numbers like 3 digits should not be submittable.
                errorMessage = "Enter a valid 10-digit phone number." // User-safe validation message guides the user toward the exact requirement.
                trackSignupValidationFailure("phone", reason: "invalid_phone", screen: "identifier", extra: ["operation": "signup_start"])
                return // Stop because the phone number is incomplete or invalid.
            }
        }

        if method == "email" { // Email path requires practical email validation before continue is allowed.
            guard isValidEmail(sanitizedIdentifier) else { // Obvious invalid emails should be blocked client-side before network submission.
                errorMessage = "Enter a valid email address." // User-safe validation message guides the user toward a plausible email shape.
                trackSignupValidationFailure("email", reason: "invalid_email", screen: "identifier", extra: ["operation": "signup_start"])
                return // Stop because the email is incomplete or malformed.
            }
        }

        guard sanitizedIdentifier.isEmpty == false else { // Empty identifier should never trigger a backend call.
            errorMessage = method == "email" ? "Email is required." : "Phone number is required." // User-safe field-specific message guides the user.
            trackSignupValidationFailure(method, reason: "required", screen: "identifier", extra: ["operation": "signup_start"])
            return // Stop because there is nothing meaningful to send to the server.
        }

        telemetry.presenterStateTransitionChanged(flow: "signup", screen: "identifier", from: "idle", to: "submitting", metadata: signupPresenterMetadata(screen: "identifier", extra: ["operation": "signup_start", "method": method]))
        setLoading(true) // Enter loading state so the view can disable controls and prevent duplicate taps.
        defer { setLoading(false) } // Ensure loading always ends even if validation, transport, or decoding fails later.

        do { // Wrap async signup-start work so typed failures can be mapped cleanly.
            let response = try await interactor.startSignup(
                birthday: birthday, // Pass previously collected birthday because backend age gating depends on it.
                method: method, // Pass selected method because backend draft creation depends on it.
                email: method == "email" ? sanitizedIdentifier : nil, // Only send email when the email path is selected so payload matches backend contract.
                phone: method == "phone" ? sanitizedIdentifier : nil // Only send phone when the phone path is selected so payload matches backend contract.
            )

            let backendVerificationMethod = sanitizeMethod(response.verificationMethod) // Normalize the backend verification method once so all downstream flow state uses one canonical value.
            guard backendVerificationMethod == "email" || backendVerificationMethod == "phone" else { // Signup verify UI only supports the two backend-documented identifier channels.
                errorMessage = "We could not continue signup. Please try again." // Fail safely instead of seeding verify UI from an unsupported backend method.
                trackSignupUserVisibleError("unsupported_verification_method", screen: "identifier", draftID: response.draftId, extra: ["operation": "signup_start", "backend_verification_method": response.verificationMethod])
                telemetry.presenterStateTransitionChanged(flow: "signup", screen: "identifier", from: "submitting", to: "failed", metadata: signupPresenterMetadata(screen: "identifier", draftID: response.draftId, extra: ["operation": "signup_start", "method": method, "backend_verification_method": response.verificationMethod]))
                return
            }

            flow.email = method == "email" ? sanitizedIdentifier : nil // Persist normalized email into shared flow state when relevant for later verification UI.
            flow.phone = method == "phone" ? sanitizedIdentifier : nil // Persist normalized phone into shared flow state when relevant for later verification UI.
            try SignupDraftCheckpoint(draftId: response.draftId, credential: response.draftToken).save()
            flow.draftId = response.draftId // Store server-authoritative draft id because every later signup endpoint is draft-bound.
            flow.draftToken = response.draftToken // Store server-issued draft token because future resume or guarded transitions may depend on it.
            flow.draftExpiresAt = response.expiresAt // Store server-authoritative draft expiry so app foreground guards can restart expired drafts deterministically.
            flow.verificationMethod = backendVerificationMethod // Store normalized server-returned verification method because verification UI should reflect backend truth.
            flow.verificationChallengeExpiresAt = response.verificationExpiresAt // Preserve server-authored OTP expiry for the initial verification challenge.
            flow.verificationResendAvailableAt = response.resendAvailableAt // Preserve server-authored resend availability so the verify screen does not guess cooldown.
            verificationCodeInput = "" // Clear any stale code state before entering the verification screen.

            startVerificationTimingCountdown() // Initial code was just sent, so begin cooldown/expiry tracking from backend challenge timing.
            moveToStep(named: response.nextStep) // Advance flow according to backend next-step metadata rather than guessing client-side.
            telemetry.presenterStateTransitionChanged(flow: "signup", screen: "identifier", from: "submitting", to: response.nextStep, metadata: signupPresenterMetadata(screen: "identifier", draftID: response.draftId, extra: ["operation": "signup_start", "method": method, "verification_method": backendVerificationMethod, "next_step": response.nextStep]))
        } catch {
            if let conflictMessage = conflictMessageForSignupIdentifierSubmit(error: error, method: method) { // Prefer identifier-specific conflict copy so known account collisions do not fall back to vague transport messages.
                errorMessage = conflictMessage // Surface the conflict inline on this screen so users can recover without guesswork.
            } else {
                errorMessage = map(error: error) // Convert typed client or interactor errors into UI-safe messaging.
            }
            trackSignupUserVisibleError("start_signup_failed", screen: "identifier", extra: ["operation": "signup_start", "method": method])
            telemetry.presenterStateTransitionChanged(flow: "signup", screen: "identifier", from: "submitting", to: "failed", metadata: signupPresenterMetadata(screen: "identifier", extra: ["operation": "signup_start", "method": method]))
        }
    }

    private func conflictMessageForSignupIdentifierSubmit(error: Error, method: String) -> String? { // Maps signup-start conflicts to channel-specific user messaging.
        let normalizedMethod = sanitizeMethod(method)
        guard normalizedMethod == "email" || normalizedMethod == "phone" else { return nil }

        if let appError = error as? AppError {
            let normalizedReason = appError.message.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(with: Locale(identifier: "en_US_POSIX"))
            if looksLikeIdentifierAlreadyInUseReason(normalizedReason) || looksLikeGenericSignupConflictReason(normalizedReason) {
                return normalizedMethod == "email" ? "That email already belongs to an account." : "That phone number already belongs to an account."
            }
        }

        if let apiError = error as? APIClientError {
            switch apiError {
            case .invalidInput(let reason), .server(_, let reason), .unauthorized(let reason):
                let normalizedReason = reason.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(with: Locale(identifier: "en_US_POSIX"))
                if looksLikeIdentifierAlreadyInUseReason(normalizedReason) || looksLikeGenericSignupConflictReason(normalizedReason) {
                    return normalizedMethod == "email" ? "That email already belongs to an account." : "That phone number already belongs to an account."
                }
            default:
                break
            }
        }

        return nil
    }

    private func looksLikeIdentifierAlreadyInUseReason(_ normalizedReason: String) -> Bool { // Captures backend-authored duplicate-identifier variants across endpoints and payload shapers.
        if normalizedReason.contains("already belongs to an account") { return true }
        if normalizedReason.contains("already exists") { return true }
        if normalizedReason.contains("already in use") { return true }
        if normalizedReason.contains("email is taken") || normalizedReason.contains("email already") { return true }
        if normalizedReason.contains("phone is taken") || normalizedReason.contains("phone already") { return true }
        if normalizedReason.contains("identifier already") { return true }
        return false
    }

    private func looksLikeGenericSignupConflictReason(_ normalizedReason: String) -> Bool { // Handles known transport-generic conflict fallbacks returned by the private networking pipeline.
        return normalizedReason == "request could not be completed."
            || normalizedReason == "request could not be completed"
            || normalizedReason == "request has not been completed."
            || normalizedReason == "request has not been completed"
    }
}
