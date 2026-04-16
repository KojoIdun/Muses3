import Foundation

// MARK: - Media domain model
//
// Role in the system
// ------------------
// This file is the single source of truth for media-related domain concepts shared
// across the backend. It defines:
//   • Purpose — the intent of an upload (determines key path prefix and validation rules)
//   • AllowedContentType — the whitelist of MIME types the server accepts
//   • Key path generation — the function that builds the S3 object key for a given purpose
//
// There is intentionally NO database table here today. Profile photos are referenced by a
// plain String key on the users table (users.profile_photo_key). A dedicated media table
// should be added when the app needs media lifecycle tracking (upload status, multiple
// photos per user, orphan cleanup). When that happens, this file is where you would add
// the Fluent model — other files reference this file for domain concepts, so the migration
// will be well-contained.
//
// How to add a new upload purpose
// --------------------------------
//   1. Add a case to Purpose below with a path prefix comment.
//   2. Add the corresponding key-path convention to AppConfig.Storage.
//   3. The rest of the upload/download pipeline picks up the new purpose automatically.

// MARK: - Purpose

/// The semantic intent of a media upload.
///
/// Each purpose maps to a specific S3 key path prefix and may carry
/// different validation rules (e.g. max file size, content type restrictions).
enum MediaPurpose: String, CaseIterable {

    /// Profile photo uploaded during the signup flow or by an authenticated user later.
    /// Key path: profile-photos/draft-<draftId>/<uuid>.jpg (signup)
    ///           profile-photos/user-<userId>/<uuid>.jpg   (post-signup, future)
    case profilePhoto = "profile-photo"

    // Future purposes — add cases here as the app grows:
    // case postImage = "post-image"
    // case storyMedia = "story-media"
    // case brandAsset = "brand-asset"

    /// Validates that the provided raw string is a recognized purpose.
    static func from(_ raw: String) -> MediaPurpose? {
        allCases.first { $0.rawValue == raw }
    }

    /// The S3 key path prefix for objects of this purpose.
    /// All object keys must begin with this prefix — MediaService enforces this at upload time
    /// and SignupProfilePhotoService validates it when the client sends the key back.
    var keyPrefix: String {
        switch self {
        case .profilePhoto: return "profile-photos"
        }
    }
}

// MARK: - Allowed content types

/// MIME types the server accepts for media uploads.
///
/// Any content type NOT in this list will be rejected by MediaService.generatePresignedUpload
/// before a presigned URL is issued. This prevents clients from storing arbitrary file types
/// in the bucket.
enum MediaContentType: String, CaseIterable {
    case jpeg = "image/jpeg"
    case png  = "image/png"
    case webp = "image/webp"
    case heic = "image/heic"

    /// Validates that the provided raw content type string is on the allowlist.
    static func isAllowed(_ raw: String) -> Bool {
        allCases.contains { $0.rawValue == raw.lowercased() }
    }

    /// Canonical file extension for a content type.
    /// Used when generating the S3 key so that objects have correct extensions.
    var fileExtension: String {
        switch self {
        case .jpeg: return "jpg"
        case .png:  return "png"
        case .webp: return "webp"
        case .heic: return "heic"
        }
    }
}

// MARK: - Key generation

/// Namespace for S3 object key construction helpers.
///
/// Key generation is centralized here so the format is consistent across upload, validation,
/// and future cleanup/deletion code. The format is:
///
///   <purpose-prefix>/<scope-segment>/<random-uuid>.<ext>
///
/// The scope segment ties the object to a specific identity (draft or user) which
/// makes ownership clear during audits and cleanup.
enum MediaKeyBuilder {

    /// Builds the S3 object key for a signup-time profile photo.
    ///
    /// Format: profile-photos/draft-<draftId>/<uuid>.<ext>
    ///
    /// The draftId in the key allows the server to verify the key belongs to the
    /// correct draft when the client sends it back in POST /auth/signup/profile-photo.
    static func profilePhotoKey(draftId: UUID, contentType: MediaContentType) -> String {
        let ext = contentType.fileExtension
        return "\(MediaPurpose.profilePhoto.keyPrefix)/draft-\(draftId.uuidString.lowercased())/\(UUID().uuidString.lowercased()).\(ext)"
    }

    // Future builder — post-signup profile photo update:
    // static func profilePhotoKey(userId: UUID, contentType: MediaContentType) -> String {
    //     "\(MediaPurpose.profilePhoto.keyPrefix)/user-\(userId)/\(UUID().uuidString.lowercased()).\(contentType.fileExtension)"
    // }

    /// Validates that a key has the correct prefix for a signup profile photo belonging to `draftId`.
    ///
    /// This check is performed in SignupProfilePhotoService when the client sends the key back
    /// to the backend. It prevents a user from submitting a key that was generated for a
    /// different draft (which would attach someone else's uploaded photo).
    static func isValidProfilePhotoKey(key: String, draftId: UUID) -> Bool {
        let expectedPrefix = "\(MediaPurpose.profilePhoto.keyPrefix)/draft-\(draftId.uuidString.lowercased())/"
        return key.hasPrefix(expectedPrefix)
    }
}
