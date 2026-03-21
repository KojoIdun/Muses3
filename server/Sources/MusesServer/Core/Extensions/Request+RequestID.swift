import Vapor // Needed because request-scoped storage and headers live on Vapor's Request type.

private enum RequestIDStorageKey: StorageKey {
    typealias Value = String
}

extension Request {
    /// Request identifier set by middleware and reused by logging/error mapping.
    var requestID: String? {
        get {
            storage[RequestIDStorageKey.self]
        }
        set {
            storage[RequestIDStorageKey.self] = newValue
        }
    }
}
