import Foundation
import Fluent
import Vapor

struct DevicePushTokenService {
    static func register(
        userID: UUID,
        token: String,
        platform: String,
        req: Request
    ) async throws -> RegisterDevicePushTokenResponseDTO {
        let sanitizedToken = token.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard sanitizedToken.isEmpty == false else {
            throw Abort(.badRequest, reason: "Device token must not be empty.")
        }
        let allowedPlatforms: Set<String> = ["apns", "fcm"]
        let sanitizedPlatform = platform.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard allowedPlatforms.contains(sanitizedPlatform) else {
            throw Abort(.badRequest, reason: "Unsupported platform. Expected 'apns' or 'fcm'.")
        }
        if let existing = try await DevicePushToken.query(on: req.db)
            .filter(\.$token == sanitizedToken)
            .first() {
            existing.$user.id = userID
            existing.platform = sanitizedPlatform
            try await existing.save(on: req.db)
        } else {
            let record = DevicePushToken(userID: userID, token: sanitizedToken, platform: sanitizedPlatform)
            try await record.save(on: req.db)
        }
        return RegisterDevicePushTokenResponseDTO(registered: true)
    }
}
