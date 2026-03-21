//
//  SignupInteractor+Verification.swift
//  Muses3
//
//  Created by Kojo  on 3/10/26.

//  Verification-step business logic for the shared signup interactor.
//
//  This file exists so:
//  - SignupInteractor.swift can stop growing as one giant multi-step file,
//  - signup verification logic stays grouped by step,
//  - public API surface remains unchanged for all current callers.
//
//  Important:
//  - this file does not introduce a new interactor type,
//  - this file extends the existing SignupInteractor type,
//  - existing referencers should keep calling the same method names.
//

import Foundation // Needed for UUID and String sanitization used by signup verification requests.

extension SignupInteractor { // Extend the existing concrete interactor so public call sites do not need to change.

    // MARK: - Signup Verification

    func verifySignupCode(
        draftId: UUID, // Draft identity used by the backend to resolve which signup challenge should be verified.
        code: String, // Raw verification code typed by the user.
        type: String // Verification channel such as email or phone.
    ) async throws -> SignupVerifyCodeResponseDTO { // Verifies the draft-bound signup code after boundary sanitization.
        telemetry.verificationRequested(flow: "signup", operation: "verify_signup_code", channel: type, draftID: draftId)

        let sanitizedCode = code.trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental outer whitespace so pasted codes behave predictably.
        let sanitizedType = type // Normalize verification type once at the interactor boundary so networking receives canonical values.
            .trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental edge whitespace from picker or flow-derived values.
            .lowercased(with: Locale(identifier: "en_US_POSIX")) // Normalize case using a stable locale so supported values compare deterministically.

        guard sanitizedCode.isEmpty == false else { // Empty verification codes should never hit the network.
            throw APIClientError.invalidInput(reason: "Verification code is required.") // Typed invalid-input error keeps presenter mapping deterministic.
        }

        guard sanitizedType == "email" || sanitizedType == "phone" else { // Only allow the currently supported verification channels.
            throw APIClientError.invalidInput(reason: "Verification type is invalid.") // Fail fast before network when flow context is corrupt.
        }

        let request = SignupVerifyCodeDTO(
            draftId: draftId, // Preserve authoritative draft identity for backend lookup.
            code: sanitizedCode, // Send trimmed verification code.
            type: sanitizedType // Send normalized verification channel.
        )

        do {
            let response = try await apiClient.confirmSignupVerification(request) // Delegate transport to the API client so the interactor stays business-logic focused.
            telemetry.verificationRequestSucceeded(
                flow: "signup",
                operation: "verify_signup_code",
                channel: sanitizedType,
                draftID: draftId,
                metadata: [
                    "identifier_verified": String(response.identifierVerified),
                    "next_step": response.nextStep
                ]
            )
            return response
        } catch {
            telemetry.verificationRequestFailed(flow: "signup", operation: "verify_signup_code", channel: sanitizedType, reason: "request_failed", draftID: draftId)
            throw error
        }
    }

    func resendSignupVerificationCode(
        draftId: UUID, // Draft identity used by the backend to resolve which signup challenge should be reissued.
        type: String // Verification channel such as email or phone.
    ) async throws -> SignupResendCodeResponseDTO { // Requests a fresh signup verification challenge after boundary sanitization.
        telemetry.verificationRequested(flow: "signup", operation: "resend_signup_code", channel: type, draftID: draftId)

        let sanitizedType = type // Normalize verification type once at the interactor boundary so networking receives canonical values.
            .trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental edge whitespace from picker or flow-derived values.
            .lowercased(with: Locale(identifier: "en_US_POSIX")) // Normalize case using a stable locale so supported values compare deterministically.

        guard sanitizedType == "email" || sanitizedType == "phone" else { // Only allow the currently supported verification channels.
            throw APIClientError.invalidInput(reason: "Verification type is invalid.") // Fail fast before network when flow context is corrupt.
        }

        let request = SignupResendCodeRequestDTO(
            draftId: draftId, // Preserve authoritative draft identity for backend lookup.
            type: sanitizedType // Send normalized verification channel.
        )

        do {
            let response = try await apiClient.resendSignupVerificationCode(request) // Delegate transport to the API client so the interactor stays business-logic focused.
            telemetry.verificationRequestSucceeded(
                flow: "signup",
                operation: "resend_signup_code",
                channel: sanitizedType,
                draftID: draftId,
                metadata: [
                    "expires_at": response.expiresAt.ISO8601Format(),
                    "resend_available_at": response.resendAvailableAt.ISO8601Format()
                ]
            )
            return response
        } catch {
            telemetry.verificationRequestFailed(flow: "signup", operation: "resend_signup_code", channel: sanitizedType, reason: "request_failed", draftID: draftId)
            throw error
        }
    }
}
