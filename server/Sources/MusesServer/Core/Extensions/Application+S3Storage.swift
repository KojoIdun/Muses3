import Vapor

// MARK: - Application+S3Storage
//
// Role in the system
// ------------------
// Attaches a single S3StorageService instance to the Vapor Application so that any
// controller, service, or middleware can access it as `req.application.s3Storage`.
//
// Why store it on Application?
//   • S3StorageService holds a long-lived AWSClient with its own NIO event loop group and
//     HTTP connection pool. Creating one per request would be extremely expensive.
//   • Storing on Application ensures exactly one instance lives for the server's lifetime,
//     is initialized once at startup, and is shut down cleanly when the server stops.
//
// How to use from a controller or service:
//   let storage = req.application.s3Storage   // returns S3StorageService? (nil if unconfigured)
//   let url = try await storage?.generatePresignedUploadURL(key:contentType:logger:)
//
// How to extend this in the future:
//   If you add a second storage provider (e.g. Google Cloud Storage), add a separate
//   Application extension and a separate lifecycle handler. Do not add it here.

// MARK: - StorageKey

private struct S3StorageKey: StorageKey {
    // Typed key ensures only S3StorageService is stored/retrieved under this key.
    typealias Value = S3StorageService
}

// MARK: - Application extension

extension Application {

    /// The app-wide S3 storage service instance.
    ///
    /// `nil` when the server is running without S3 credentials configured (dev/test environments
    /// that don't need real media storage). Any feature that depends on media should handle nil
    /// gracefully rather than crashing — profile photo URLs will simply be absent.
    var s3Storage: S3StorageService? {
        get { storage[S3StorageKey.self] }
        set { storage[S3StorageKey.self] = newValue }
    }
}

// MARK: - Lifecycle handler

/// Registers with Vapor's lifecycle system to shut down the AWSClient cleanly.
///
/// Without this, the NIO event loop group inside AWSClient leaks threads when the
/// server process exits. The Vapor lifecycle system calls `shutdown(_:)` after all
/// requests have drained but before the process terminates.
struct S3StorageLifecycle: LifecycleHandler {

    func shutdown(_ app: Application) {
        guard let storage = app.s3Storage else { return }
        do {
            try storage.shutdown()
            app.logger.info("S3StorageService shut down cleanly.")
        } catch {
            app.logger.error("S3StorageService shutdown error: \(error.localizedDescription)")
        }
    }
}
