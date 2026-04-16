import SotoS3
import Vapor

// MARK: - S3StorageService
//
// Role in the system
// ------------------
// This is the ONLY place in the entire backend that talks to S3 (or any S3-compatible
// object store). Every other service, controller, or module that needs to read or write
// media objects must go through this interface.
//
// Separating S3 access here means:
//   • Swapping providers (AWS → R2 → MinIO) requires changing only this file.
//   • Adding new object types (post images, audio, etc.) requires only new call sites, not
//     changes to this service.
//   • URL signing logic and error handling live in one auditable place.
//
// What it does today
// ------------------
//   • generatePresignedUploadURL — returns a time-limited PUT URL the iOS client can call
//     directly to upload a file without routing raw binary data through the app server.
//   • resolveURL — returns a time-limited GET URL for serving a stored object back to clients.
//   • deleteObject — removes an object (used by future cleanup / user-deletion flows).
//   • shutdown — cleanly closes the underlying HTTP connections (called on app shutdown).
//
// What it does NOT do today (but is designed to support later)
// ------------------------------------------------------------
//   • Content-length enforcement is handled via the presigned URL expiry and bucket policy,
//     not here — see MediaService for the application-level constraints.
//   • Image resizing/variant generation — see MediaVariantGenerator (future).
//   • Media lifecycle tracking (e.g. orphan cleanup) — see MediaService (future).
//
// Configuration
// -------------
// All configuration comes from AppConfig.Storage (env vars). See that enum for details.
// The service is registered on the Application object via Application+S3Storage.swift so
// any controller or service can access it as `req.application.s3Storage`.
//
// Security notes
// --------------
//   • Presigned upload URLs expire in 15 min (AppConfig.Storage.presignedUploadTTLSeconds).
//   • Presigned download URLs expire in 1 hour (AppConfig.Storage.presignedDownloadTTLSeconds).
//   • The iOS client never gets raw AWS credentials — only short-lived signed URLs.
//   • Key paths are generated server-side; clients receive them but cannot construct them
//     independently. MediaService validates the key format on the way back in.

/// Central S3 integration service. Generates presigned URLs for client-direct uploads
/// and download URL resolution. Never called by clients directly — always via MediaService
/// (for uploads) or ProfileOwnerService (for profile photo reads).
///
/// Conforms to `StorageService` so it can be swapped for `LocalStorageService` in dev
/// without touching any other file.
final class S3StorageService: StorageService {

    // MARK: - Private properties

    /// Low-level Soto AWS client. Manages the HTTP connection pool and AWS request signing.
    /// Must be shut down via `shutdown()` before the process exits.
    private let awsClient: AWSClient

    /// Soto S3 service handle. Holds the service configuration (endpoint, region, signing name).
    private let s3: S3

    /// Bucket name for all media objects.
    private let bucket: String

    /// AWS region string (e.g. "us-east-1"). Used when constructing virtual-hosted-style URLs.
    private let region: String

    /// Optional custom endpoint for S3-compatible services (Cloudflare R2, MinIO, etc.).
    /// When set, path-style URLs are constructed instead of AWS virtual-hosted-style.
    private let customEndpoint: String?

    // MARK: - Init

    /// Initializes the S3 service.
    ///
    /// - Parameters:
    ///   - accessKeyID:     AWS / R2 / MinIO access key ID.
    ///   - secretAccessKey: AWS / R2 / MinIO secret access key.
    ///   - region:          AWS region string (e.g. "us-east-1").
    ///   - bucket:          Bucket that holds all app media objects.
    ///   - endpoint:        Optional override for S3-compatible providers. Nil → standard AWS.
    init(
        accessKeyID: String,
        secretAccessKey: String,
        region: String,
        bucket: String,
        endpoint: String? = nil
    ) {
        self.bucket = bucket
        self.region = region
        self.customEndpoint = endpoint

        // Static credentials keep the credential provider simple for server-side usage.
        // For production deployments on EC2/ECS, swap to `.ec2` or `.ecs` to use IAM roles
        // instead of embedding credentials in env vars.
        awsClient = AWSClient(
            credentialProvider: .static(
                accessKeyId: accessKeyID,
                secretAccessKey: secretAccessKey
            ),
            httpClientProvider: .createNew // Creates a dedicated NIO event loop group for S3 I/O.
        )

        s3 = S3(
            client: awsClient,
            region: Region(rawValue: region),
            endpoint: endpoint // nil → standard AWS endpoint; non-nil → custom provider
        )
    }

    // MARK: - Public API

    /// Generates a presigned S3 PUT URL that the iOS client can use to upload a file
    /// directly to S3 — the raw bytes never pass through the app server.
    ///
    /// The URL is valid for `AppConfig.Storage.presignedUploadTTLSeconds` (default 15 min).
    /// After that window, the client must request a new URL.
    ///
    /// Security: the `content-type` header is locked into the signature so the client
    /// cannot upload a different MIME type than what was requested.
    ///
    /// - Parameters:
    ///   - key:         Full S3 object key (e.g. "profile-photos/draft-<uuid>/<uuid>.jpg").
    ///   - contentType: MIME type that must match the Content-Type header when the client PUTs.
    ///   - logger:      Request-scoped logger for upload telemetry.
    /// - Returns: Presigned PUT URL as a `URL`.
    func generatePresignedUploadURL(
        key: String,
        contentType: String,
        logger: Logger
    ) async throws -> URL {
        let objectURL = try buildObjectURL(for: key)

        // signURL produces a URL with AWS Signature V4 query parameters embedded.
        // The PUT request issued by the iOS client must include the same content-type header.
        return try await awsClient.signURL(
            url: objectURL,
            httpMethod: .PUT,
            headers: HTTPHeaders([("content-type", contentType)]),
            body: .empty,
            expires: .seconds(Int64(AppConfig.Storage.presignedUploadTTLSeconds)),
            serviceConfig: s3.config,
            logger: logger
        )
    }

    /// Resolves a stored object key to a presigned GET URL for serving the object to clients.
    ///
    /// Returns `nil` if `key` is nil (e.g. user has no profile photo) so callers can treat
    /// a nil return as "no media" without additional nil-checks at the call site.
    ///
    /// The URL is valid for `AppConfig.Storage.presignedDownloadTTLSeconds` (default 1 hour).
    /// If longer-lived URLs are needed, consider making the bucket prefix public instead and
    /// returning a plain `https://` URL without signing.
    ///
    /// - Parameters:
    ///   - key:    Full S3 object key, or nil.
    ///   - logger: Request-scoped logger.
    /// - Returns: Presigned GET URL string, or nil when key is nil.
    func resolveURL(for key: String?, logger: Logger) async throws -> String? {
        guard let key else { return nil }

        let objectURL = try buildObjectURL(for: key)

        let presignedURL = try await awsClient.signURL(
            url: objectURL,
            httpMethod: .GET,
            headers: HTTPHeaders(),
            body: .empty,
            expires: .seconds(Int64(AppConfig.Storage.presignedDownloadTTLSeconds)),
            serviceConfig: s3.config,
            logger: logger
        )

        return presignedURL.absoluteString
    }

    /// Deletes an object from S3.
    ///
    /// Used by future cleanup flows (e.g. user deletion, profile photo replacement).
    /// Errors are logged but not rethrown — a failed delete should not block the
    /// operation that triggered it (e.g. account deletion should still succeed).
    ///
    /// - Parameters:
    ///   - key:    Full S3 object key.
    ///   - logger: Request-scoped logger.
    func deleteObject(key: String, logger: Logger) async {
        do {
            _ = try await s3.deleteObject(.init(bucket: bucket, key: key))
        } catch {
            logger.warning("S3 object deletion failed", metadata: [
                "key": .string(key),
                "error": .string(error.localizedDescription)
            ])
        }
    }

    /// Shuts down the underlying AWSClient HTTP connection pool.
    ///
    /// Must be called during application shutdown (registered via S3StorageLifecycle in
    /// Application+S3Storage.swift). Failing to call this leaks NIO event loop threads.
    func shutdown() throws {
        try awsClient.syncShutdown()
    }

    // MARK: - Private helpers

    /// Constructs the canonical HTTPS URL for an S3 object key.
    ///
    /// URL style depends on whether a custom endpoint is configured:
    ///   • AWS (no custom endpoint): virtual-hosted-style
    ///     → https://<bucket>.s3.<region>.amazonaws.com/<key>
    ///   • S3-compatible custom endpoint (R2, MinIO):
    ///     → <endpoint>/<bucket>/<key>
    ///
    /// Path-style is used for custom endpoints because many S3-compatible services do not
    /// support virtual-hosted-style addressing.
    private func buildObjectURL(for key: String) throws -> URL {
        // Percent-encode the key so paths with special characters remain valid URLs.
        // The `.urlPathAllowed` set preserves `/` so path components stay separated.
        guard let encodedKey = key.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else {
            throw Abort(.internalServerError, reason: "Storage: could not encode object key.")
        }

        let urlString: String
        if let endpoint = customEndpoint {
            // Path-style: remove trailing slash from endpoint before appending.
            let base = endpoint.hasSuffix("/") ? String(endpoint.dropLast()) : endpoint
            urlString = "\(base)/\(bucket)/\(encodedKey)"
        } else {
            urlString = "https://\(bucket).s3.\(region).amazonaws.com/\(encodedKey)"
        }

        guard let url = URL(string: urlString) else {
            throw Abort(.internalServerError, reason: "Storage: invalid URL constructed for key.")
        }

        return url
    }
}
