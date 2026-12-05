//
//  VaporAPIClient+Media.swift
//  Muses3
//
//  Role in the system
//  ------------------
//  Implements the APIClient media methods on VaporAPIClient. This is the only file
//  that knows the exact HTTP shape of the POST /media/presigned-upload endpoint.
//
//  Pattern:
//    This file follows the same extension-per-endpoint-family pattern as other
//    VaporAPIClient+<Feature>.swift files. One extension per feature family keeps
//    the concrete client manageable as the API surface grows.
//
//  Relationship to MediaUploadService.swift:
//    This file handles talking to the app backend (our Vapor server).
//    MediaUploadService.swift handles talking to S3 directly.
//    They are intentionally separate because their targets are different.

import Foundation

extension VaporAPIClient {

    /// Requests a presigned S3 upload URL from the backend.
    ///
    /// Endpoint: POST /media/presigned-upload
    ///
    /// The client should then:
    ///   1. Call MediaUploadService.upload(image:to:contentType:) with the returned URL.
    ///   2. Submit `storageKey` to the relevant backend endpoint.
    ///
    /// No authorization header is sent — this endpoint is public because it is called
    /// during the signup flow before the user has an account.
    func requestPresignedUpload(
        purpose: String,
        contentType: String,
        draftId: UUID?
    ) async throws -> PresignedUploadResponseDTO {
        let body = PresignedUploadRequestDTO(
            purpose: purpose,
            contentType: contentType,
            draftId: draftId
        )

        return try await sendJSONRequest(
            pathComponents: ["media", "presigned-upload"],
            method: "POST",
            body: body,
            requiresAuthorization: false,
            signupDraftID: body.draftId,
            responseType: PresignedUploadResponseDTO.self,
            decodingFailureReason: "Unexpected response format from /media/presigned-upload."
        )
    }
}
