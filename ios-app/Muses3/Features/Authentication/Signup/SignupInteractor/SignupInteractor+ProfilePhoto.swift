import Foundation
import UIKit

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
                metadata: SignupTelemetryMetadata.profilePhoto(from: response)
            )
            return response
        } catch {
            telemetry.signupDraftOperationFailed(operation: "signup_profile_photo", draftID: draftId, reason: "request_failed")
            throw error
        }
    }

    /// Runs the full profile-photo upload pipeline:
    ///   1. POST /media/presigned-upload → receive S3 presigned PUT URL + storage key.
    ///   2. PUT image bytes directly to S3 via MediaUploadService (no backend involvement).
    ///   3. POST /auth/signup/profile-photo with the storage key → advance draft to guidelines.
    ///
    /// If step 1 or 2 fail, the draft is NOT advanced and the presenter can retry.
    /// Step 3 also validates that the key belongs to this draft (server-side security check).
    func uploadAndRegisterProfilePhoto(
        draftId: UUID,
        image: UIImage
    ) async throws -> SignupProfilePhotoResponseDTO {
        telemetry.signupDraftOperationStarted(
            operation: "signup_profile_photo_upload",
            draftID: draftId,
            metadata: [:]
        )

        do {
            // Step 1: request a presigned S3 PUT URL from the backend.
            let presignedResponse = try await apiClient.requestPresignedUpload(
                purpose: MediaPurpose.profilePhoto,
                contentType: "image/jpeg",
                draftId: draftId
            )

            // Step 2: upload the image directly to S3 — no server involvement for the bytes.
            let uploadService = MediaUploadService()
            guard let presignedURL = URL(string: presignedResponse.uploadURL) else {
                throw MediaUploadError.uploadFailed(statusCode: -1)
            }
            try await uploadService.upload(
                image: image,
                to: presignedURL,
                contentType: presignedResponse.contentType
            )

            // Step 3: tell the backend which S3 key to associate with this draft.
            // The server validates the key format to confirm it belongs to this draftId.
            let response = try await submitSignupProfilePhoto(
                draftId: draftId,
                hasProfilePhoto: true,
                profilePhotoUploadKey: presignedResponse.storageKey
            )

            telemetry.signupDraftOperationSucceeded(
                operation: "signup_profile_photo_upload",
                draftID: draftId,
                metadata: ["storage_key": presignedResponse.storageKey]
            )

            return response
        } catch {
            telemetry.signupDraftOperationFailed(
                operation: "signup_profile_photo_upload",
                draftID: draftId,
                reason: "upload_failed"
            )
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
                metadata: SignupTelemetryMetadata.guidelines(from: response)
            )
            return response
        } catch {
            telemetry.signupDraftOperationFailed(operation: "signup_guidelines_accept", draftID: draftId, reason: "request_failed")
            throw error
        }
    }
}
