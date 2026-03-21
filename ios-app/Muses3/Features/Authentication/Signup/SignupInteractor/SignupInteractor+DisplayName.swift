//
//  SignupInteractor+DisplayName.swift
//  Muses3
//
//  Created by Kojo on 3/10/26.
//
//  Display-name-step business logic for the shared signup interactor.
//

import Foundation // Needed for UUID and String sanitization used by signup display-name requests.

extension SignupInteractor { // Extend the existing concrete interactor so public call sites do not need to change.

    // MARK: - Signup Display Name

    func submitSignupDisplayName(
        draftId: UUID, // Draft identity used by the backend to resolve which signup draft should receive the display name.
        displayName: String // Raw display name typed by the user.
    ) async throws -> SignupDisplayNameResponseDTO { // Submits display-name completion after boundary sanitization.
        telemetry.signupDraftOperationStarted(operation: "signup_display_name", draftID: draftId)

        let sanitizedDisplayName = sanitizeDisplayName(displayName) // Boundary user input is always untrusted and must be normalized before transport.

        guard sanitizedDisplayName.isEmpty == false else { // Empty display names should never hit the network.
            throw APIClientError.invalidInput(reason: "Display name is required.") // Typed invalid-input error keeps presenter mapping deterministic.
        }

        let request = SignupDisplayNameRequestDTO(
            draftId: draftId, // Preserve authoritative draft identity for backend lookup and mutation.
            displayName: sanitizedDisplayName // Send normalized display name so transport payload matches client-side expectations.
        )
        
        do {
            let response = try await apiClient.submitSignupDisplayName(request) // Delegate transport to the API client so the interactor stays business-logic focused.
            telemetry.signupDraftOperationSucceeded(operation: "signup_display_name", draftID: draftId, metadata: ["next_step": response.nextStep, "display_name_length": String(response.displayName.count)])
            return response
        } catch {
            telemetry.signupDraftOperationFailed(operation: "signup_display_name", draftID: draftId, reason: "request_failed")
            throw error
        }
    }
}
