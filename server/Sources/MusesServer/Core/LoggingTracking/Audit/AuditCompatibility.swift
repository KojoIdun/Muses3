import Foundation
import Vapor

struct AuditDescriptor: Sendable {
    let action: String
    let targetType: String
    let targetID: String
    let result: String
    let actorUserID: UUID?
    let actorType: String?
    let reasonCode: String?
    let before: [String: String]?
    let after: [String: String]?
    let metadata: [String: String]

    init(
        action: String,
        targetType: String,
        targetID: String,
        result: String,
        actorUserID: UUID? = nil,
        actorType: String? = nil,
        reasonCode: String? = nil,
        before: [String: String]? = nil,
        after: [String: String]? = nil,
        metadata: [String: String] = [:]
    ) {
        self.action = action
        self.targetType = targetType
        self.targetID = targetID
        self.result = result
        self.actorUserID = actorUserID
        self.actorType = actorType
        self.reasonCode = reasonCode
        self.before = before
        self.after = after
        self.metadata = metadata
    }
}

enum AuditRedaction {
    private static let sensitiveKeywords = [
        "password", "token", "secret", "code", "email", "phone", "destination", "identifier"
    ]

    static func sanitize(_ values: [String: String]) -> [String: String] {
        values.reduce(into: [:]) { result, entry in
            result[entry.key] = shouldRedact(entry.key) ? (hash(entry.value) ?? "[redacted]") : entry.value
        }
    }

    static func hash(_ rawValue: String) -> String? {
        let normalized = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard normalized.isEmpty == false else { return nil }

        let bytes = Array(normalized.utf8)
        var state: UInt64 = 0xcbf29ce484222325
        for byte in bytes {
            state ^= UInt64(byte)
            state &*= 0x100000001b3
        }
        return String(format: "fnv1a64:%016llx", state)
    }

    private static func shouldRedact(_ key: String) -> Bool {
        let normalizedKey = key.lowercased()
        return sensitiveKeywords.contains { normalizedKey.contains($0) }
    }
}

struct NoOpAuditWriter: AuditWriter {
    func write(_ event: AuditEvent) async throws {}
}

extension AuditTrailService {
    func record(
        _ descriptor: AuditDescriptor,
        on req: Request
    ) async throws {
        var metadata = descriptor.metadata
        metadata["target_type"] = descriptor.targetType
        metadata["target_id"] = descriptor.targetID
        metadata["result"] = descriptor.result
        metadata["request_id"] = req.correlationContext.requestID
        metadata["trace_id"] = req.correlationContext.traceID
        metadata["source"] = req.correlationContext.source
        if let actorType = descriptor.actorType {
            metadata["actor_type"] = actorType
        }
        if let reasonCode = descriptor.reasonCode {
            metadata["reason_code"] = reasonCode
        }
        if let before = descriptor.before {
            for (key, value) in before {
                metadata["before_\(key)"] = value
            }
        }
        if let after = descriptor.after {
            for (key, value) in after {
                metadata["after_\(key)"] = value
            }
        }

        do {
            try await record(
                AuditEvent(
                    id: UUID(),
                    action: descriptor.action,
                    occurredAt: Date(),
                    actorID: descriptor.actorUserID,
                    targetID: UUID(uuidString: descriptor.targetID),
                    metadata: metadata
                )
            )
        } catch {
            req.logger.warning("audit emit failed for \(descriptor.action): \(String(reflecting: error))")
        }
    }

    func record(
        action: String,
        correlation: CorrelationContext,
        metadata: [String: String] = [:]
    ) async throws {
        do {
            try await record(
                AuditEvent(
                    id: UUID(),
                    action: action,
                    occurredAt: Date(),
                    actorID: correlation.actorID,
                    targetID: nil,
                    metadata: metadata.merging([
                        "request_id": correlation.requestID,
                        "trace_id": correlation.traceID,
                        "source": correlation.source,
                        "actor_type": correlation.actorType ?? "unknown"
                    ]) { current, _ in current }
                )
            )
        } catch {
            // Preserve non-blocking behavior for callers that treat audit as observability, not a business-logic dependency.
        }
    }
}
