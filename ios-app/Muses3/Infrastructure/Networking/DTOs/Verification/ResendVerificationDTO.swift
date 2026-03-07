//
//  ResendVerificationDTO.swift
//  Muses3
//
//  Created by Kojo  on 3/7/26.
//
//  Client request payload for resending a verification code.
//

import Foundation

/// DTO used by the iOS client to request a new verification code.
///
/// This mirrors the backend DTO structure so JSON encoding
/// matches the server contract exactly.
struct ResendVerificationDTO: Encodable {

    /// User identifier requesting a resend.
    let userId: UUID

    /// Verification channel type ("email").
    let type: String
}
