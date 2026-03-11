//
//  SignupUsernameCheckRequestDTO.swift
//  Muses3
//
//  Created by Kojo  on 3/9/26.
//

//
//  SignupUsernameCheckRequestDTO.swift
//  Muses3
//
//  Client request payload for checking and reserving a signup username.
//

import Foundation

/// Draft-bound username check request.
///
/// This mirrors the backend contract used for:
/// POST /auth/signup/username/check
struct SignupUsernameCheckRequestDTO: Codable, Sendable { // Codable is required for JSON encoding and Sendable keeps it safe across async boundaries.

    /// Active signup draft identity.
    let draftId: UUID

    /// Raw username proposed by the user.
    let username: String
}
