//
//  VaporAPIClient+Login.swift
//  Muses3
//
//  Created by Kojo  on 3/10/26.

//  Login-specific APIClient behavior for the concrete Vapor transport client.
//
//  This file exists so:
//  - VaporAPIClient.swift can stop growing as one giant endpoint file,
//  - login behavior stays grouped by endpoint family,
//  - public API surface remains unchanged for all current callers.
//
//  Important:
//  - this file does not introduce a new client type,
//  - this file extends the existing VaporAPIClient type,
//  - existing referencers should keep calling the same method names.
//

import Foundation // Needed for UUID, JSON encoding/decoding helpers, and async networking support.

extension VaporAPIClient { // Extend the existing concrete client so public call sites do not need to change.

    // MARK: - Login

    func authenticate(
        _ request: LoginRequestDTO // Raw login request DTO received from higher layers.
    ) async throws -> LoginResponseDTO { // Performs login against the backend and returns the typed authenticated session response.

        let sanitizedUsername = sanitizeUsername(request.username) // Normalize username before transport so client and server compare the same canonical value.
        let sanitizedPassword = sanitizePassword(request.password) // Keep password sanitization minimal while trimming accidental outer whitespace.

        guard sanitizedUsername.isEmpty == false else { // Reject empty usernames before any network activity.
            throw APIClientError.invalidInput(reason: "Username is required.") // Typed invalid-input error keeps caller behavior deterministic.
        }

        guard sanitizedPassword.isEmpty == false else { // Reject empty passwords before any network activity.
            throw APIClientError.invalidInput(reason: "Password is required.") // Typed invalid-input error keeps caller behavior deterministic.
        }

        let requestBody = LoginRequestDTO(
            username: sanitizedUsername, // Send normalized username so transport payload matches client-side validation expectations.
            password: sanitizedPassword // Send minimally sanitized password so the server remains the final policy authority.
        )

        return try await sendJSONRequest(
            pathComponents: ["auth", "login"], // Exact backend route for the login endpoint.
            method: "POST", // Login mutates session state and therefore must be POST.
            body: requestBody, // Encode the login DTO as the outbound JSON body.
            requiresAuthorization: false, // Login happens before a token exists, so auth header must not be attached.
            responseType: LoginResponseDTO.self, // Successful login returns the typed authenticated session payload.
            decodingFailureReason: "Unexpected response format from /auth/login." // Loud failure message helps catch DTO drift quickly during development.
        )
    }
}
