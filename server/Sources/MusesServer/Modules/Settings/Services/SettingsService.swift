import Foundation
import Vapor

struct SettingsService {
    static func recordPrivacySettingsChange(
        userID: UUID,
        before: [String: String],
        after: [String: String],
        req: Request
    ) async throws {
        var metadata: [String: String] = [
            "module": "settings",
            "change_scope": "privacy",
            "target_type": "user",
            "target_id": userID.uuidString,
            "result": "success",
            "actor_type": "user",
            "request_id": req.correlationContext.requestID,
            "trace_id": req.correlationContext.traceID,
            "source": req.correlationContext.source
        ]
        for (key, value) in sanitize(before) {
            metadata["before_\(key)"] = value
        }
        for (key, value) in sanitize(after) {
            metadata["after_\(key)"] = value
        }

        try await req.application.auditService.record(
            AuditEvent(
                id: UUID(),
                action: "settings.privacy.change",
                occurredAt: Date(),
                actorID: userID,
                targetID: userID,
                metadata: metadata
            )
        )
    }

    private static func sanitize(_ values: [String: String]) -> [String: String] {
        values.reduce(into: [:]) { partialResult, item in
            let key = item.key.lowercased()
            if key.contains("password")
                || key.contains("token")
                || key.contains("secret")
                || key.contains("code")
                || key.contains("email")
                || key.contains("phone")
                || key.contains("destination")
                || key.contains("identifier")
            {
                partialResult[item.key] = "[redacted]"
            } else {
                partialResult[item.key] = item.value
            }
        }
    }
}
