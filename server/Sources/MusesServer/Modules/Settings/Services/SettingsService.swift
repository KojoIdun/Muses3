import Foundation
import Vapor

struct SettingsService {
    static func recordPrivacySettingsChange(
        userID: UUID,
        before: [String: String],
        after: [String: String],
        req: Request
    ) async throws {
        try await req.application.auditService.record(
            AuditDescriptor(
                action: "settings.privacy.change",
                targetType: "user",
                targetID: userID.uuidString,
                result: "success",
                actorUserID: userID,
                actorType: "user",
                before: AuditRedaction.sanitize(before),
                after: AuditRedaction.sanitize(after),
                metadata: ["module": "settings", "change_scope": "privacy"]
            ),
            on: req
        )
    }
}
