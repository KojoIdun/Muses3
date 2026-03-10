//
//  SignupUsernameCheckResponseDTO.swift
//  Muses
//
//  Created by Kojo  on 3/9/26.
//
//  Client response payload returned after checking and reserving a signup username.
//

import Foundation

/// Username reservation response for signup.
///
/// This mirrors the backend contract used for:
/// POST /auth/signup/username/check
struct SignupUsernameCheckResponseDTO: Codable, Sendable { // Codable is required for JSON decoding and Sendable keeps it safe across async boundaries.

    /// Active signup draft identity.
    let draftId: UUID

    /// Accepted visible username.
    let username: String

    /// Canonical normalized username used for server-side uniqueness checks.
    let normalizedUsername: String

    /// Availability result.
    let isAvailable: Bool

    /// Next step the signup UI should show.
    let nextStep: String

    /// Reservation expiration returned by the server.
    let reservationExpiresAt: Date
}
