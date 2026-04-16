import Fluent
import Vapor

// MARK: - MediaController
//
// Role in the system
// ------------------
// HTTP routing layer for all media-related endpoints. Thin by design — it decodes
// requests, delegates to MediaService, and returns responses. Business logic lives
// in MediaService; S3/local operations live in the StorageService implementation.
//
// Current endpoints
// -----------------
//   POST /media/presigned-upload       (public — signup flow)
//     Validates a media upload request and returns an upload URL.
//     In production: returns an AWS S3 presigned PUT URL.
//     In dev (LocalStorageService): returns PUT /media/dev-upload/:encodedKey on this server.
//
//   PUT  /media/dev-upload/:encodedKey  (dev only — LocalStorageService active)
//     Receives the raw file bytes and writes them to local disk.
//     Returns 404 when S3StorageService is active — do not call in production.
//
//   GET  /media/dev-file/:encodedKey    (dev only — LocalStorageService active)
//     Reads the file from local disk and returns it with the correct Content-Type.
//     Returns 404 when S3StorageService is active — do not call in production.
//
// Dev routes security
// -------------------
// The dev routes check that `req.application.storageService` is a `LocalStorageService`
// before processing. If S3StorageService is active they return 404, making them effectively
// invisible in production. They also validate the decoded key against the MediaPurpose
// whitelist to prevent directory traversal.
//
// Future endpoints to add here (do NOT create a new controller for these):
//   POST /media/presigned-upload (authenticated variant) — for post-signup photo updates
//   DELETE /media/:key           — for profile photo replacement

struct MediaController: RouteCollection {

    func boot(routes: any RoutesBuilder) throws {
        let media = routes.grouped("media")
        media.post("presigned-upload", use: requestPresignedUpload)
        media.put("dev-upload", ":encodedKey", use: devUploadFile)
        media.get("dev-file", ":encodedKey", use: devServeFile)
    }

    // MARK: - POST /media/presigned-upload

    /// Validates an upload request and returns an upload URL.
    ///
    /// Request body: PresignedUploadRequestDTO { purpose, contentType, draftId? }
    /// Response:     PresignedUploadResponseDTO { uploadURL, storageKey, contentType, expiresAt }
    ///
    /// The client workflow after receiving a 200:
    ///   1. PUT <uploadURL> with the file binary and header `Content-Type: <contentType>`.
    ///   2. Keep `storageKey` and submit it to the relevant backend endpoint.
    private func requestPresignedUpload(req: Request) async throws -> PresignedUploadResponseDTO {
        let request = try req.content.decode(PresignedUploadRequestDTO.self)
        return try await MediaService.generatePresignedUpload(request: request, req: req)
    }

    // MARK: - PUT /media/dev-upload/:encodedKey  (dev only)

    /// Receives a file upload and writes it to local disk.
    ///
    /// Only active when LocalStorageService is configured (no AWS credentials).
    /// The iOS client hits this route the same way it would hit an S3 presigned URL —
    /// via a URLSession PUT with raw bytes in the body.
    ///
    /// The `:encodedKey` path parameter is the base64URL-encoded S3 object key returned
    /// by POST /media/presigned-upload. It is decoded here to determine the file path.
    private func devUploadFile(req: Request) async throws -> HTTPStatus {
        // Gate: this route is dev-only. Return 404 in production so callers can't reach it.
        guard let localStorage = req.application.storageService as? LocalStorageService else {
            throw Abort(.notFound)
        }

        guard let encodedKey = req.parameters.get("encodedKey"),
              let key = localStorage.base64URLDecode(encodedKey) else {
            throw Abort(.badRequest, reason: "Invalid or missing encoded key.")
        }

        // Validate the decoded key matches a known MediaPurpose prefix to prevent
        // clients from writing to arbitrary paths on the server's filesystem.
        guard MediaPurpose.allCases.contains(where: { key.hasPrefix($0.keyPrefix) }) else {
            throw Abort(.badRequest, reason: "Upload key does not match a known media purpose.")
        }

        // Collect the body (already limited to 10 MB by configure.swift defaultMaxBodySize).
        guard let body = req.body.data else {
            throw Abort(.badRequest, reason: "Request body is empty.")
        }

        let data = Data(buffer: body)
        guard data.isEmpty == false else {
            throw Abort(.badRequest, reason: "Upload body is empty.")
        }

        try localStorage.storeData(data, forKey: key)

        req.logger.info("LocalStorage: file stored", metadata: [
            "key": .string(key),
            "bytes": .string("\(data.count)")
        ])

        return .ok
    }

    // MARK: - GET /media/dev-file/:encodedKey  (dev only)

    /// Reads a locally stored file and returns it with the inferred Content-Type.
    ///
    /// Only active when LocalStorageService is configured (no AWS credentials).
    /// The iOS client loads profile photo URLs that point here — the response is the raw
    /// JPEG bytes with `Content-Type: image/jpeg` so the client can render it as an image.
    private func devServeFile(req: Request) async throws -> Response {
        // Gate: this route is dev-only.
        guard let localStorage = req.application.storageService as? LocalStorageService else {
            throw Abort(.notFound)
        }

        guard let encodedKey = req.parameters.get("encodedKey"),
              let key = localStorage.base64URLDecode(encodedKey) else {
            throw Abort(.badRequest, reason: "Invalid or missing encoded key.")
        }

        // Validate key prefix to prevent directory traversal reads.
        guard MediaPurpose.allCases.contains(where: { key.hasPrefix($0.keyPrefix) }) else {
            throw Abort(.badRequest, reason: "Key does not match a known media purpose.")
        }

        let data = try localStorage.readData(forKey: key)

        // Infer Content-Type from the file extension.
        let contentType = inferContentType(for: key)

        var headers = HTTPHeaders()
        headers.contentType = HTTPMediaType(type: contentType.0, subType: contentType.1)

        return Response(status: .ok, headers: headers, body: .init(data: data))
    }

    // MARK: - Private helpers

    /// Infers the Content-Type tuple (type, subtype) from a file extension in the key.
    private func inferContentType(for key: String) -> (String, String) {
        let ext = key.split(separator: ".").last.map(String.init)?.lowercased() ?? ""
        switch ext {
        case "jpg", "jpeg": return ("image", "jpeg")
        case "png":         return ("image", "png")
        case "webp":        return ("image", "webp")
        case "heic":        return ("image", "heic")
        default:            return ("application", "octet-stream")
        }
    }
}
