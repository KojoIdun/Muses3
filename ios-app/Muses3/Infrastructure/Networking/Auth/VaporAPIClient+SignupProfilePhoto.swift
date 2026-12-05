import Foundation

extension VaporAPIClient {

    func submitSignupProfilePhoto(
        _ request: SignupProfilePhotoRequestDTO
    ) async throws -> SignupProfilePhotoResponseDTO {

        let requestBody = SignupProfilePhotoRequestDTO(
            draftId: request.draftId,
            hasProfilePhoto: request.hasProfilePhoto,
            profilePhotoUploadKey: sanitizeUploadKey(request.profilePhotoUploadKey)
        )

        return try await sendJSONRequest(
            pathComponents: ["auth", "signup", "profile-photo"],
            method: "POST",
            body: requestBody,
            requiresAuthorization: false,
            signupDraftID: requestBody.draftId,
            responseType: SignupProfilePhotoResponseDTO.self,
            decodingFailureReason: "Unexpected response format from /auth/signup/profile-photo."
        )
    }

    private func sanitizeUploadKey(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty == false else { return nil }

        let filteredScalars = trimmed.unicodeScalars.filter { scalar in
            CharacterSet.controlCharacters.contains(scalar) == false
        }

        let cleaned = String(String.UnicodeScalarView(filteredScalars))
        let collapsed = cleaned.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        let bounded = String(collapsed.prefix(256))
        return bounded.isEmpty ? nil : bounded
    }
}
