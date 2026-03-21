//
//  SignupInteractor+Username.swift
//  Muses3
//
//  Created by Kojo  on 3/10/26.
//
//  Username-step business logic for the shared signup interactor.
//
//  This file exists so:
//  - SignupInteractor.swift can stop growing as one giant multi-step file,
//  - signup username logic stays grouped by step,
//  - public API surface remains unchanged for all current callers.
//
//  Important:
//  - this file does not introduce a new interactor type,
//  - this file extends the existing SignupInteractor type,
//  - existing referencers should keep calling the same method names.
//

import Foundation // Needed for UUID, Locale, and String sanitization used by signup username requests.

extension SignupInteractor { // Extend the existing concrete interactor so public call sites do not need to change.

    // MARK: - Signup Username

    func checkSignupUsername(
        draftId: UUID, // Draft identity used by the backend to resolve which signup draft should reserve the username.
        username: String // Raw username typed by the user.
    ) async throws -> SignupUsernameCheckResponseDTO { // Checks username availability and reservation after boundary sanitization.
        telemetry.signupDraftOperationStarted(operation: "signup_username_check", draftID: draftId)

        let sanitizedUsername = username // Boundary user input is always untrusted and must be normalized before transport.
            .trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental edge whitespace so pasted usernames behave predictably.
            .lowercased(with: Locale(identifier: "en_US_POSIX")) // Normalize case using a stable locale so uniqueness checks remain deterministic.

        guard sanitizedUsername.isEmpty == false else { // Empty usernames should never hit the network.
            throw APIClientError.invalidInput(reason: "Username is required.") // Typed invalid-input error keeps presenter mapping deterministic.
        }

        let request = SignupUsernameCheckRequestDTO(
            draftId: draftId, // Preserve authoritative draft identity for backend lookup and reservation.
            username: sanitizedUsername // Send normalized username so transport payload matches client-side expectations.
        )

        do {
            let response = try await apiClient.checkSignupUsername(request) // Delegate transport to the API client so the interactor stays business-logic focused.
            telemetry.signupDraftOperationSucceeded(
                operation: "signup_username_check",
                draftID: draftId,
                metadata: [
                    "username_available": String(response.isAvailable),
                    "next_step": response.nextStep,
                    "reservation_expires_at": response.reservationExpiresAt.ISO8601Format()
                ]
            )
            return response
        } catch {
            telemetry.signupDraftOperationFailed(operation: "signup_username_check", draftID: draftId, reason: "request_failed")
            throw error
        }
    }
}
