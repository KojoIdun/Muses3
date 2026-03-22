//
//  VaporAPIClient+Verification.swift
//  Muses
//
//  Created by Kojo  on 3/10/26.
//  Verification-specific APIClient behavior for the concrete Vapor transport client.
//
//  This file exists so:
//  - VaporAPIClient.swift can stop growing as one giant endpoint file,
//  - verification behavior stays grouped by endpoint family,
//  - public API surface remains unchanged for all current callers.
//
//  Important:
//  - this file does not introduce a new client type,
//  - this file extends the existing VaporAPIClient type,
//  - existing referencers should keep calling the same method names.
//

import Foundation // Needed for UUID, JSON encoding/decoding helpers, and async networking support.

extension VaporAPIClient { // Extend the existing concrete client so public call sites do not need to change.

    // MARK: - Existing User Verification

    func confirmVerification(
        userID: UUID, // User identity used by the backend to resolve which verification record should be checked.
        code: String, // Raw verification code typed by the user.
        type: String // Verification channel such as email or phone.
    ) async throws -> LoginResponseDTO { // Confirms verification and returns the authenticated session payload when successful.

        let sanitizedCode = code.trimmingCharacters(in: .whitespacesAndNewlines) // Trim accidental outer whitespace so pasted OTP values behave predictably.
        let sanitizedType = sanitizeVerificationType(type) // Normalize the verification channel so client and server use the same canonical value.

        guard sanitizedCode.isEmpty == false else { // Reject empty codes before any network activity.
            throw APIClientError.invalidInput(reason: "Verification code is required.") // Typed invalid-input error keeps caller behavior deterministic.
        }

        guard sanitizedType.isEmpty == false else { // Reject unsupported or empty verification types before any network activity.
            throw APIClientError.invalidInput(reason: "Verification type is required.") // Typed invalid-input error keeps caller behavior deterministic.
        }

        let requestBody = VerifyCodeDTO(
            userId: userID, // Preserve authoritative user identity for the backend verification lookup.
            code: sanitizedCode, // Send trimmed code so transport payload matches client-side expectations.
            type: sanitizedType // Send normalized verification type so the backend checks the correct challenge bucket.
        )

        return try await sendJSONRequest(
            pathComponents: ["auth", "verify"], // Exact backend route for existing-user verification.
            method: "POST", // Verification mutates auth state and therefore must be POST.
            body: requestBody, // Encode the verification DTO as the outbound JSON body.
            requiresAuthorization: false, // Verification occurs before authenticated session establishment.
            responseType: LoginResponseDTO.self, // Successful verification returns the authenticated session payload.
            decodingFailureReason: "Unexpected response format from /auth/verify." // Loud failure message helps catch DTO drift quickly during development.
        )
    }

    func resendVerification(
        userID: UUID, // User identity used by the backend to resolve which verification code should be reissued.
        type: String // Verification channel such as email or phone.
    ) async throws -> VerificationResponseDTO { // Requests a fresh verification challenge and returns server-authored cooldown/expiry timing.

        let sanitizedType = sanitizeVerificationType(type) // Normalize the verification channel so client and server use the same canonical value.

        guard sanitizedType.isEmpty == false else { // Reject unsupported or empty verification types before any network activity.
            throw APIClientError.invalidInput(reason: "Verification type is required.") // Typed invalid-input error keeps caller behavior deterministic.
        }

        let requestBody = ResendVerificationDTO(
            userId: userID, // Preserve authoritative user identity for the backend resend lookup.
            type: sanitizedType // Send normalized verification type so the backend refreshes the correct challenge bucket.
        )

        return try await sendJSONRequest(
            pathComponents: ["auth", "resend"], // Exact backend route for existing-user verification resend.
            method: "POST", // Resend creates a fresh challenge and therefore must be POST.
            body: requestBody, // Encode the resend DTO as the outbound JSON body.
            requiresAuthorization: false, // Resend occurs before authenticated session establishment.
            responseType: VerificationResponseDTO.self, // Successful resend returns authoritative cooldown/expiry timing.
            decodingFailureReason: "Unexpected response format from /auth/resend." // Loud failure message helps catch DTO drift quickly during development.
        )
    }
}
