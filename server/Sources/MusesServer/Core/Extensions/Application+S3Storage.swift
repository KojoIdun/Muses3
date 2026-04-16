import Vapor

// MARK: - Application+StorageService
//
// Role in the system
// ------------------
// Attaches the active StorageService instance to the Vapor Application so that any
// controller, service, or middleware can access it as `req.application.storageService`.
//
// The stored type is `(any StorageService)?` — the concrete implementation is either
// S3StorageService (production, when AWS credentials are present) or LocalStorageService
// (development, when they are absent). Callers never need to know which one is active.
//
// Why store it on Application?
//   • S3StorageService holds a long-lived AWSClient with its own NIO event loop group
//     and HTTP connection pool. Creating one per request would be extremely expensive.
//   • LocalStorageService is cheap but should still be shared for consistent file paths.
//   • Storing on Application ensures exactly one instance lives for the server's lifetime.
//
// How to use from a controller or service:
//   let storage = req.application.storageService   // (any StorageService)?
//   let url = try await storage?.generatePresignedUploadURL(key:contentType:logger:)
//
// How to tell which provider is active (dev routes only):
//   if let local = req.application.storageService as? LocalStorageService { ... }

// MARK: - StorageKey

private struct StorageServiceKey: StorageKey {
    // The value is a protocol existential so either implementation can be stored.
    typealias Value = any StorageService
}

// MARK: - Application extension

extension Application {

    /// The active object-storage service for this server instance.
    ///
    /// `nil` only in rare cases where startup configuration is incomplete. In normal
    /// dev operation this is a `LocalStorageService`; in production it is `S3StorageService`.
    var storageService: (any StorageService)? {
        get { storage[StorageServiceKey.self] }
        set { storage[StorageServiceKey.self] = newValue }
    }
}

// MARK: - Lifecycle handler

/// Shuts down the active StorageService when the Vapor app stops.
///
/// For S3StorageService this closes the AWSClient's NIO event loop group.
/// For LocalStorageService this is a no-op.
/// Called after all in-flight requests drain, before the process exits.
struct StorageServiceLifecycle: LifecycleHandler {

    func shutdown(_ app: Application) {
        guard let storage = app.storageService else { return }
        let typeName = type(of: storage)
        do {
            try storage.shutdown()
            app.logger.info("\(typeName) shut down cleanly.")
        } catch {
            app.logger.error("\(typeName) shutdown error: \(error.localizedDescription)")
        }
    }
}
