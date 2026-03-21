//
//  SignupInteractor+Start.swift
//  Muses3
//
//  Created by Kojo  on 3/10/26.
//  Signup-start business logic for the shared signup interactor.
//
//  This file exists so:
//  - SignupInteractor.swift can stop growing as one giant multi-step file,
//  - signup-start logic stays grouped by step,
//  - public API surface remains unchanged for all current callers.
//
//  Important:
//  - this file does not introduce a new interactor type,
//  - this file extends the existing SignupInteractor type,
//  - existing referencers should keep calling the same method names.
//

import Foundation // Needed for Date, Locale, and String sanitization used by signup-start requests.

extension SignupInteractor { // Extend the existing concrete interactor so public call sites do not need to change.

    // MARK: - Signup Start

    func startSignup(
        birthday: Date, // Birthday collected earlier in the signup flow.
        method: String, // Selected identifier method from the UI.
        email: String?, // Optional email value when email path is selected.
        phone: String? // Optional phone value when phone path is selected.
    ) async throws -> SignupStartResponseDTO { // Starts a backend signup draft after sanitization and validation.
        telemetry.signupDraftOperationStarted(operation: "signup_start", metadata: ["method": method])

        let normalizedMethod = method // Boundary user input is always untrusted and must be normalized before transport.
            .trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental edge whitespace so picker or text-based values behave predictably.
            .lowercased(with: Locale(identifier: "en_US_POSIX")) // Normalize case using a stable locale so supported values compare deterministically.

        guard normalizedMethod == "email" || normalizedMethod == "phone" else { // Only allow the two currently supported signup identifier paths.
            throw APIClientError.invalidInput(reason: "Unsupported signup method.") // Typed invalid-input error keeps presenter mapping deterministic.
        }

        let sanitizedEmail = sanitizeEmail(email) // Sanitize optional email once at the interactor boundary so networking receives normalized data.
        let sanitizedPhone = sanitizePhone(phone) // Sanitize optional phone once at the interactor boundary so networking receives normalized data.

        if normalizedMethod == "email" { // Email path requires a real email value and must not proceed with nil.
            guard let sanitizedEmail, sanitizedEmail.isEmpty == false else { // Ensure the required email exists after sanitization.
                throw APIClientError.invalidInput(reason: "Email is required.") // Fail fast before network when the flow is incomplete.
            }
        }

        if normalizedMethod == "phone" { // Phone path requires a real phone value and must not proceed with nil.
            guard let sanitizedPhone, sanitizedPhone.isEmpty == false else { // Ensure the required phone exists after sanitization.
                throw APIClientError.invalidInput(reason: "Phone is required.") // Fail fast before network when the flow is incomplete.
            }
        }

        let request = SignupStartRequestDTO(
            birthday: birthday, // Preserve birthday exactly because server-side age policy remains authoritative.
            method: normalizedMethod, // Send normalized supported signup method.
            email: sanitizedEmail, // Send normalized email when present.
            phone: sanitizedPhone // Send normalized phone when present.
        )

        do {
            let response = try await apiClient.startSignup(request) // Delegate the actual transport call to the API client so interactor stays business-logic focused.
            telemetry.signupDraftOperationSucceeded(
                operation: "signup_start",
                draftID: response.draftId,
                metadata: [
                    "method": normalizedMethod,
                    "verification_method": response.verificationMethod,
                    "next_step": response.nextStep,
                    "expires_at": response.expiresAt.ISO8601Format()
                ]
            )
            return response
        } catch {
            telemetry.signupDraftOperationFailed(operation: "signup_start", reason: "request_failed", metadata: ["method": normalizedMethod])
            throw error
        }
    }
}
