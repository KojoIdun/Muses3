//
//  VerificationResponseDTO.swift
//  Muses3
//
//  Created by Kojo  on 3/5/26.
//

import Foundation

/// Response returned after resending an existing-user verification code.
///
/// These timestamps come directly from the backend so the client can drive OTP
/// expiry and resend cooldown UI from server-authoritative values.
struct VerificationResponseDTO: Decodable, Sendable {
    let channel: String
    let expiresAt: Date
    let resendAvailableAt: Date
}
