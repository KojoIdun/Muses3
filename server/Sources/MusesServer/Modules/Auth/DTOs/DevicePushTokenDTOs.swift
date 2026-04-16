import Foundation
import Vapor

struct RegisterDevicePushTokenRequestDTO: Content, Sendable {
    let token: String
    let platform: String
}

struct RegisterDevicePushTokenResponseDTO: Content, Sendable {
    let registered: Bool
}
