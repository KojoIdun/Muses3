import Fluent
import Foundation
import Vapor

enum SessionAuditService {
    static func record(
        userID: UUID,
        sessionID: UUID?,
        eventType: String,
        metadata: [String: String],
        on db: any Database,
        logger: Logger
    ) async {
        do {
            let normalized = normalizeMetadata(metadata)
            let record = SessionAuditRecord(
                userID: userID,
                sessionID: sessionID,
                eventType: eventType,
                metadataJSON: normalized,
                occurredAt: Date()
            )
            try await record.save(on: db)
        } catch {
            logger.warning("session.audit.record_failed", metadata: [
                "user_id": .string(userID.uuidString),
                "event_type": .string(eventType),
                "error": .string(String(describing: error))
            ])
        }
    }

    static func normalizeMetadata(_ metadata: [String: String]) -> [String: String] {
        var result: [String: String] = [:]

        for (key, value) in metadata {
            let normalizedKey = key
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased()
                .replacingOccurrences(of: " ", with: "_")

            guard normalizedKey.isEmpty == false else {
                continue
            }

            let normalizedValue = value
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .prefix(256)

            result[String(normalizedKey.prefix(64))] = String(normalizedValue)
        }

        return result
    }
}
