//
//  VaporAPIClient+DeviceToken.swift
//  Muses3
//
//  Implements the device push token registration endpoint.
//

import Foundation

extension VaporAPIClient {

    func registerDevicePushToken(token: String, platform: String) async throws {
        struct Body: Encodable {
            let token: String
            let platform: String
        }
        try await sendEmptySuccessRequest(
            pathComponents: ["auth", "device-token"],
            method: "POST",
            body: Body(token: token, platform: platform),
            requiresAuthorization: true,
            featureArea: .platformCore
        )
    }
}
