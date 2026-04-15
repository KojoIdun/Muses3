import Foundation
import Fluent
import Vapor

/// Handles registration and lifecycle of device push tokens.
struct DevicePushTokenService {

    /// Upserts a device push token for the given user.
    /// If the token already exists for a different user it is re-associated.
    /// If the token already exists for this user the `updated_at` timestamp is refreshed.
    static func register(
        userID: UUID,
        token: String,
        platform: String,
        req: Request
    ) async throws -> RegisterDevicePushTokenResponseDTO {

        let sanitizedToken = token
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        guard sanitizedToken.isEmpty == false else {
            throw Abort(.badRequest, reason: "Device token must not be empty.")
        }

        let allowedPlatforms: Set<String> = ["apns", "fcm"]
        let sanitizedPlatform = platform.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard allowedPlatforms.contains(sanitizedPlatform) else {
            throw Abort(.badRequest, reason: "Unsupported platform. Expected 'apns' or 'fcm'.")
        }

        // Upsert: re-use an existing row for this token or create a fresh one.
        if let existing = try await DevicePushToken.query(on: req.db)
            .filter(\.$token == sanitizedToken)
            .first() {
            // Re-associate with current user in case it changed (e.g. shared device).
            existing.$user.id = userID
            existing.platform = sanitizedPlatform
            try await existing.save(on: req.db)
        } else {
            let record = DevicePushToken(
                userID: userID,
                token: sanitizedToken,
                platform: sanitizedPlatform
            )
            try await record.save(on: req.db)
        }

        return RegisterDevicePushTokenResponseDTO(registered: true)
    }
}
