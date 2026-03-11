//
//  VerifyCodeDTO.swift
//  Muses3
//  Created by Kojo Idun
//  Request payload for POST /auth/verify
//

import Foundation // Needed for UUID and JSON encoding.

// DTO used strictly for the network boundary between the iOS app and Vapor backend.
struct VerifyCodeDTO: Encodable {

    /// User identifier returned from login.
    /// Must match the UUID expected by the Vapor backend.
    let userId: UUID

    /// 6-digit verification code entered by the user.
    let code: String

    /// Verification channel type.
    /// Current system supports "email".
    /// Future versions may include "phone".
    let type: String
}
