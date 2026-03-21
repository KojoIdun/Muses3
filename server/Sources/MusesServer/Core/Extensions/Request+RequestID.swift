import Foundation // Needed for UUID correlation metadata and actor identifiers.
import Vapor // Needed because request-scoped storage and headers live on Vapor's Request type.

public struct CorrelationContext: Content, Codable, Sendable {
    public let requestID: String
    public let traceID: String
    public let actorID: UUID?
    public let actorType: String?
    public let source: String

    public init(
        requestID: String? = nil,
        traceID: String? = nil,
        actorID: UUID? = nil,
        actorType: String? = nil,
        source: String = "server"
    ) {
        self.requestID = requestID ?? UUID().uuidString.lowercased()
        self.traceID = traceID ?? UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        self.actorID = actorID
        self.actorType = actorType
        self.source = source
    }

    static func worker(named name: String) -> CorrelationContext {
        .init(source: "worker:\(name)")
    }
}

private enum RequestIDStorageKey: StorageKey {
    typealias Value = String
}

private enum CorrelationContextStorageKey: StorageKey {
    typealias Value = CorrelationContext
}

private enum RequestLoggingContextStorageKey: StorageKey {
    typealias Value = LogContext
}

extension Request {
    /// Request identifier set by middleware and reused by logging/error mapping.
    var requestID: String? {
        get {
            storage[RequestIDStorageKey.self] ?? storage[CorrelationContextStorageKey.self]?.requestID
        }
        set {
            storage[RequestIDStorageKey.self] = newValue
        }
    }

    var correlationContext: CorrelationContext {
        get {
            storage[CorrelationContextStorageKey.self] ?? CorrelationContext(requestID: requestID)
        }
        set {
            storage[CorrelationContextStorageKey.self] = newValue
            storage[RequestIDStorageKey.self] = newValue.requestID
        }
    }

    var loggingContext: LogContext {
        get {
            storage[RequestLoggingContextStorageKey.self]
                ?? LogContext(
                    requestID: correlationContext.requestID,
                    traceID: correlationContext.traceID,
                    actorID: correlationContext.actorID,
                    actorType: correlationContext.actorType,
                    source: correlationContext.source
                )
        }
        set {
            storage[RequestLoggingContextStorageKey.self] = newValue
        }
    }
}
