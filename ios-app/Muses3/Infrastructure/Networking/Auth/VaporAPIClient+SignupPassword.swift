//
//  VaporAPIClient+SignupPassword.swift
//  Muses3
//
//  Created by Kojo  on 3/10/26.
//  Signup-password APIClient behavior for the concrete Vapor transport client.
//
//  This file exists so:
//  - VaporAPIClient.swift can stop growing as one giant endpoint file,
//  - signup-password behavior stays grouped by endpoint family,
//  - public API surface remains unchanged for all current callers.
//
//  Important:
//  - this file does not introduce a new client type,
//  - this file extends the existing VaporAPIClient type,
//  - existing referencers should keep calling the same method names.
//

import Foundation // Needed for UUID, JSON encoding/decoding helpers, and async networking support.

extension VaporAPIClient { // Extend the existing concrete client so public call sites do not need to change.

    // MARK: - Signup Password

    func submitSignupPassword(
        _ request: SignupPasswordRequestDTO // Raw signup-password request DTO received from higher layers.
    ) async throws -> SignupPasswordResponseDTO { // Submits a password for the current signup draft and returns typed next-step metadata.

        let sanitizedPassword = sanitizePassword(request.password) // Keep password sanitization minimal while trimming accidental outer whitespace.

        guard sanitizedPassword.isEmpty == false else { // Reject empty passwords before any network activity.
            throw APIClientError.invalidInput(reason: "Password is required.") // Typed invalid-input error keeps caller behavior deterministic.
        }

        let requestBody = SignupPasswordRequestDTO(
            draftId: request.draftId, // Preserve authoritative draft identity so the backend can attach the password to the correct signup draft.
            password: sanitizedPassword // Send minimally sanitized password so the server remains the final policy authority.
        )

        return try await sendJSONRequest(
            pathComponents: ["auth", "signup", "password"], // Exact backend route for signup password submission.
            method: "POST", // Password submission mutates draft state and therefore must be POST.
            body: requestBody, // Encode the signup-password DTO as the outbound JSON body.
            requiresAuthorization: false, // Signup password submission happens before authenticated session establishment.
            signupDraftID: requestBody.draftId,
            responseType: SignupPasswordResponseDTO.self, // Successful password submission returns typed next-step metadata.
            decodingFailureReason: "Unexpected response format from /auth/signup/password." // Loud failure message helps catch DTO drift quickly during development.
        )
    }
}
