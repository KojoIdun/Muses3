import Fluent
import Vapor

// MARK: - MediaController
//
// Role in the system
// ------------------
// HTTP routing layer for all media-related endpoints. Thin by design — it decodes
// requests, delegates to MediaService, and returns responses. Business logic lives
// in MediaService; S3 operations live in S3StorageService.
//
// Current endpoints
// -----------------
//   POST /media/presigned-upload
//     Validates a media upload request and returns a presigned S3 PUT URL.
//     The iOS client then uploads directly to S3 using that URL — raw bytes never
//     pass through the app server.
//
// Endpoint is intentionally public (unauthenticated) because it is used during the
// signup flow before the user has an account. Application-level security comes from:
//   • Purpose whitelist (only known purposes accepted)
//   • Draft validation (for signup-scope uploads)
//   • Global rate limiting (already applied to all routes in configure.swift)
//
// Future endpoints to add here (do NOT create a new controller for these):
//   POST /media/presigned-upload  — authenticated variant for post-signup uploads
//   DELETE /media/:key            — authenticated delete for profile photo replacement
//
// Adding those requires:
//   1. A new method in MediaService (or a new `generatePresignedUpload(userID:...)` overload).
//   2. An additional route registration below in `boot(routes:)`.
//   3. For authenticated variants: group under an AuthGuardMiddleware route group.

struct MediaController: RouteCollection {

    func boot(routes: any RoutesBuilder) throws {
        let media = routes.grouped("media")
        media.post("presigned-upload", use: requestPresignedUpload)
    }

    // MARK: - POST /media/presigned-upload

    /// Validates an upload request and returns a presigned S3 PUT URL.
    ///
    /// Request body: PresignedUploadRequestDTO { purpose, contentType, draftId? }
    /// Response:     PresignedUploadResponseDTO { uploadURL, storageKey, contentType, expiresAt }
    ///
    /// The client workflow after receiving a 200:
    ///   1. PUT <uploadURL> with the file binary and header `Content-Type: <contentType>`.
    ///   2. Keep `storageKey` — submit it to the relevant backend endpoint
    ///      (e.g. POST /auth/signup/profile-photo { profilePhotoUploadKey: storageKey }).
    ///
    /// Error responses:
    ///   400 Bad Request  — unknown purpose, disallowed content type, or missing draftId
    ///   404 Not Found    — draft not found (when purpose = "profile-photo")
    ///   409 Conflict     — draft already completed
    ///   410 Gone         — draft expired
    ///   500 Server Error — S3 not configured or signing failed
    private func requestPresignedUpload(req: Request) async throws -> PresignedUploadResponseDTO {
        let request = try req.content.decode(PresignedUploadRequestDTO.self)
        return try await MediaService.generatePresignedUpload(request: request, req: req)
    }
}
