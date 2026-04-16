import Foundation
import Vapor

extension AppConfig {
    // MARK: - Storage
    //
    // These values configure the S3-compatible object store used for media uploads and downloads.
    //
    // Required env vars for any environment that serves media:
    //   AWS_ACCESS_KEY_ID      — IAM access key (or R2/MinIO equivalent)
    //   AWS_SECRET_ACCESS_KEY  — IAM secret key
    //   S3_BUCKET_NAME         — bucket that holds all app media
    //   S3_REGION              — AWS region string (e.g. "us-east-1")
    //
    // Optional env vars:
    //   S3_ENDPOINT            — override for non-AWS S3-compatible services (R2, MinIO, etc.)
    //                            Example: "https://<account>.r2.cloudflarestorage.com"
    //
    // Key-path conventions (enforced at upload-time by MediaService):
    //   profile-photos/draft-<draftId>/<uuid>.jpg   — signup-time profile photo
    //   profile-photos/user-<userId>/<uuid>.jpg     — post-signup profile photo updates (future)
    //
    // Adding a new media purpose in the future:
    //   1. Add a new path prefix to MediaService.allowedPurposes
    //   2. Add a new key-path convention comment here
    //   3. No S3StorageService changes required
    enum Storage {

        /// S3 bucket that holds all app media objects.
        static var s3Bucket: String {
            normalizedString(Environment.get("S3_BUCKET_NAME")) ?? "muses-dev"
        }

        /// AWS region (or R2/MinIO region equivalent). Defaults to us-east-1.
        static var s3Region: String {
            normalizedString(Environment.get("S3_REGION")) ?? "us-east-1"
        }

        /// Optional custom S3-compatible endpoint. When nil the standard AWS endpoint is used.
        static var s3Endpoint: String? {
            normalizedString(Environment.get("S3_ENDPOINT"))
        }

        /// IAM access key ID. Empty string signals unconfigured storage — server will log a warning.
        static var awsAccessKeyID: String {
            normalizedString(Environment.get("AWS_ACCESS_KEY_ID")) ?? ""
        }

        /// IAM secret access key. Empty string signals unconfigured storage.
        static var awsSecretAccessKey: String {
            normalizedString(Environment.get("AWS_SECRET_ACCESS_KEY")) ?? ""
        }

        /// TTL (seconds) for presigned PUT upload URLs. Short window reduces the risk of
        /// a stolen URL being used to upload arbitrary content to the bucket.
        static var presignedUploadTTLSeconds: Int { 900 } // 15 minutes

        /// TTL (seconds) for presigned GET download URLs served to authenticated clients.
        static var presignedDownloadTTLSeconds: Int { 3_600 } // 1 hour

        /// Maximum allowed byte size for a profile photo upload enforced via S3 policy header.
        static var maxProfilePhotoBytes: Int { 10 * 1_024 * 1_024 } // 10 MB

        /// Base URL the iOS device uses to reach this server.
        /// Used ONLY by LocalStorageService (dev fallback) to construct upload/download URLs.
        /// Must match the IP/host visible to the iOS device (e.g. LAN IP for physical devices).
        /// Defaults to http://localhost:8080 which works for the iOS Simulator.
        /// Override with STORAGE_LOCAL_BASE_URL env var for physical device testing.
        static var localBaseURL: String {
            normalizedString(Environment.get("STORAGE_LOCAL_BASE_URL")) ?? "http://localhost:8080"
        }
    }
}
