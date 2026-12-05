//
//  VaporAPIClient+SignupUsername.swift
//  Muses3
//
//  Created by Kojo  on 3/10/26.
//
//  Signup-username APIClient behavior for the concrete Vapor transport client.
//
//  This file exists so:
//  - VaporAPIClient.swift can stop growing as one giant endpoint file,
//  - signup-username behavior stays grouped by endpoint family,
//  - public API surface remains unchanged for all current callers.
//
//  Important:
//  - this file does not introduce a new client type,
//  - this file extends the existing VaporAPIClient type,
//  - existing referencers should keep calling the same method names.
//

import Foundation // Needed for UUID, JSON encoding/decoding helpers, and async networking support.

extension VaporAPIClient { // Extend the existing concrete client so public call sites do not need to change.

    // MARK: - Signup Username

    func checkSignupUsername(
        _ request: SignupUsernameCheckRequestDTO // Raw signup-username request DTO received from higher layers.
    ) async throws -> SignupUsernameCheckResponseDTO { // Checks username availability for the current signup draft and returns typed availability metadata.

        let sanitizedUsername = sanitizeUsername(request.username) // Normalize username before transport so client and server compare the same canonical value.

        guard sanitizedUsername.isEmpty == false else { // Reject empty usernames before any network activity.
            throw APIClientError.invalidInput(reason: "Username is required.") // Typed invalid-input error keeps caller behavior deterministic.
        }

        let requestBody = SignupUsernameCheckRequestDTO(
            draftId: request.draftId, // Preserve authoritative draft identity so the backend can scope username reservation correctly.
            username: sanitizedUsername // Send normalized username so transport payload matches client-side validation expectations.
        )

        return try await sendJSONRequest(
            pathComponents: ["auth", "signup", "username", "check"], // Exact backend route for signup username availability and reservation.
            method: "POST", // Username check reserves state for the draft and therefore must be POST.
            body: requestBody, // Encode the username-check DTO as the outbound JSON body.
            requiresAuthorization: false, // Signup username check happens before authenticated session establishment.
            signupDraftID: requestBody.draftId,
            responseType: SignupUsernameCheckResponseDTO.self, // Successful username check returns typed availability and next-step metadata.
            decodingFailureReason: "Unexpected response format from /auth/signup/username/check." // Loud failure message helps catch DTO drift quickly during development.
        )
    }
}
