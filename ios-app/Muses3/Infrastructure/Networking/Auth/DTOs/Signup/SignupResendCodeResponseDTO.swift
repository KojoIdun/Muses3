//
//  SignupResendCodeResponseDTO.swift
//  Muses3
//
//  Created by Kojo  on 3/10/26.
//

import Foundation // Needed for UUID and Date used by the resend response payload.

/// Response payload for signup draft resend-code requests.
struct SignupResendCodeResponseDTO: Decodable {

    let draftId: UUID // Echoes the active signup draft so the client can preserve continuity.
    let verificationExpiresAt: Date // Server-authoritative OTP expiration timestamp, even if UI does not render a countdown.
    let resendAvailableAt: Date // Server-authoritative resend cooldown completion time.

    private enum CodingKeys: String, CodingKey {
        case draftId
        case verificationExpiresAt = "expiresAt"
        case resendAvailableAt
    }
}
