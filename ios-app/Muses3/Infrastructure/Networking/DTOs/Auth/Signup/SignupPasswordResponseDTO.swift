//
//  SignupPasswordResponseDTO.swift
//  Muses3
//
//  Created by Kojo  on 3/9/26.
//
//
//  Client response payload returned after the signup password step succeeds.
//

import Foundation

/// Password-step continuation response for signup.
///
/// This mirrors the backend contract used for:
/// POST /auth/signup/password
struct SignupPasswordResponseDTO: Codable, Sendable { // Codable is required for JSON decoding and Sendable keeps it safe across async boundaries.

    /// Active signup draft identity.
    let draftId: UUID

    /// Next step the signup UI should show.
    let nextStep: String
}
