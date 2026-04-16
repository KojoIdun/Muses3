import Fluent
import Vapor

// MARK: - MediaService
//
// Role in the system
// ------------------
// MediaService is the application-level gatekeeper for presigned upload URL generation.
// It sits between MediaController (HTTP routing) and S3StorageService (raw S3 operations).
//
// Responsibilities:
//   • Validates the upload purpose against the MediaPurpose whitelist.
//   • Validates the content type against the MediaContentType whitelist.
//   • Validates the draft ID when purpose = "profile-photo" (signup flow).
//   • Builds the S3 object key using MediaKeyBuilder (centralized format).
//   • Calls S3StorageService to generate the actual presigned URL.
//   • Returns the PresignedUploadResponseDTO for the controller to send back.
//
// Security boundary
// -----------------
// This service must be called before any presigned URL is issued. The validations here
// prevent abuse:
//   • Purpose whitelist: clients cannot upload to arbitrary S3 prefixes.
//   • Content-type whitelist: clients cannot store executable files, HTML, etc.
//   • Draft validation: prevents generating unlimited presigned URLs for invalid drafts
//     (rate limiting handles volume; this handles logical validity).
//
// This service does NOT validate file content or enforce size limits post-upload.
// Size limits should be enforced via S3 bucket policy (content-length-range condition
// in the presigned URL). See AppConfig.Storage.maxProfilePhotoBytes for the value to
// configure in the bucket policy.
//
// How to extend for authenticated uploads (post-signup)
// ------------------------------------------------------
// Add a `generatePresignedUpload(purpose:contentType:userID:req:)` method that
// validates the JWT-authenticated user instead of a draft. Call it from an
// authenticated endpoint in MediaController.

struct MediaService {

    /// Validates an upload request and generates a presigned S3 PUT URL.
    ///
    /// Called exclusively from `MediaController.requestPresignedUpload`.
    ///
    /// - Parameters:
    ///   - request: Decoded `PresignedUploadRequestDTO` from the HTTP body.
    ///   - req:     Vapor request (used for DB access, logger, and app storage).
    /// - Returns: `PresignedUploadResponseDTO` ready to send to the client.
    static func generatePresignedUpload(
        request: PresignedUploadRequestDTO,
        req: Request
    ) async throws -> PresignedUploadResponseDTO {

        // 1. Validate purpose — reject unknown purposes before any DB or S3 work.
        guard let purpose = MediaPurpose.from(request.purpose) else {
            throw Abort(.badRequest, reason: "Unknown media purpose '\(request.purpose)'.")
        }

        // 2. Validate content type — only allow image formats from the whitelist.
        guard MediaContentType.isAllowed(request.contentType) else {
            throw Abort(.badRequest, reason: "Content type '\(request.contentType)' is not allowed for media uploads.")
        }

        // Safely cast to the enum so we can use its properties.
        let mediaContentType = MediaContentType(rawValue: request.contentType.lowercased())!

        // 3. Build the S3 object key and perform purpose-specific validation.
        let storageKey: String

        switch purpose {

        case .profilePhoto:
            // Profile photo uploads during signup require a valid, non-expired, non-completed draft.
            guard let draftId = request.draftId else {
                throw Abort(.badRequest, reason: "draftId is required for profile-photo uploads.")
            }

            // Validate the draft exists and is in a state that can accept a profile photo.
            guard let draft = try await SignupDraft.find(draftId, on: req.db) else {
                throw Abort(.notFound, reason: "Signup draft not found.")
            }

            guard draft.status != .expired else {
                throw Abort(.gone, reason: "Signup draft has expired.")
            }

            guard draft.status != .completed else {
                throw Abort(.conflict, reason: "Signup draft is already completed.")
            }

            // Key includes the draftId so SignupProfilePhotoService can verify ownership later.
            storageKey = MediaKeyBuilder.profilePhotoKey(draftId: draftId, contentType: mediaContentType)
        }

        // 4. Ensure S3 storage is configured in this environment.
        guard let storage = req.application.s3Storage else {
            req.logger.error("MediaService: S3StorageService is not configured — missing AWS credentials.")
            throw Abort(.internalServerError, reason: "Media storage is not configured.")
        }

        // 5. Generate the presigned URL from S3StorageService.
        let presignedURL = try await storage.generatePresignedUploadURL(
            key: storageKey,
            contentType: request.contentType,
            logger: req.logger
        )

        let expiresAt = Date().addingTimeInterval(Double(AppConfig.Storage.presignedUploadTTLSeconds))

        req.logger.info("Presigned upload URL generated", metadata: [
            "purpose":      .string(purpose.rawValue),
            "content_type": .string(request.contentType),
            "key":          .string(storageKey),
            "expires_in":   .string("\(AppConfig.Storage.presignedUploadTTLSeconds)s")
        ])

        return PresignedUploadResponseDTO(
            uploadURL:   presignedURL.absoluteString,
            storageKey:  storageKey,
            contentType: request.contentType,
            expiresAt:   expiresAt
        )
    }
}
