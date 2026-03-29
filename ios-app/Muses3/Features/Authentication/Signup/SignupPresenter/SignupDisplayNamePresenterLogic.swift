//
//  SignupDisplayNamePresenterLogic.swift
//  Muses3
//
//  Created by Kojo  on 3/10/26.
//  Created by Kojo on 3/10/26.
//
//  Display-name-step presenter logic for the shared signup presenter.
//
//  This file exists so:
//  - SignupPresenter.swift can stop growing as one giant multi-step file,
//  - display-name behavior stays grouped by step,
//  - public API surface remains unchanged for all current callers.
//

import Foundation // Needed for string normalization used by display-name-step logic.

extension SignupPresenter { // Extend the existing concrete presenter so public call sites do not need to change.

    // MARK: - Display Name Input

    func updateDisplayNameInput(_ rawValue: String) { // Called on every display-name field change so invalid input and stale messages are handled immediately.

        errorMessage = nil // Clear any stale screen-level error because the user is actively correcting input.
        displayNameBoundaryMessage = nil // Clear any stale boundary message because a fresh input event is being processed.

        let normalizedCandidate = normalizeDisplayNameWithoutLengthCap(rawValue) // Normalize first so we can detect over-length attempts before truncation.
        if normalizedCandidate.count > SignupInputPolicy.maximumDisplayNameLength { // Surface explicit feedback instead of silently truncating with no user explanation.
            displayNameBoundaryMessage = "Display name is limited to \(SignupInputPolicy.maximumDisplayNameLength) characters." // User-safe boundary copy clarifies why additional characters stop appearing.
        }

        let sanitized = String(normalizedCandidate.prefix(SignupInputPolicy.maximumDisplayNameLength)) // Hard-cap local field state so oversized input cannot persist client-side.
        displayNameInput = sanitized // Publish the sanitized value so the field never stores oversized or control-character content.
        flow.displayName = sanitized.isEmpty ? nil : sanitized // Mirror the current valid field candidate into shared flow state so later steps can reference the same draft profile value.

        guard sanitized.isEmpty == false else { // Empty display name should return the field to a neutral state rather than showing a noisy error immediately.
            displayNameStatus = .idle // Neutral empty-state avoids showing an error before the user has actually entered a value.
            return // Stop because further validation depends on non-empty input.
        }

        if let validationMessage = validateDisplayNameLocally(sanitized) { // Run local validation before any submit so obvious bad input never leaves the client.
            displayNameStatus = .invalid(message: validationMessage) // Publish local validation failure so the view can show a red state and message immediately.
            return // Stop because invalid local input should never proceed.
        }

        displayNameStatus = .valid // Locally valid display name should show the accepted indicator immediately because uniqueness is not required.
    }

    private func normalizeDisplayNameWithoutLengthCap(_ raw: String) -> String { // Shared normalization path keeps boundary detection and final stored state consistent.
        let trimmed = raw // Begin with raw untrusted input from typing/paste/autofill.
            .trimmingCharacters(in: .whitespacesAndNewlines) // Remove edge whitespace so accidental leading/trailing spaces do not consume length budget.

        let filteredScalars = trimmed.unicodeScalars.filter { scalar in // Remove non-printable controls to keep display-name transport/storage deterministic.
            CharacterSet.controlCharacters.contains(scalar) == false
        }

        let filtered = String(String.UnicodeScalarView(filteredScalars)) // Rebuild cleaned string after control-character filtering.
        return filtered.replacingOccurrences(of: #"\s+"#, with: "", options: .regularExpression) // Remove all whitespace so typing or pasting spaces is normalized to the supported no-space policy.
    }

    func submitDisplayName() async { // Called by the display-name screen when the user taps continue after the field reaches a valid state.

        errorMessage = nil // Clear stale screen-level errors before submit handling begins.
        displayNameBoundaryMessage = nil // Clear stale boundary messaging because submit is beginning.
        trackSignupCTA("continue", screen: "displayName", draftID: flow.draftId, extra: ["operation": "signup_display_name"])

        guard let draftId = flow.draftId else { // Display-name submission is draft-bound in the current signup pipeline.
            errorMessage = "This signup draft is missing. Please start again." // User-safe message helps recover from inconsistent state.
            trackSignupUserVisibleError("draft_missing", screen: "displayName", extra: ["operation": "signup_display_name"])
            return // Stop because the request contract requires a draft id.
        }

        let sanitized = sanitizeDisplayName(displayNameInput) // Re-sanitize current field value defensively before final submit logic.
        displayNameInput = sanitized // Re-publish the sanitized value so visible UI matches the submitted value.
        flow.displayName = sanitized.isEmpty ? nil : sanitized // Keep shared flow state aligned with the exact value being submitted.

        if let validationMessage = validateDisplayNameLocally(sanitized) { // Local validation should still guard final submit even if the field already looked valid.
            displayNameStatus = .invalid(message: validationMessage) // Publish field-level invalid state because the current input no longer satisfies local rules.
            trackSignupValidationFailure("display_name", reason: "local_validation_failed", screen: "displayName", draftID: draftId, extra: ["operation": "signup_display_name"])
            return // Stop because invalid input must not continue.
        }

        displayNameStatus = .valid // Reaffirm valid state before the async request begins so the indicator remains deterministic.
        isLoading = true // Loading state prevents duplicate taps while the request is in flight.
        defer { isLoading = false } // Always clear loading when the request finishes, regardless of success or failure.

        do { // Wrap async display-name submission so typed failures can be mapped safely.
            let response = try await interactor.submitSignupDisplayName(
                draftId: draftId, // Pass authoritative draft id because display-name completion is draft-bound.
                displayName: sanitized // Pass sanitized display name so the transport contract stays deterministic.
            )

            flow.displayName = response.displayName // Store backend-normalized display name so the client matches server truth exactly.
            moveToStep(named: response.nextStep) // Advance using backend-authoritative step progression so client and server remain aligned.
            telemetry.presenterStateTransitionChanged(flow: "signup", screen: "displayName", from: "submitting", to: response.nextStep, metadata: signupPresenterMetadata(screen: "displayName", draftID: draftId, extra: ["operation": "signup_display_name", "next_step": response.nextStep]))
        } catch { // Any thrown validation, network, or server error should surface in user-safe state.
            errorMessage = map(error: error) // Surface failures at the screen level because submit is broader than a local field-only validation issue.
            trackSignupUserVisibleError("signup_display_name_failed", screen: "displayName", draftID: draftId, extra: ["operation": "signup_display_name"])
        }
    }
}
