<<<<<<< codex/audit-subsystems-for-duplicates-in-architecture
import Foundation // Needed for UUID correlation metadata and actor identifiers.
import Vapor // Needed because request-scoped storage and headers live on Vapor's Request type.

struct CorrelationContext: Content, Codable, Sendable {
=======
import Foundation
import Vapor

public struct CorrelationContext: Content, Codable, Sendable {
>>>>>>> ArchitectureRestructuring
    let requestID: String
    let traceID: String
    let actorID: UUID?
    let actorType: String?
    let source: String

<<<<<<< codex/audit-subsystems-for-duplicates-in-architecture
    init(
        requestID: String? = nil,
        traceID: String? = nil,
        actorID: UUID? = nil,
        actorType: String? = nil,
        source: String = "server"
    ) {
        self.requestID = requestID ?? UUID().uuidString.lowercased()
        self.traceID = traceID ?? UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
=======
    public init(requestID: String = UUID().uuidString.lowercased(), traceID: String = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased(), actorID: UUID? = nil, actorType: String? = nil, source: String = "server") {
        self.requestID = requestID
        self.traceID = traceID
>>>>>>> ArchitectureRestructuring
        self.actorID = actorID
        self.actorType = actorType
        self.source = source
    }

<<<<<<< codex/audit-subsystems-for-duplicates-in-architecture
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
=======
    public static func worker(named name: String) -> CorrelationContext {
        .init(requestID: UUID().uuidString.lowercased(), traceID: UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased(), actorID: nil, actorType: nil, source: "worker:\(name)")
    }
}

struct AuthenticatedActor: Content, Sendable {
    let id: UUID
    let type: String
    let isAuthenticated: Bool

    static let anonymous = AuthenticatedActor(id: UUID(uuidString: "00000000-0000-0000-0000-000000000000")!, type: "anonymous", isAuthenticated: false)
>>>>>>> ArchitectureRestructuring
}
