import Foundation
import Vapor

private struct ActorStorageKey: StorageKey { typealias Value = AuthenticatedActor }
private struct CorrelationStorageKey: StorageKey { typealias Value = CorrelationContext }
private struct LoggingContextStorageKey: StorageKey { typealias Value = LogContext }

extension Request {
    var authenticatedActor: AuthenticatedActor {
        get { storage[ActorStorageKey.self] ?? .anonymous }
        set { storage[ActorStorageKey.self] = newValue }
    }

    var correlationContext: CorrelationContext {
        get {
            if let stored = storage[CorrelationStorageKey.self] { return stored }
            let generated = CorrelationContext.worker(named: "request-fallback")
            storage[CorrelationStorageKey.self] = generated
            return generated
        }
        set { storage[CorrelationStorageKey.self] = newValue }
    }

    var loggingContext: LogContext {
        get { storage[LoggingContextStorageKey.self] ?? LogContext() }
        set { storage[LoggingContextStorageKey.self] = newValue }
    }
}
