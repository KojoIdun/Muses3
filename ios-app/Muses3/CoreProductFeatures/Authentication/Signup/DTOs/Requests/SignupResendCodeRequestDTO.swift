//
//  SignupResendCodeRequestDTO.swift
//  Muses3
//
//  Created by Kojo  on 3/10/26.
//

import Foundation // Needed for UUID used by the resend request payload.


/// Request payload for resending a signup draft verification code.
struct SignupResendCodeRequestDTO: Codable, Sendable {

    let draftId: UUID // Identifies which signup draft needs a fresh verification challenge.
    let type: String // Channel type, currently expected to be "email" or "phone".
}
