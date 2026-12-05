//
//  VaporAPIClient+SignupDisplayName.swift
//  Muses3
//
//  Created by Kojo on 3/10/26.
//
//  Signup-display-name APIClient behavior for the concrete Vapor transport client.
//
//  This file exists so:
//  - VaporAPIClient.swift can stop growing as one giant endpoint file,
//  - signup-display-name behavior stays grouped by endpoint family,
//  - public API surface remains unchanged for all current callers.
//

import Foundation // Needed for UUID, string sanitization, JSON encoding/decoding helpers, and async networking support.

extension VaporAPIClient { // Extend the existing concrete client so public call sites do not need to change.

    // MARK: - Signup Display Name

    func submitSignupDisplayName(
        _ request: SignupDisplayNameRequestDTO // Raw signup-display-name request DTO received from higher layers.
    ) async throws -> SignupDisplayNameResponseDTO { // Submits the display name for the current signup draft and returns typed next-step metadata.

        let sanitizedDisplayName = sanitizeSignupDisplayName(request.displayName) // Normalize display name before transport so client and server compare the same canonical value.

        guard sanitizedDisplayName.isEmpty == false else { // Reject empty display names before any network activity.
            throw APIClientError.invalidInput(reason: "Display name is required.") // Typed invalid-input error keeps caller behavior deterministic.
        }

        let requestBody = SignupDisplayNameRequestDTO(
            draftId: request.draftId, // Preserve authoritative draft identity so the backend can scope the mutation correctly.
            displayName: sanitizedDisplayName // Send normalized display name so the transport payload matches client-side expectations.
        )

        return try await sendJSONRequest(
            pathComponents: ["auth", "signup", "display-name"], // Exact backend route for signup display-name submission.
            method: "POST", // Display-name submission mutates signup draft state and therefore must be POST.
            body: requestBody, // Encode the signup-display-name DTO as the outbound JSON body.
            requiresAuthorization: false, // Signup display-name submission happens before authenticated session establishment.
            signupDraftID: requestBody.draftId,
            responseType: SignupDisplayNameResponseDTO.self, // Successful submission returns typed accepted-value and next-step metadata.
            decodingFailureReason: "Unexpected response format from /auth/signup/display-name." // Loud failure message helps catch DTO drift quickly during development.
        )
    }

    // MARK: - Helpers

    private func sanitizeSignupDisplayName(
        _ rawValue: String // Raw display-name value received from the presenter/interactor layer.
    ) -> String { // Normalizes display-name input before it leaves the client transport boundary.

        let trimmed = rawValue // Begin with raw boundary input because every client-entered character must be treated as untrusted.
            .trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental outer whitespace so pasted display names behave predictably.

        let filteredScalars = trimmed.unicodeScalars.filter { scalar in // Scalar-level filtering prevents invisible control characters from crossing the network boundary.
            CharacterSet.controlCharacters.contains(scalar) == false // Reject control characters because they can create rendering, storage, and debugging issues.
        }

        let filtered = String(String.UnicodeScalarView(filteredScalars)) // Rebuild the string after removing disallowed scalars so the payload stays clean.
        let collapsed = filtered.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression) // Collapse repeated internal whitespace so transport stays consistent with local display-name rules.

        return String(collapsed.prefix(AuthInputPolicy.DisplayName.maximumLength)) // Cap at policy-defined maximum so oversized payloads never leave the client boundary.
    }
}
