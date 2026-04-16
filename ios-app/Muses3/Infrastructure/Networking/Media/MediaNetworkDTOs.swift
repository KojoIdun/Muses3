//
//  MediaNetworkDTOs.swift
//  Muses3
//
//  Role in the system
//  ------------------
//  Defines the wire contract between the iOS app and the backend's media endpoints.
//  These DTOs mirror the server-side PresignedUploadRequestDTO / PresignedUploadResponseDTO
//  exactly — if the server contract changes, update both files together.
//
//  Upload flow:
//    1. iOS calls POST /media/presigned-upload with PresignedUploadRequestDTO.
//    2. Server validates and returns PresignedUploadResponseDTO.
//    3. iOS calls MediaUploadService.upload(image:to:contentType:) using the returned uploadURL.
//    4. iOS stores storageKey and submits it to the relevant backend endpoint
//       (e.g. POST /auth/signup/profile-photo { profilePhotoUploadKey: storageKey }).
//
//  Adding a new upload purpose in the future
//  ------------------------------------------
//  Add a case to MediaPurpose below and pass it as the `purpose` string.
//  No changes required to VaporAPIClient+Media.swift or MediaUploadService.swift.
//

import Foundation

// MARK: - MediaPurpose

/// Semantic intent of an upload. Sent as a plain String in PresignedUploadRequestDTO
/// to keep the DTO Codable without requiring enums to round-trip through the wire.
/// The server validates the value against its own whitelist.
enum MediaPurpose {
    /// Profile photo uploaded during the signup flow (requires draftId).
    static let profilePhoto = "profile-photo"

    // Future purposes:
    // static let postImage = "post-image"
    // static let storyMedia = "story-media"
}

// MARK: - PresignedUploadRequestDTO

/// Sent to POST /media/presigned-upload to request a presigned S3 upload URL.
struct PresignedUploadRequestDTO: Encodable {

    /// What the file is for. Must match a value known to the server's MediaService.Purpose whitelist.
    let purpose: String

    /// MIME type of the file being uploaded. Must match the Content-Type header sent to S3.
    let contentType: String

    /// Signup draft ID — required when purpose is "profile-photo" (unauthenticated signup flow).
    /// Nil for authenticated post-signup uploads (future).
    let draftId: UUID?
}

// MARK: - PresignedUploadResponseDTO

/// Returned by POST /media/presigned-upload.
/// Contains everything the client needs to upload the file and register the result.
struct PresignedUploadResponseDTO: Decodable {

    /// The presigned S3 PUT URL. Valid until `expiresAt`.
    /// The client must NOT log or persist this URL — it grants temporary write access to S3.
    let uploadURL: String

    /// The S3 object key assigned by the server (e.g. "profile-photos/draft-<uuid>/<uuid>.jpg").
    /// Submit this to the backend after the upload succeeds
    /// (e.g. POST /auth/signup/profile-photo { profilePhotoUploadKey: storageKey }).
    let storageKey: String

    /// MIME type echoed back. Use this as the Content-Type header when PUTting to `uploadURL`.
    let contentType: String

    /// UTC timestamp after which `uploadURL` is no longer valid. Request a new URL if uploading
    /// after this time.
    let expiresAt: Date
}
