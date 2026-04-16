//
//  SignupUsernamePresenterLogic.swift
//  Muses
//
//  Created by Kojo  on 3/10/26.
//
//  Username-step presenter logic for the shared signup presenter.
//
//  This file exists so:
//  - SignupPresenter.swift can stop growing as one giant multi-step file,
//  - username behavior stays grouped by step,
//  - public API surface remains unchanged for all current callers.
//
//  Important:
//  - this file does not introduce a new presenter type,
//  - this file extends the existing SignupPresenter type,
//  - existing referencers should keep calling the same method names.
//

import Foundation // Needed for Locale, NSRegularExpression, and string normalization used by username-step logic.

extension SignupPresenter { // Extend the existing concrete presenter so public call sites do not need to change.

    // MARK: - Username Input

    func updateUsernameInput(_ rawValue: String) { // Called on every username field change so illegal characters and stale messages are handled immediately.

        errorMessage = nil // Clear any stale screen-level error because the user is actively correcting input.
        latestUsernameCheckValue = nil // Invalidate any prior request token because the input has changed and older results must not overwrite new state.
        usernameAvailabilityTask?.cancel() // Cancel any pending/debounced check because the user changed the value.
        usernameAvailabilityTask = nil // Clear task reference to avoid leaking stale work.

        let sanitized = sanitizeUsername(rawValue) // Normalize the typed username immediately so the UI state stays deterministic and safe.
        usernameInput = sanitized // Publish the sanitized value so the field never stores disallowed characters or oversized content.

        guard sanitized.isEmpty == false else { // Empty username should return the field to a neutral state rather than showing a noisy error immediately.
            usernameStatus = .idle // Neutral empty-state avoids showing an error before the user has actually entered a value.
            return // Stop because further validation depends on non-empty input.
        }

        if let validationMessage = validateUsernameLocally(sanitized) { // Run local validation before any server check so obvious bad input does not hit the network.
            usernameStatus = .invalid(message: validationMessage) // Publish local validation failure so the view can show a red state and message immediately.
            return // Stop because invalid local input should never transition to a checking state.
        }

        usernameStatus = .checking // Input is locally valid, so show immediate in-progress feedback while a debounced backend check is scheduled.
        usernameAvailabilityTask = Task { [weak self] in // Fire a debounced async check so availability updates continuously as the user types.
            do {
                try await Task.sleep(nanoseconds: 300_000_000) // Small debounce reduces backend chatter while still checking after nearly every keystroke pause.
            } catch {
                return // Task cancellation is expected when the user keeps typing; no UI work is needed.
            }

            guard Task.isCancelled == false else { return } // Stop if the task was cancelled during debounce.
            await self?.checkUsernameAvailability() // Run the real server-backed reservation/availability check.
        }
    }

    func checkUsernameAvailability() async { // Called when the username field reaches a locally valid state and should be checked against the server.

        usernameAvailabilityTask = nil // Clear task handle now that work is executing directly.

        errorMessage = nil // Clear any stale screen-level error because this is a field-scoped async action.

        guard let draftId = flow.draftId else { // Username availability is draft-bound in the current signup pipeline.
            errorMessage = "This signup draft is missing. Please start again." // User-safe message helps recover from inconsistent state.
            usernameStatus = .idle // Reset field state because no safe availability request can be made.
            trackSignupUserVisibleError("draft_missing", screen: "username", extra: ["operation": "signup_username_check"])
            return // Stop because the request contract requires a draft id.
        }

        let sanitized = sanitizeUsername(usernameInput) // Re-sanitize current field value defensively before validation and transport.
        usernameInput = sanitized // Re-publish the sanitized value so the UI stays aligned with the request payload.

        guard sanitized.isEmpty == false else { // Empty input should not perform a network request.
            usernameStatus = .idle // Neutral field state is correct when no username exists yet.
            return // Stop because there is nothing meaningful to check.
        }

        if let validationMessage = validateUsernameLocally(sanitized) { // Local validation must reject obviously bad values before network.
            usernameStatus = .invalid(message: validationMessage) // Publish inline local validation failure so the field can render it immediately.
            trackSignupValidationFailure("username", reason: "local_validation_failed", screen: "username", draftID: draftId, extra: ["operation": "signup_username_check"])
            return // Stop because invalid input should never go to the server.
        }

        latestUsernameCheckValue = sanitized // Store the exact value being checked so stale async responses can be ignored if the user edits mid-flight.
        usernameStatus = .checking // Publish loading state so the view can show the spinner indicator.
        trackSignupCTA("check_username", screen: "username", draftID: draftId, extra: ["operation": "signup_username_check"])
        setLoading(true) // Use shared loading state so the UI can prevent duplicate taps and submits while the request is running.
        defer { setLoading(false) } // Always clear loading when the request finishes, regardless of success or failure.

        do { // Wrap async username availability work so typed failures can be mapped safely.
            let response = try await interactor.checkSignupUsername(
                draftId: draftId, // Pass authoritative draft id because username reservation is draft-bound.
                username: sanitized // Pass sanitized username so the transport contract stays deterministic.
            )

            guard latestUsernameCheckValue == sanitized else { return } // Ignore stale success responses if the user changed the field while the request was in flight.
            guard usernameInput == sanitized else { return } // Ignore responses that no longer match the currently visible field value.

            if response.isAvailable { // Server-authoritative success means the username is available and reserved for this draft.
                usernameInput = response.normalizedUsername // Store backend-normalized username so the client matches server truth exactly.
                usernameStatus = .available // Publish success state so the view can show the green indicator and clear old errors.
                telemetry.presenterStateTransitionChanged(flow: "signup", screen: "username", from: "checking", to: "available", metadata: signupPresenterMetadata(screen: "username", draftID: draftId, extra: ["operation": "signup_username_check"]))
                errorMessage = nil // Clear any stale screen-level error because the field now has a successful server state.
            } else { // Defensive branch handles false availability results even if the current backend prefers throwing server errors.
                usernameStatus = .unavailable(message: "Username is taken") // Publish unavailable state so the field can show the red x and message.
                telemetry.presenterStateTransitionChanged(flow: "signup", screen: "username", from: "checking", to: "unavailable", metadata: signupPresenterMetadata(screen: "username", draftID: draftId, extra: ["operation": "signup_username_check"]))
            }
        } catch { // Any thrown validation, network, or server conflict error should surface in user-safe field state.
            guard latestUsernameCheckValue == sanitized else { return } // Ignore stale error responses if the user changed the field while the request was in flight.
            guard usernameInput == sanitized else { return } // Ignore errors that no longer correspond to the current field value.

            if let appError = error as? AppError, isUsernameTakenConflict(appError) { // API pipeline usually throws AppError, so username-taken detection must handle this path first.
                usernameStatus = .unavailable(message: "That username is already taken") // Keep unavailable state inline so the red indicator and message render exactly on the username field.
                telemetry.presenterStateTransitionChanged(flow: "signup", screen: "username", from: "checking", to: "unavailable", metadata: signupPresenterMetadata(screen: "username", draftID: draftId, extra: ["operation": "signup_username_check"]))
                return
            }

            if isGenericUsernameTakenFallback(error) { // Conflict fallbacks such as "Request could not be completed." should still resolve to unavailable username UX on this step.
                usernameStatus = .unavailable(message: "That username is already taken")
                telemetry.presenterStateTransitionChanged(flow: "signup", screen: "username", from: "checking", to: "unavailable", metadata: signupPresenterMetadata(screen: "username", draftID: draftId, extra: ["operation": "signup_username_check"]))
                return
            }

            if let apiError = error as? APIClientError { // Typed client errors allow more precise mapping into inline username states.
                switch apiError { // Map each typed error into the most appropriate username field state.
                case .server(let statusCode, let reason): // Server-side rejection for username conflicts or business rules should become inline field messages when possible.
                    if statusCode == 409 || looksLikeUsernameTakenReason(reason) { // Conflict and known taken wording should both map to unavailable state.
                        usernameStatus = .unavailable(message: "That username is already taken") // Publish unavailable field state for server conflicts.
                        telemetry.presenterStateTransitionChanged(flow: "signup", screen: "username", from: "checking", to: "unavailable", metadata: signupPresenterMetadata(screen: "username", draftID: draftId, extra: ["operation": "signup_username_check"]))
                    } else { // Other server errors may still contain business-rule messages that should appear inline.
                        usernameStatus = .invalid(message: map(error: error)) // Keep field state actionable instead of surfacing only a generic screen error.
                    }
                case .invalidInput(let reason): // Local or business boundary invalid input should stay inline on the field.
                    usernameStatus = .invalid(message: reason) // Publish inline invalid state using the provided safe reason.
                    trackSignupValidationFailure("username", reason: "server_invalid_input", screen: "username", draftID: draftId, extra: ["operation": "signup_username_check"])
                default: // Transport, decoding, or unauthorized issues are broader than field-only validation.
                    errorMessage = map(error: error) // Surface broader failures at the screen level so the user understands why the check could not complete.
                    trackSignupUserVisibleError("signup_username_check_failed", screen: "username", draftID: draftId, extra: ["operation": "signup_username_check"])
                    usernameStatus = .idle // Reset field state because no authoritative availability result exists.
                }
            } else if let appError = error as? AppError, appError.category == .validation { // Validation-category app errors should still render inline rather than dropping to neutral.
                usernameStatus = .invalid(message: appError.message)
            } else { // Unknown errors should fail safely and predictably.
                errorMessage = map(error: error) // Surface unknown failures at the screen level.
                trackSignupUserVisibleError("signup_username_check_failed", screen: "username", draftID: draftId, extra: ["operation": "signup_username_check"])
                usernameStatus = .idle // Reset the field to a neutral state because no safe availability result exists.
            }
        }
    }

    private func isUsernameTakenConflict(_ appError: AppError) -> Bool { // Normalize AppError conflict detection so username-taken UI behavior is stable across transport wrappers.
        if appError.metadata["status_code"] == "409" { return true } // Preserve classic HTTP conflict detection when status metadata is present.
        if appError.category == .validation, looksLikeUsernameTakenReason(appError.message) { return true } // Validation-level taken messages should map to unavailable inline state.
        return looksLikeUsernameTakenReason(appError.message)
    }

    private func looksLikeUsernameTakenReason(_ reason: String) -> Bool { // Keep string matching centralized so APIClientError and AppError mapping stay in sync.
        let normalized = reason.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return normalized.contains("username is taken") || normalized.contains("username already taken") || normalized.contains("already taken") || normalized.contains("unavailable")
    }

    private func isGenericUsernameTakenFallback(_ error: Error) -> Bool { // Converts transport-generic conflict copy into explicit username-taken UX on username-check screens.
        let genericConflicts = [
            "request could not be completed.",
            "request could not be completed",
            "request has not been completed.",
            "request has not been completed"
        ]

        if let appError = error as? AppError {
            let normalized = appError.message.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(with: Locale(identifier: "en_US_POSIX"))
            if genericConflicts.contains(normalized) { return true }
        }

        if let apiError = error as? APIClientError {
            switch apiError {
            case .invalidInput(let reason), .server(_, let reason):
                let normalized = reason.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(with: Locale(identifier: "en_US_POSIX"))
                if genericConflicts.contains(normalized) { return true }
            default:
                break
            }
        }

        return false
    }

    func submitUsername() async { // Called by the username screen when the user taps continue after the field reaches an available state.

        errorMessage = nil // Clear stale screen-level errors before submit handling begins.
        trackSignupCTA("continue", screen: "username", draftID: flow.draftId, extra: ["operation": "submit_username"])

        let sanitized = sanitizeUsername(usernameInput) // Re-sanitize current field value defensively before final submit logic.
        usernameInput = sanitized // Re-publish the sanitized value so visible UI matches the submitted value.

        guard sanitized.isEmpty == false else { // Empty username should not submit.
            usernameStatus = .invalid(message: "Username is required.") // Publish a field-level message so the user knows exactly what to fix.
            trackSignupValidationFailure("username", reason: "required", screen: "username", draftID: flow.draftId, extra: ["operation": "submit_username"])
            return // Stop because there is no meaningful username to continue with.
        }

        if let validationMessage = validateUsernameLocally(sanitized) { // Local validation should still guard final submit even if availability was previously checked.
            usernameStatus = .invalid(message: validationMessage) // Publish field-level invalid state because the current input no longer satisfies local rules.
            trackSignupValidationFailure("username", reason: "local_validation_failed", screen: "username", draftID: flow.draftId, extra: ["operation": "submit_username"])
            return // Stop because invalid input must not continue.
        }

        switch usernameStatus { // Submission should only succeed when the field already has authoritative server approval.
        case .available:
            break // This is the only state allowed to continue safely.
        case .idle, .checking, .invalid, .unavailable:
            await checkUsernameAvailability() // Re-run the server check if the field is not already in an accepted available state.
            if case .available = usernameStatus { // Only continue if the re-check succeeded and reserved the username successfully.
                break // Safe to proceed to the next signup step.
            } else {
                return // Stop because the username is still not in a usable server-approved state.
            }
        }

        moveToStep(named: "password") // Advance using the same backend-aligned step mapper used elsewhere in signup.
        telemetry.presenterStateTransitionChanged(flow: "signup", screen: "username", from: "available", to: "password", metadata: signupPresenterMetadata(screen: "username", draftID: flow.draftId, extra: ["operation": "submit_username", "next_step": "password"]))
    }
}
