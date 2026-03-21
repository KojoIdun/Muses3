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

    func updateVerificationCodeInput(_ rawValue: String) { // Called on every verification-code field change so letters and overflow are rejected immediately.

        let digitsOnly = rawValue.filter { character in // Verification codes should be numeric-only regardless of keyboard, paste, or hardware input.
            character.isNumber // Keep only digits so letters never appear in the field.
        }

        verificationCodeInput = String(digitsOnly.prefix(SignupInputPolicy.verificationCodeLength)) // Limit to configured OTP length because the current flow expects a fixed-length code.
    }

    // MARK: - Draft Verification Submission

    func submitSignupVerificationCode() async { // Called by the verify-identifier screen when the user submits the signup draft code.
        telemetry.presenterCTATapped(flow: "signup", screen: "verifyIdentifier", cta: "verify_code")

        errorMessage = nil // Clear stale errors before beginning new validation or networking work.

        guard let draftId = flow.draftId else { // Draft-bound verification cannot proceed without the authoritative draft id.
            errorMessage = "This signup draft is missing. Please start again." // User-safe message helps recover from inconsistent flow state.
            return // Stop because the server cannot verify a draft without draft identity.
        }

        guard let verificationMethod = flow.verificationMethod, verificationMethod == "email" || verificationMethod == "phone" else { // Backend verification requires a supported channel type.
            errorMessage = "Verification method is missing. Please start again." // User-safe message helps recover from inconsistent flow state.
            return // Stop because the server cannot verify against an unknown channel bucket.
        }

        let sanitizedCode = verificationCodeInput // Raw user input is always untrusted and must be normalized before transport.
            .trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental edge whitespace from pasted verification codes.

        guard sanitizedCode.isEmpty == false else { // Reject empty codes before making a network request.
            errorMessage = "Verification code is required." // User-safe validation message guides the user.
            telemetry.presenterValidationFailed(flow: "signup", screen: "verifyIdentifier", field: "code", reason: "empty")
            return // Stop because there is no meaningful code to verify.
        }

        guard sanitizedCode.count == SignupInputPolicy.verificationCodeLength else { // Even if the field somehow drifts, submit should hard-refuse anything other than configured OTP length.
            errorMessage = "Enter the 6-digit verification code." // Clear, specific guidance keeps the user on the happy path.
            telemetry.presenterValidationFailed(flow: "signup", screen: "verifyIdentifier", field: "code", reason: "invalid_length")
            return // Stop before the network call because incomplete codes are always invalid.
        }

        isLoading = true // Enter loading state so the view can disable controls and prevent duplicate taps.
        defer { isLoading = false } // Ensure loading always ends even if validation, transport, or decoding fails later.

        do { // Wrap async verification work so typed failures can be mapped cleanly.
            let response = try await interactor.verifySignupCode(
                draftId: draftId, // Pass authoritative draft id because backend verification is draft-bound.
                code: sanitizedCode, // Pass sanitized OTP candidate for backend verification.
                type: verificationMethod // Pass normalized verification channel so backend checks the correct challenge bucket.
            )

            if response.identifierVerified { // Only advance if the backend explicitly confirmed verification success.
                verificationCodeInput = "" // Clear the code field after successful verification so stale codes do not linger in UI state.
                moveToStep(named: response.nextStep) // Advance according to backend next-step metadata rather than guessing client-side.
            } else { // Defensive branch handles unexpected false-success responses without crashing or silently advancing.
                errorMessage = "Verification did not complete. Please try again." // User-safe fallback message keeps the flow deterministic.
                telemetry.presenterUserVisibleErrorShown(flow: "signup", screen: "verifyIdentifier", reason: "identifier_not_verified")
            }
        } catch { // Any thrown validation, network, or decoding error should surface as user-safe text.
            errorMessage = map(error: error) // Convert typed client or interactor errors into UI-safe messaging.
            telemetry.presenterUserVisibleErrorShown(flow: "signup", screen: "verifyIdentifier", reason: "verify_code_failed")
        }
    }

    func resendSignupVerificationCode() async { // Called by the verify screen when the user requests a fresh signup verification code.
        telemetry.presenterCTATapped(flow: "signup", screen: "verifyIdentifier", cta: "resend_code")

        errorMessage = nil // Clear stale errors before starting resend work so the UI reflects the latest attempt.

        guard canResendVerificationCode else { return } // Defensive guard prevents accidental duplicate or early resend requests.

        guard let draftId = flow.draftId else { // Resend is draft-bound so a missing draft means the verify flow is invalid.
            errorMessage = "This signup draft is missing. Please start again." // User-safe recovery message for broken flow state.
            return
        }

        guard let verificationMethod = flow.verificationMethod, verificationMethod == "email" || verificationMethod == "phone" else { // Resend needs a real delivery channel.
            errorMessage = "Verification method is missing. Please start again." // User-safe recovery message for broken flow state.
            return
        }

        isResendingCode = true // Enter resend loading state so the button is disabled and UI remains deterministic.
        defer { isResendingCode = false } // Always leave resend loading state when the async call finishes.

        do { // Wrap resend request so failures can be mapped predictably.
            _ = try await interactor.resendSignupVerificationCode(
                draftId: draftId, // Pass authoritative draft identity because resend is draft-scoped.
                type: verificationMethod // Pass the active verification channel so the correct backend challenge bucket is refreshed.
            )

            verificationCodeInput = "" // Clear any partially entered old code because a fresh code has now been issued.
            startResendCooldown(from: Int(VerificationInputPolicy.resendCooldownSeconds)) // Begin the configured resend cooldown immediately after successful resend.
        } catch { // Failures should surface through the existing user-safe error channel.
            errorMessage = map(error: error) // Surface resend failures through the existing user-safe error mapping.
            telemetry.presenterUserVisibleErrorShown(flow: "signup", screen: "verifyIdentifier", reason: "resend_code_failed")
        }
    }

    func startResendCooldown(from seconds: Int) { // Starts or restarts the one-second resend cooldown timer.
        resendCooldownTimer?.cancel() // Cancel any existing timer first so overlapping timers cannot fight over state.
        resendCooldownRemaining = max(0, seconds) // Seed the countdown with the requested seconds while protecting against negatives.

        guard resendCooldownRemaining > 0 else { return } // No timer is needed when cooldown is already zero.

        resendCooldownTimer = Timer.publish(every: 1, on: .main, in: .common) // Publish one tick per second on the main run loop for UI-safe updates.
            .autoconnect() // Start the timer immediately so the countdown label begins moving without extra ceremony.
            .sink { [weak self] _ in // Consume timer ticks and mutate published cooldown state safely.
                guard let self else { return } // If presenter is gone, simply stop doing work.
                if self.resendCooldownRemaining > 0 { // Only decrement while there is real cooldown remaining.
                    self.resendCooldownRemaining -= 1 // Reduce the countdown by one second per tick.
                }
                if self.resendCooldownRemaining <= 0 { // Once cooldown completes, stop the timer so it does not keep firing forever.
                    self.resendCooldownRemaining = 0 // Clamp final value at zero for stable UI rendering.
                    self.resendCooldownTimer?.cancel() // Cancel the timer because the cooldown window has ended.
                    self.resendCooldownTimer = nil // Release the timer reference so future restarts are clean.
                }
            }
    }
}
