import Foundation
import Vapor

/// Request body for POST /auth/device-token.
struct RegisterDevicePushTokenRequestDTO: Content, Sendable {
    /// Hex-encoded device push token string.
    let token: String
    /// Platform identifier — "apns" for Apple Push Notification service.
    let platform: String
}

/// Acknowledgement response for successful device token registration.
struct RegisterDevicePushTokenResponseDTO: Content, Sendable {
    let registered: Bool
}
