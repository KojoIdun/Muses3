import Vapor

// MARK: - StorageService Protocol
//
// Role in the system
// ------------------
// The single abstraction that decouples the rest of the backend from any specific
// object-storage provider. Every service or controller that needs to store or serve
// media depends on this protocol, not on S3StorageService or LocalStorageService directly.
//
// Conforming types
// ----------------
//   S3StorageService   — production: signs requests against AWS S3 / Cloudflare R2 / MinIO.
//   LocalStorageService — development: writes files to local disk and serves them via
//                         two Vapor routes so the full pipeline works without AWS credentials.
//
// Adding a new provider in the future
// ------------------------------------
// Implement this protocol and swap the concrete type in configure.swift.
// No other files need to change.
//
// How to access from a controller or service
// -------------------------------------------
//   let storage = req.application.storageService   // (any StorageService)?
//   let url = try await storage?.generatePresignedUploadURL(key:contentType:logger:)

/// Abstraction over object-storage providers.
///
/// All media I/O in the backend goes through this interface. The active implementation is
/// wired in at startup (configure.swift) and accessed via `req.application.storageService`.
protocol StorageService: Sendable {

    /// Returns a time-limited URL the iOS client can PUT a file to directly.
    ///
    /// For S3: returns an AWS Signature V4 presigned URL.
    /// For local dev: returns a Vapor route URL on this server (PUT /media/dev-upload/:key).
    func generatePresignedUploadURL(
        key: String,
        contentType: String,
        logger: Logger
    ) async throws -> URL

    /// Resolves a stored object key to an HTTPS URL the client can load.
    ///
    /// Returns nil when key is nil (user has no media) so callers don't need nil checks.
    ///
    /// For S3: returns a presigned GET URL.
    /// For local dev: returns a Vapor route URL on this server (GET /media/dev-file/:key).
    func resolveURL(for key: String?, logger: Logger) async throws -> String?

    /// Deletes a stored object. Errors are non-fatal (logged only).
    func deleteObject(key: String, logger: Logger) async

    /// Shuts down any long-lived resources (connection pools, event loops).
    /// Called during app shutdown by S3StorageLifecycle.
    func shutdown() throws
}
