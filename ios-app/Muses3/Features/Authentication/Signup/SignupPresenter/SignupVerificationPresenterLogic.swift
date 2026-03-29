//
//  SignupVerificationPresenterLogic.swift
//  Muses
//
//  Created by Kojo  on 3/10/26.
//
//  Verification-step presenter logic for the shared signup presenter.
//
//  This file exists so:
//  - SignupPresenter.swift can stop growing as one giant multi-step file,
//  - verification behavior stays grouped by step,
//  - public API surface remains unchanged for all current callers.
//
//  Important:
//  - this file does not introduce a new presenter type,
//  - this file extends the existing SignupPresenter type,
//  - existing referencers should keep calling the same method names.
//

import Foundation // Needed for UUID, Combine timer coordination, and string normalization used by verification-step logic.
import Combine // Needed because resend cooldown uses a published timer pipeline.

extension SignupPresenter { // Extend the existing concrete presenter so public call sites do not need to change.

    // MARK: - Verification Input

    private var invalidCodeUserMessage: String { // Centralized invalid-code message keeps wording consistent across verification paths.
        "Incorrect verification code. Please try again."
    }

    private func mapVerificationSubmitError(_ error: Error) -> String { // Verification-submit mapping is stricter than generic signup mapping because users expect code-specific feedback.
        if let apiError = error as? APIClientError { // Typed API errors can be mapped precisely for UX.
            if case .unauthorized = apiError { // Backend may return 401 for wrong code; show code-specific UX instead of generic unauthorized copy.
                return invalidCodeUserMessage
            }
        }

        if let appError = error as? AppError { // AppError may carry generic unauthorized text after transport normalization.
            let normalized = appError.message.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if normalized == "unauthorized" || normalized == "unauthorized." { // Treat generic unauthorized at verify-submit time as invalid code for user clarity.
                return invalidCodeUserMessage
            }
        }

        return map(error: error) // Fallback to existing centralized mapper for all other cases.
    }

    func updateVerificationCodeInput(_ rawValue: String) { // Called on every verification-code field change so letters and overflow are rejected immediately.

        let digitsOnly = rawValue.filter { character in // Verification codes should be numeric-only regardless of keyboard, paste, or hardware input.
            character.isNumber // Keep only digits so letters never appear in the field.
        }

        verificationCodeInput = String(digitsOnly.prefix(SignupInputPolicy.verificationCodeLength)) // Limit to configured OTP length because the current flow expects a fixed-length code.
    }

    // MARK: - Draft Verification Submission

    func submitSignupVerificationCode() async { // Called by the verify-identifier screen when the user submits the signup draft code.
        trackSignupCTA("verify_code", screen: "verifyIdentifier", draftID: flow.draftId, extra: ["operation": "signup_verify", "verification_method": flow.verificationMethod ?? "missing"])

        errorMessage = nil // Clear stale errors before beginning new validation or networking work.

        guard let draftId = flow.draftId else { // Draft-bound verification cannot proceed without the authoritative draft id.
            errorMessage = "This signup draft is missing. Please start again." // User-safe message helps recover from inconsistent flow state.
            trackSignupUserVisibleError("draft_missing", screen: "verifyIdentifier", extra: ["operation": "signup_verify"])
            return // Stop because the server cannot verify a draft without draft identity.
        }

        guard let verificationMethod = flow.verificationMethod, verificationMethod == "email" || verificationMethod == "phone" else { // Backend verification requires a supported channel type.
            errorMessage = "Verification method is missing. Please start again." // User-safe message helps recover from inconsistent flow state.
            trackSignupValidationFailure("verification_method", reason: "missing", screen: "verifyIdentifier", draftID: draftId, extra: ["operation": "signup_verify"])
            return // Stop because the server cannot verify against an unknown channel bucket.
        }

        let sanitizedCode = verificationCodeInput // Raw user input is always untrusted and must be normalized before transport.
            .trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental edge whitespace from pasted verification codes.

        guard sanitizedCode.isEmpty == false else { // Reject empty codes before making a network request.
            errorMessage = "Verification code is required." // User-safe validation message guides the user.
            trackSignupValidationFailure("code", reason: "empty", screen: "verifyIdentifier", draftID: draftId, extra: ["operation": "signup_verify"])
            return // Stop because there is no meaningful code to verify.
        }

        guard sanitizedCode.count == SignupInputPolicy.verificationCodeLength else { // Even if the field somehow drifts, submit should hard-refuse anything other than configured OTP length.
            errorMessage = "Enter the 6-digit verification code." // Clear, specific guidance keeps the user on the happy path.
            trackSignupValidationFailure("code", reason: "invalid_length", screen: "verifyIdentifier", draftID: draftId, extra: ["operation": "signup_verify"])
            return // Stop before the network call because incomplete codes are always invalid.
        }

        telemetry.presenterStateTransitionChanged(flow: "signup", screen: "verifyIdentifier", from: "idle", to: "submitting", metadata: signupPresenterMetadata(screen: "verifyIdentifier", draftID: draftId, extra: ["operation": "signup_verify", "verification_method": verificationMethod]))
        isLoading = true // Enter loading state so the view can disable controls and prevent duplicate taps.
        defer { isLoading = false } // Ensure loading always ends even if validation, transport, or decoding fails later.

        do { // Wrap async verification work so typed failures can be mapped cleanly.
            let response = try await interactor.verifySignupCode(
                draftId: draftId, // Pass authoritative draft id because backend verification is draft-bound.
                code: sanitizedCode, // Pass sanitized OTP candidate for backend verification.
                type: verificationMethod // Pass normalized verification channel so backend checks the correct challenge bucket.
            )

            if response.identifierVerified { // Only advance if the backend explicitly confirmed verification success.
                stopVerificationTimingCountdown(clearBackendDeadlines: true) // Verified drafts leave the OTP screen, so timer work and stale server timing must be torn down before the step changes.
                verificationCodeInput = "" // Clear the code field after successful verification so stale codes do not linger in UI state.
                moveToStep(named: response.nextStep) // Advance according to backend next-step metadata rather than guessing client-side.
                telemetry.presenterStateTransitionChanged(flow: "signup", screen: "verifyIdentifier", from: "submitting", to: response.nextStep, metadata: signupPresenterMetadata(screen: "verifyIdentifier", draftID: draftId, extra: ["operation": "signup_verify", "verification_method": verificationMethod, "next_step": response.nextStep, "identifier_verified": String(response.identifierVerified)]))
            } else { // Defensive branch handles unexpected false-success responses without crashing or silently advancing.
                errorMessage = "Verification did not complete. Please try again." // User-safe fallback message keeps the flow deterministic.
                trackSignupUserVisibleError("identifier_not_verified", screen: "verifyIdentifier", draftID: draftId, extra: ["operation": "signup_verify", "verification_method": verificationMethod])
                telemetry.presenterStateTransitionChanged(flow: "signup", screen: "verifyIdentifier", from: "submitting", to: "failed", metadata: signupPresenterMetadata(screen: "verifyIdentifier", draftID: draftId, extra: ["operation": "signup_verify", "verification_method": verificationMethod]))
            }
        } catch { // Any thrown validation, network, or decoding error should surface as user-safe text.
            errorMessage = mapVerificationSubmitError(error) // Use verify-submit-specific mapper so wrong-code errors do not appear as generic unauthorized failures.
            trackSignupUserVisibleError("verify_code_failed", screen: "verifyIdentifier", draftID: draftId, extra: ["operation": "signup_verify", "verification_method": verificationMethod])
            telemetry.presenterStateTransitionChanged(flow: "signup", screen: "verifyIdentifier", from: "submitting", to: "failed", metadata: signupPresenterMetadata(screen: "verifyIdentifier", draftID: draftId, extra: ["operation": "signup_verify", "verification_method": verificationMethod]))
        }
    }

    func resendSignupVerificationCode() async { // Called by the verify screen when the user requests a fresh signup verification code.
        trackSignupCTA("resend_code", screen: "verifyIdentifier", draftID: flow.draftId, extra: ["operation": "signup_resend_code", "verification_method": flow.verificationMethod ?? "missing"])

        errorMessage = nil // Clear stale errors before starting resend work so the UI reflects the latest attempt.

        guard canResendVerificationCode else {
            trackSignupValidationFailure("resend_code", reason: "cooldown_active", screen: "verifyIdentifier", draftID: flow.draftId, extra: ["operation": "signup_resend_code", "cooldown_remaining": String(resendCooldownRemaining)])
            return
        } // Defensive guard prevents accidental duplicate or early resend requests.

        guard let draftId = flow.draftId else { // Resend is draft-bound so a missing draft means the verify flow is invalid.
            errorMessage = "This signup draft is missing. Please start again." // User-safe recovery message for broken flow state.
            trackSignupUserVisibleError("draft_missing", screen: "verifyIdentifier", extra: ["operation": "signup_resend_code"])
            return
        }

        guard let verificationMethod = flow.verificationMethod, verificationMethod == "email" || verificationMethod == "phone" else { // Resend needs a real delivery channel.
            errorMessage = "Verification method is missing. Please start again." // User-safe recovery message for broken flow state.
            trackSignupValidationFailure("verification_method", reason: "missing", screen: "verifyIdentifier", draftID: draftId, extra: ["operation": "signup_resend_code"])
            return
        }

        telemetry.presenterStateTransitionChanged(flow: "signup", screen: "verifyIdentifier", from: "idle", to: "resending", metadata: signupPresenterMetadata(screen: "verifyIdentifier", draftID: draftId, extra: ["operation": "signup_resend_code", "verification_method": verificationMethod]))
        isResendingCode = true // Enter resend loading state so the button is disabled and UI remains deterministic.
        defer { isResendingCode = false } // Always leave resend loading state when the async call finishes.

        do { // Wrap resend request so failures can be mapped predictably.
            let response = try await interactor.resendSignupVerificationCode(
                draftId: draftId, // Pass authoritative draft identity because resend is draft-scoped.
                type: verificationMethod // Pass the active verification channel so the correct backend challenge bucket is refreshed.
            )

            verificationCodeInput = "" // Clear any partially entered old code because a fresh code has now been issued.
            flow.draftExpiresAt = response.expiresAt // Preserve the server-authoritative draft expiry returned by resend so expiry guards remain accurate.
            flow.verificationChallengeExpiresAt = response.expiresAt // Preserve the server-authoritative OTP expiry returned by resend for the active challenge.
            flow.verificationResendAvailableAt = response.resendAvailableAt // Preserve the server-authoritative resend boundary for the active challenge.
            let cooldownRemainingSeconds = max(0, Int(ceil(response.resendAvailableAt.timeIntervalSinceNow))) // Derive cooldown from the backend timestamp rather than guessing locally.
            startVerificationTimingCountdown() // Use server-authoritative cooldown and expiry so the client stays aligned with backend verification timing.
            telemetry.presenterStateTransitionChanged(flow: "signup", screen: "verifyIdentifier", from: "resending", to: "idle", metadata: signupPresenterMetadata(screen: "verifyIdentifier", draftID: draftId, extra: ["operation": "signup_resend_code", "verification_method": verificationMethod, "cooldown_remaining": String(cooldownRemainingSeconds)]))
        } catch { // Failures should surface through the existing user-safe error channel.
            errorMessage = map(error: error) // Surface resend failures through the existing user-safe error mapping.
            trackSignupUserVisibleError("resend_code_failed", screen: "verifyIdentifier", draftID: draftId, extra: ["operation": "signup_resend_code", "verification_method": verificationMethod])
            telemetry.presenterStateTransitionChanged(flow: "signup", screen: "verifyIdentifier", from: "resending", to: "failed", metadata: signupPresenterMetadata(screen: "verifyIdentifier", draftID: draftId, extra: ["operation": "signup_resend_code", "verification_method": verificationMethod]))
        }
    }

    func startVerificationTimingCountdown() { // Starts or restarts the one-second verification timing timer from backend-authored deadlines.
        stopVerificationTimingCountdown(clearBackendDeadlines: false) // Cancel any existing timer first so overlapping timers cannot fight over state without erasing still-valid backend timing.
        refreshVerificationTimingState() // Seed published cooldown/expiry values before deciding whether a timer is needed.

        let hasActiveExpiryCountdown = verificationExpiresRemaining != nil && isVerificationChallengeExpired == false
        guard resendCooldownRemaining > 0 || hasActiveExpiryCountdown else { return } // No timer is needed when there is no active backend timing to track.

        verificationTimingTimer = Timer.publish(every: 1, on: .main, in: .common) // Publish one tick per second on the main run loop for UI-safe updates.
            .autoconnect() // Start the timer immediately so the countdown labels begin moving without extra ceremony.
            .sink { [weak self] _ in // Consume timer ticks and mutate published timing state safely.
                guard let self else { return } // If presenter is gone, simply stop doing work.
                self.refreshVerificationTimingState() // Recompute both cooldown and expiry against the backend-authored deadlines.
                if self.resendCooldownRemaining == 0,
                   (self.verificationExpiresRemaining == nil || self.isVerificationChallengeExpired) { // Once all active timing is exhausted, stop the timer so it does not keep firing forever.
                    self.verificationTimingTimer?.cancel() // Cancel the timer because no active verification timing remains.
                    self.verificationTimingTimer = nil // Release the timer reference so future restarts are clean.
                }
            }
    }

    func stopVerificationTimingCountdown(clearBackendDeadlines: Bool) { // Stops active verify-step timing work and optionally clears backend-derived challenge timestamps once the flow no longer needs them.
        verificationTimingTimer?.cancel() // Cancel first so no further timer ticks mutate presenter state after the flow leaves verification.
        verificationTimingTimer = nil // Release the timer reference so future verification sessions always start from a clean state.

        resendCooldownRemaining = 0 // Reset visible resend cooldown because no active timer should continue showing stale countdown values.
        verificationExpiresRemaining = nil // Reset visible expiry because no active challenge countdown should remain on non-verification steps.
        isVerificationChallengeExpired = false // Reset expiry flag so future verification sessions start neutral instead of inheriting old expiry state.

        guard clearBackendDeadlines else { return } // Callers that are merely restarting the timer should keep the server-authored deadlines intact.

        flow.verificationChallengeExpiresAt = nil // Clear challenge expiry because the active verification challenge is no longer the live step context.
        flow.verificationResendAvailableAt = nil // Clear resend timing because later signup steps must not inherit stale OTP cooldown state.
    }

    func refreshVerificationTimingState() { // Recomputes the visible cooldown and expiry state from backend-authored timestamps.
        if let resendAvailableAt = flow.verificationResendAvailableAt {
            resendCooldownRemaining = max(0, Int(ceil(resendAvailableAt.timeIntervalSinceNow)))
        } else {
            resendCooldownRemaining = 0
        }

        if let verificationExpiresAt = flow.verificationChallengeExpiresAt {
            let remaining = max(0, Int(ceil(verificationExpiresAt.timeIntervalSinceNow)))
            verificationExpiresRemaining = remaining
            isVerificationChallengeExpired = remaining == 0
        } else {
            verificationExpiresRemaining = nil
            isVerificationChallengeExpired = false
        }
    }
}
