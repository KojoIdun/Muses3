import Vapor

// MARK: - MediaDTO
//
// Role in the system
// ------------------
// Defines the wire contract for the POST /media/presigned-upload endpoint.
//
// Request  → PresignedUploadRequestDTO  (iOS sends this to ask for an upload URL)
// Response → PresignedUploadResponseDTO (server returns the S3 presigned PUT URL + key)
//
// The iOS client workflow:
//   1. POST /media/presigned-upload { purpose, contentType, draftId }
//   2. Receive { uploadURL, storageKey, contentType, expiresAt }
//   3. PUT <uploadURL> with the image binary (Content-Type must match)
//   4. POST /auth/signup/profile-photo { draftId, profilePhotoUploadKey: storageKey }
//
// Adding a new upload purpose in the future
// -----------------------------------------
// Add a case to MediaService.Purpose (MediaService.swift) and a key-path convention
// comment to AppConfig.Storage. No changes required to these DTOs.

// MARK: - Request

/// Sent by the iOS client to request a presigned S3 upload URL.
///
/// `purpose` scopes the upload and determines the S3 key path prefix.
/// `contentType` is embedded in the presigned URL signature so the client
/// cannot swap the MIME type when it performs the actual PUT.
struct PresignedUploadRequestDTO: Content {

    /// What the uploaded media is for. Accepted values are defined by MediaService.Purpose.
    /// Rejecting unknown purposes prevents clients from uploading to arbitrary path prefixes.
    let purpose: String

    /// MIME type of the file being uploaded (e.g. "image/jpeg").
    /// Must match the Content-Type header the client sends to S3.
    let contentType: String

    /// Signup draft ID — required when purpose is "profile-photo" (unauthenticated signup flow).
    /// For post-signup authenticated uploads, draftId will be nil and the user's JWT sub is used.
    let draftId: UUID?
}

// MARK: - Response

/// Returned to the iOS client after the server generates a presigned S3 upload URL.
///
/// The client should:
///   1. PUT the file binary to `uploadURL` with header `Content-Type: <contentType>`.
///   2. Store `storageKey` and submit it to the relevant backend endpoint
///      (e.g. POST /auth/signup/profile-photo).
struct PresignedUploadResponseDTO: Content {

    /// The presigned S3 PUT URL. Valid only until `expiresAt`.
    /// The client must NOT share or log this URL — it grants temporary write access to S3.
    let uploadURL: String

    /// The S3 object key for the uploaded file (e.g. "profile-photos/draft-<uuid>/<uuid>.jpg").
    /// This is what the client must send back to the backend endpoint that records the media.
    let storageKey: String

    /// MIME type echoed back so the client knows exactly which Content-Type header to send to S3.
    let contentType: String

    /// UTC timestamp after which the `uploadURL` is no longer valid.
    /// The client should upload before this time or request a new URL.
    let expiresAt: Date
}
