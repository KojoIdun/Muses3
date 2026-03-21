import Foundation

extension SignupInteractor {

    func submitSignupProfilePhoto(
        draftId: UUID,
        hasProfilePhoto: Bool,
        profilePhotoUploadKey: String?
    ) async throws -> SignupProfilePhotoResponseDTO {
        telemetry.signupDraftOperationStarted(
            operation: "signup_profile_photo",
            draftID: draftId,
            metadata: ["has_profile_photo": String(hasProfilePhoto)]
        )

        let request = SignupProfilePhotoRequestDTO(
            draftId: draftId,
            hasProfilePhoto: hasProfilePhoto,
            profilePhotoUploadKey: profilePhotoUploadKey
        )

        do {
            let response = try await apiClient.submitSignupProfilePhoto(request)
            telemetry.signupDraftOperationSucceeded(
                operation: "signup_profile_photo",
                draftID: draftId,
                metadata: [
                    "has_profile_photo": String(hasProfilePhoto),
                    "next_step": response.nextStep,
                    "profile_photo_upload_key_present": String(response.profilePhotoUploadKey?.isEmpty == false)
                ]
            )
            return response
        } catch {
            telemetry.signupDraftOperationFailed(operation: "signup_profile_photo", draftID: draftId, reason: "request_failed")
            throw error
        }
    }

    func acceptSignupGuidelines(
        draftId: UUID,
        hasAcceptedTCPP: Bool,
        guidelinesVersion: String
    ) async throws -> SignupGuidelinesAcceptResponseDTO {
        telemetry.signupDraftOperationStarted(
            operation: "signup_guidelines_accept",
            draftID: draftId,
            metadata: ["guidelines_version": guidelinesVersion]
        )

        let request = SignupGuidelinesAcceptRequestDTO(
            draftId: draftId,
            hasAcceptedTCPP: hasAcceptedTCPP,
            guidelinesVersion: guidelinesVersion
        )

        do {
            let response = try await apiClient.acceptSignupGuidelines(request)
            telemetry.signupDraftOperationSucceeded(
                operation: "signup_guidelines_accept",
                draftID: draftId,
                metadata: [
                    "guidelines_version": response.guidelinesVersionAccepted,
                    "next_step": response.nextStep,
                    "user_id": response.userId.uuidString
                ]
            )
            return response
        } catch {
            telemetry.signupDraftOperationFailed(operation: "signup_guidelines_accept", draftID: draftId, reason: "request_failed")
            throw error
        }
    }
}
