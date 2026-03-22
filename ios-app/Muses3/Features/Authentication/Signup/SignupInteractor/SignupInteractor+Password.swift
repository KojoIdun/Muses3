//
//  SignupInteractor+Password.swift
//  Muses3
//
//  Created by Kojo  on 3/10/26.
//  Password-step business logic for the shared signup interactor.
//
//  This file exists so:
//  - SignupInteractor.swift can stop growing as one giant multi-step file,
//  - signup password logic stays grouped by step,
//  - public API surface remains unchanged for all current callers.
//
//  Important:
//  - this file does not introduce a new interactor type,
//  - this file extends the existing SignupInteractor type,
//  - existing referencers should keep calling the same method names.
//

import Foundation // Needed for UUID, CharacterSet, and String sanitization used by signup password requests.

extension SignupInteractor { // Extend the existing concrete interactor so public call sites do not need to change.

    // MARK: - Signup Password

    func submitSignupPassword(
        draftId: UUID, // Draft identity used by the backend to resolve which signup draft should receive the password hash.
        password: String // Raw password typed by the user.
    ) async throws -> SignupPasswordResponseDTO { // Attaches a password to the active signup draft after client-side boundary validation.
        telemetry.signupDraftOperationStarted(operation: "signup_password", draftID: draftId)

        let sanitizedPassword = password.trimmingCharacters(in: .whitespacesAndNewlines) // Trim accidental outer whitespace so pasted values do not fail for invisible boundary reasons.

        guard sanitizedPassword.isEmpty == false else { // Empty passwords must be rejected before any request reaches networking.
            throw APIClientError.invalidInput(reason: "Password is required.") // Typed invalid-input error keeps presenter behavior deterministic.
        }

        guard sanitizedPassword.count >= SignupInputPolicy.minimumPasswordLength else { // Mirror baseline server minimum length locally so the user gets immediate feedback without an avoidable round trip.
            throw APIClientError.invalidInput(reason: "Password must contain at least 8 characters, one uppercase letter, one lowercase letter, one number, and one symbol.") // Match the requirements-style UX message used by the password screen.
        }

        guard sanitizedPassword.count <= SignupInputPolicy.maximumPasswordLength else { // Mirror the current field and presenter max length locally so oversized values never leave the interactor boundary.
            throw APIClientError.invalidInput(reason: "Password is too long.") // Typed invalid-input error keeps overflow cases deterministic.
        }

        guard containsUppercaseCharacter(sanitizedPassword) else { // Require an uppercase character locally so the field can stay aligned with server truth.
            throw APIClientError.invalidInput(reason: "Password must contain at least 8 characters, one uppercase letter, one lowercase letter, one number, and one symbol.") // Reuse one stable requirements message for the password slice.
        }

        guard containsLowercaseCharacter(sanitizedPassword) else { // Require a lowercase character locally so the field can stay aligned with server truth.
            throw APIClientError.invalidInput(reason: "Password must contain at least 8 characters, one uppercase letter, one lowercase letter, one number, and one symbol.") // Reuse one stable requirements message for the password slice.
        }

        guard containsNumericCharacter(sanitizedPassword) else { // Require a digit locally so the field can stay aligned with server truth.
            throw APIClientError.invalidInput(reason: "Password must contain at least 8 characters, one uppercase letter, one lowercase letter, one number, and one symbol.") // Reuse one stable requirements message for the password slice.
        }

        guard containsSymbolCharacter(sanitizedPassword) else { // Require a symbol locally so the field can stay aligned with server truth.
            throw APIClientError.invalidInput(reason: "Password must contain at least 8 characters, one uppercase letter, one lowercase letter, one number, and one symbol.") // Reuse one stable requirements message for the password slice.
        }

        let request = SignupPasswordRequestDTO(
            draftId: draftId, // Preserve the authoritative draft identity returned by the backend earlier in the signup flow.
            password: sanitizedPassword // Send the minimally sanitized password exactly once across the transport boundary.
        )

        do {
            let response = try await apiClient.submitSignupPassword(request) // Delegate transport and decoding to the API client so the interactor remains a business-logic boundary.
            telemetry.signupDraftOperationSucceeded(operation: "signup_password", draftID: draftId, metadata: SignupTelemetryMetadata.password(from: response))
            return response
        } catch {
            telemetry.signupDraftOperationFailed(operation: "signup_password", draftID: draftId, reason: "request_failed")
            throw error
        }
    }
}
