import Vapor
import Foundation

// MARK: - LocalStorageService
//
// Role in the system
// ------------------
// A development-only StorageService implementation that stores uploaded files on the
// local server filesystem and serves them back via two Vapor routes registered in
// MediaController. This lets the full media pipeline run end-to-end on a dev machine
// without any AWS credentials or external services.
//
// The iOS client code is UNCHANGED — it still calls POST /media/presigned-upload, receives
// a URL, PUTs bytes to it, and gets served a URL when loading the profile. The URL just
// points to this server instead of S3.
//
// Upload flow (local)
// -------------------
//   1. iOS → POST /media/presigned-upload
//      Server generates key (same as production) and returns:
//        uploadURL:  http://<server>/media/dev-upload/<base64Key>
//        storageKey: profile-photos/draft-<uuid>/<uuid>.jpg
//   2. iOS → PUT http://<server>/media/dev-upload/<base64Key>  (body: JPEG bytes)
//      MediaController.devUploadFile writes bytes to disk at:
//        <workingDir>/dev-uploads/profile-photos/draft-<uuid>/<uuid>.jpg
//   3. iOS → POST /auth/signup/profile-photo { profilePhotoUploadKey: storageKey }
//      Server stores key in DB (same as production).
//   4. iOS → GET /profiles/<userID>/owner
//      ProfileOwnerService calls resolveURL(for:) which returns:
//        http://<server>/media/dev-file/<base64Key>
//   5. iOS loads that URL → MediaController.devServeFile reads file from disk.
//
// Security notes
// --------------
//   • These dev routes should NEVER be active in production. MediaController checks
//     `req.application.storageService is LocalStorageService` before processing them.
//     If S3StorageService is active, these routes return 404.
//   • Key validation prevents path traversal: the decoded key is validated against the
//     MediaPurpose prefix whitelist before any disk I/O.
//   • Files are stored inside the working directory under "dev-uploads/", never above it.
//
// Configuration
// -------------
//   STORAGE_LOCAL_BASE_URL — the server's own base URL as seen by the iOS device.
//                            Defaults to http://localhost:8080.
//                            For physical devices on the same network, set to
//                            http://<your-machine-LAN-IP>:8080
//                            (matches NetworkEnvironment.currentBaseURL on the iOS side).
//
// How to enable
// -------------
// This service is activated automatically when AWS_ACCESS_KEY_ID or AWS_SECRET_ACCESS_KEY
// are absent from the environment. No extra flags needed.

/// Development-only StorageService that writes files to local disk.
/// Active when AWS credentials are not configured. Never use in production.
final class LocalStorageService: StorageService {

    // MARK: - Properties

    /// Root directory on disk for all uploaded files.
    /// e.g. <workingDirectory>/dev-uploads
    let uploadsDirectory: String

    /// Server base URL used when constructing upload and download URLs.
    /// Must be reachable by the iOS device. e.g. "http://10.0.0.219:8080"
    private let baseURL: String

    // MARK: - Init

    init(uploadsDirectory: String, baseURL: String) {
        self.uploadsDirectory = uploadsDirectory
        // Strip trailing slash for safe URL concatenation.
        self.baseURL = baseURL.hasSuffix("/") ? String(baseURL.dropLast()) : baseURL

        // Ensure the uploads root directory exists.
        try? FileManager.default.createDirectory(
            atPath: uploadsDirectory,
            withIntermediateDirectories: true,
            attributes: nil
        )
    }

    // MARK: - StorageService

    /// Returns a Vapor PUT route URL the iOS client can upload to.
    /// Format: http://<baseURL>/media/dev-upload/<base64url-encoded key>
    func generatePresignedUploadURL(
        key: String,
        contentType: String,
        logger: Logger
    ) async throws -> URL {
        let encodedKey = base64URLEncode(key)
        guard let url = URL(string: "\(baseURL)/media/dev-upload/\(encodedKey)") else {
            throw Abort(.internalServerError, reason: "LocalStorage: could not construct upload URL for key.")
        }
        logger.debug("LocalStorage: generated dev upload URL", metadata: ["key": .string(key)])
        return url
    }

    /// Returns a Vapor GET route URL the iOS client can load to display the image.
    /// Format: http://<baseURL>/media/dev-file/<base64url-encoded key>
    func resolveURL(for key: String?, logger: Logger) async throws -> String? {
        guard let key else { return nil }
        let encodedKey = base64URLEncode(key)
        return "\(baseURL)/media/dev-file/\(encodedKey)"
    }

    /// Removes the file from disk. Non-fatal on failure.
    func deleteObject(key: String, logger: Logger) async {
        let filePath = filePath(for: key)
        do {
            try FileManager.default.removeItem(atPath: filePath)
        } catch {
            logger.warning("LocalStorage: could not delete file", metadata: [
                "key": .string(key),
                "error": .string(error.localizedDescription)
            ])
        }
    }

    /// No-op — no connection pools to shut down.
    func shutdown() throws {}

    // MARK: - Internal helpers (used by MediaController dev routes)

    /// Writes raw bytes to disk at the path corresponding to `key`.
    /// Creates intermediate directories as needed.
    func storeData(_ data: Data, forKey key: String) throws {
        let path = filePath(for: key)
        let fileURL = URL(fileURLWithPath: path)

        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true,
            attributes: nil
        )

        try data.write(to: fileURL, options: .atomic)
    }

    /// Reads bytes from disk for `key`. Throws 404 if not found.
    func readData(forKey key: String) throws -> Data {
        let path = filePath(for: key)
        guard FileManager.default.fileExists(atPath: path) else {
            throw Abort(.notFound, reason: "LocalStorage: file not found for key.")
        }
        return try Data(contentsOf: URL(fileURLWithPath: path))
    }

    // MARK: - Private helpers

    /// Absolute disk path for a storage key.
    /// Keys use `/` separators; we preserve them to maintain a readable directory structure.
    private func filePath(for key: String) -> String {
        // Normalize to prevent path components like ".." from escaping the uploads directory.
        let sanitized = key
            .components(separatedBy: "/")
            .map { $0.replacingOccurrences(of: "..", with: "__") }
            .joined(separator: "/")
        return uploadsDirectory + "/" + sanitized
    }

    /// Base64URL encoding (URL-safe, no padding) for embedding the key in a URL path segment.
    /// Avoids issues with `/` in the key being misinterpreted as path separators in the URL.
    func base64URLEncode(_ string: String) -> String {
        Data(string.utf8)
            .base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    /// Decodes a base64URL string back to the original key.
    func base64URLDecode(_ encoded: String) -> String? {
        // Restore standard base64 padding and characters.
        var base64 = encoded
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        // Pad to a multiple of 4.
        let remainder = base64.count % 4
        if remainder > 0 { base64 += String(repeating: "=", count: 4 - remainder) }

        guard let data = Data(base64Encoded: base64),
              let string = String(data: data, encoding: .utf8) else {
            return nil
        }
        return string
    }
}
