//
//  SignupPasswordRequestDTO.swift
//  Muses3
//
//  Client request payload for the signup password step.
//

import Foundation

/// Draft-bound password submission request.
///
/// This mirrors the backend contract used for:
/// POST /auth/signup/password
struct SignupPasswordRequestDTO: Codable, Sendable { // Codable is required for JSON encoding and Sendable keeps it safe across async boundaries.

    /// Active signup draft identity.
    let draftId: UUID

    /// Raw password entered by the user.
    let password: String
}
