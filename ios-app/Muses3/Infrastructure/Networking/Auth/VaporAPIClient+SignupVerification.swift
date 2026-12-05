//
//  VaporAPIClient+SignupVerification.swift
//  Muses3
//
//  Created by Kojo  on 3/10/26.
//
//  Signup-verification APIClient behavior for the concrete Vapor transport client.
//
//  This file exists so:
//  - VaporAPIClient.swift can stop growing as one giant endpoint file,
//  - signup-verification behavior stays grouped by endpoint family,
//  - public API surface remains unchanged for all current callers.
//
//  Important:
//  - this file does not introduce a new client type,
//  - this file extends the existing VaporAPIClient type,
//  - existing referencers should keep calling the same method names.
//

import Foundation // Needed for UUID, JSON encoding/decoding helpers, and async networking support.

extension VaporAPIClient { // Extend the existing concrete client so public call sites do not need to change.

    // MARK: - Signup Verification

    func confirmSignupVerification(
        _ request: SignupVerifyCodeDTO // Raw signup-verification request DTO received from higher layers.
    ) async throws -> SignupVerifyCodeResponseDTO { // Confirms the draft-bound verification code and returns typed next-step metadata.

        let sanitizedCode = request.code.trimmingCharacters(in: .whitespacesAndNewlines) // Trim accidental outer whitespace so pasted OTP values behave predictably.
        let sanitizedType = sanitizeVerificationType(request.type) // Normalize the verification channel so client and server use the same canonical value.

        guard sanitizedCode.isEmpty == false else { // Reject empty codes before any network activity.
            throw APIClientError.invalidInput(reason: "Verification code is required.") // Typed invalid-input error keeps caller behavior deterministic.
        }

        guard sanitizedType.isEmpty == false else { // Reject unsupported or empty verification types before any network activity.
            throw APIClientError.invalidInput(reason: "Verification type is required.") // Typed invalid-input error keeps caller behavior deterministic.
        }

        let requestBody = SignupVerifyCodeDTO(
            draftId: request.draftId, // Preserve authoritative draft identity so the backend can resolve the correct signup draft challenge.
            code: sanitizedCode, // Send trimmed code so transport payload matches client-side expectations.
            type: sanitizedType // Send normalized verification type so the backend checks the correct signup challenge bucket.
        )

        return try await sendJSONRequest(
            pathComponents: ["auth", "signup", "verify"], // Exact backend route for signup draft verification.
            method: "POST", // Verification mutates signup draft state and therefore must be POST.
            body: requestBody, // Encode the signup-verification DTO as the outbound JSON body.
            requiresAuthorization: false, // Signup verification happens before authenticated session establishment.
            signupDraftID: requestBody.draftId,
            responseType: SignupVerifyCodeResponseDTO.self, // Successful verification returns typed next-step metadata.
            decodingFailureReason: "Unexpected response format from /auth/signup/verify." // Loud failure message helps catch DTO drift quickly during development.
        )
    }

    func resendSignupVerificationCode(
        _ request: SignupResendCodeRequestDTO // Raw signup-resend request DTO received from higher layers.
    ) async throws -> SignupResendCodeResponseDTO { // Requests a fresh signup verification challenge and returns typed resend metadata.

        let sanitizedType = sanitizeVerificationType(request.type) // Normalize the verification channel so client and server use the same canonical value.

        guard sanitizedType.isEmpty == false else { // Reject unsupported or empty verification types before any network activity.
            throw APIClientError.invalidInput(reason: "Verification type is required.") // Typed invalid-input error keeps caller behavior deterministic.
        }

        let requestBody = SignupResendCodeRequestDTO(
            draftId: request.draftId, // Preserve authoritative draft identity so the backend can resolve which signup draft should receive a fresh challenge.
            type: sanitizedType // Send normalized verification type so the backend refreshes the correct signup challenge bucket.
        )

        return try await sendJSONRequest(
            pathComponents: ["auth", "signup", "resend"], // Exact backend route for signup verification resend.
            method: "POST", // Resend creates a fresh challenge and therefore must be POST.
            body: requestBody, // Encode the signup-resend DTO as the outbound JSON body.
            requiresAuthorization: false, // Signup resend happens before authenticated session establishment.
            signupDraftID: requestBody.draftId,
            responseType: SignupResendCodeResponseDTO.self, // Successful resend returns typed cooldown and state metadata.
            decodingFailureReason: "Unexpected response format from /auth/signup/resend." // Loud failure message helps catch DTO drift quickly during development.
        )
    }

    func moveSignupDraftBack(
        _ request: SignupBackRequestDTO
    ) async throws -> SignupBackResponseDTO {

        return try await sendJSONRequest(
            pathComponents: ["auth", "signup", "back"],
            method: "POST",
            body: request,
            requiresAuthorization: false,
            signupDraftID: request.draftId,
            responseType: SignupBackResponseDTO.self,
            decodingFailureReason: "Unexpected response format from /auth/signup/back."
        )
    }

}
