import Foundation

extension SignupInteractor {

    func submitSignupProfilePhoto(
        draftId: UUID,
        hasProfilePhoto: Bool,
        profilePhotoUploadKey: String?
    ) async throws -> SignupProfilePhotoResponseDTO {

        let request = SignupProfilePhotoRequestDTO(
            draftId: draftId,
            hasProfilePhoto: hasProfilePhoto,
            profilePhotoUploadKey: profilePhotoUploadKey
        )

        return try await apiClient.submitSignupProfilePhoto(request)
    }

    func acceptSignupGuidelines(
        draftId: UUID,
        hasAcceptedTCPP: Bool,
        guidelinesVersion: String
    ) async throws -> SignupGuidelinesAcceptResponseDTO {

        let request = SignupGuidelinesAcceptRequestDTO(
            draftId: draftId,
            hasAcceptedTCPP: hasAcceptedTCPP,
            guidelinesVersion: guidelinesVersion
        )

        return try await apiClient.acceptSignupGuidelines(request)
    }
}
