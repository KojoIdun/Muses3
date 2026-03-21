<<<<<<< codex/audit-subsystems-for-duplicates-in-architecture
struct AuditTrailService: Sendable {
    private let writer: any AuditWriter

    init(writer: any AuditWriter) {
        self.writer = writer
    }

    func record(_ event: AuditEvent) async throws {
        try await writer.write(event)
=======
import Foundation
import Vapor
import CryptoKit

struct AuditTrailService: Sendable {
    let writer: any AuditWriter

    func record(_ descriptor: AuditDescriptor, on req: Request) async throws {
        let correlation = req.correlationContext
        let event = AuditEvent(
            id: UUID(),
            action: descriptor.action,
            occurredAt: Date(),
            actorUserID: descriptor.actorUserID ?? correlation.actorID,
            actorAdminID: descriptor.actorAdminID,
            actorType: descriptor.actorType ?? correlation.actorType ?? (req.authenticatedActor.isAuthenticated ? req.authenticatedActor.type : "anonymous"),
            targetType: descriptor.targetType,
            targetID: descriptor.targetID,
            requestID: correlation.requestID,
            traceID: correlation.traceID,
            ipHash: AuditRedaction.hash(req.remoteAddress?.ipAddress),
            userAgentHash: AuditRedaction.hash(req.headers.first(name: .userAgent)),
            result: descriptor.result,
            reasonCode: descriptor.reasonCode,
            before: descriptor.before.map(AuditPayload.init),
            after: descriptor.after.map(AuditPayload.init),
            metadata: descriptor.metadata.map(AuditPayload.init)
        )
        try await writer.append(event, on: req.db)
    }
    func record(action: String, correlation: CorrelationContext, metadata: [String: String] = [:]) async throws {
        let event = AuditEvent(
            id: UUID(),
            action: action,
            occurredAt: Date(),
            actorUserID: correlation.actorID,
            actorAdminID: nil,
            actorType: correlation.actorType,
            targetType: metadata["target_type"] ?? "unspecified",
            targetID: metadata["target_id"] ?? "unspecified",
            requestID: correlation.requestID,
            traceID: correlation.traceID,
            ipHash: nil,
            userAgentHash: nil,
            result: metadata["result"] ?? "success",
            reasonCode: metadata["reason_code"],
            before: nil,
            after: nil,
            metadata: AuditPayload(AuditRedaction.sanitize(metadata))
        )
        try await writer.append(event, on: nil)
    }

}

struct AuditDescriptor {
    let action: String
    let targetType: String
    let targetID: String
    let result: String
    var actorUserID: UUID? = nil
    var actorAdminID: UUID? = nil
    var actorType: String? = nil
    var reasonCode: String? = nil
    var before: [String: String]? = nil
    var after: [String: String]? = nil
    var metadata: [String: String]? = nil
}

enum AuditRedaction {
    private static let sensitiveKeys: Set<String> = [
        "password", "password_hash", "token", "code", "email", "phone", "user_agent", "ip", "identifier", "destination"
    ]

    static func sanitize(_ value: String?, key: String) -> String? {
        guard let value, value.isEmpty == false else { return nil }
        return sensitiveKeys.contains(key) ? hash(value) : value
    }

    static func sanitize(_ values: [String: String]) -> [String: String] {
        values.reduce(into: [:]) { partial, pair in
            partial[pair.key] = sanitize(pair.value, key: pair.key) ?? pair.value
        }
    }

    static func hash(_ value: String?) -> String? {
        guard let value, value.isEmpty == false else { return nil }
        let digest = SHA256.hash(data: Data(value.utf8))
        return digest.compactMap { String(format: "%02x", $0) }.joined()
>>>>>>> ArchitectureRestructuring
    }
}
