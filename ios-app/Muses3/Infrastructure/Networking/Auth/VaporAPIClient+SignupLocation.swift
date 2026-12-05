import Foundation // Needed for DTO transport and string sanitization helpers.

extension VaporAPIClient { // Extend existing concrete client so call sites remain unchanged.

    // MARK: - Signup Location

    func submitSignupLocation(
        _ request: SignupLocationRequestDTO
    ) async throws -> SignupLocationResponseDTO {

        let requestBody = SignupLocationRequestDTO(
            draftId: request.draftId,
            locationPermissionGranted: request.locationPermissionGranted,
            countryCode: sanitizeLocationCode(request.countryCode),
            regionCode: sanitizeLocationText(request.regionCode),
            city: sanitizeLocationText(request.city)
        )

        return try await sendJSONRequest(
            pathComponents: ["auth", "signup", "location"],
            method: "POST",
            body: requestBody,
            requiresAuthorization: false,
            signupDraftID: requestBody.draftId,
            responseType: SignupLocationResponseDTO.self,
            decodingFailureReason: "Unexpected response format from /auth/signup/location."
        )
    }

    // MARK: - Helpers

    private func sanitizeLocationCode(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty == false else { return nil }
        let lettersOnly = trimmed.unicodeScalars.filter { CharacterSet.letters.contains($0) }
        let normalized = String(String.UnicodeScalarView(lettersOnly)).uppercased(with: Locale(identifier: "en_US_POSIX"))
        guard normalized.isEmpty == false else { return nil }
        return String(normalized.prefix(3))
    }

    private func sanitizeLocationText(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty == false else { return nil }

        let filteredScalars = trimmed.unicodeScalars.filter { scalar in
            CharacterSet.controlCharacters.contains(scalar) == false
        }

        let cleaned = String(String.UnicodeScalarView(filteredScalars))
        let collapsed = cleaned.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        let bounded = String(collapsed.prefix(80))
        return bounded.isEmpty ? nil : bounded
    }
}
