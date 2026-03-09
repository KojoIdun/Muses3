//
//  SignupVerifyCodeResponseDTO.swift
//  Muses3
//
//  Client response payload returned after verifying a signup draft identifier code.
//

import Foundation

/// Draft verification continuation response.
///
/// This mirrors the backend contract used for:
/// POST /auth/signup/verify
struct SignupVerifyCodeResponseDTO: Codable, Sendable { // Codable is required for JSON decoding and Sendable keeps it safe across async boundaries.

    /// Active signup draft identity.
    let draftId: UUID

    /// Whether identifier verification succeeded.
    let identifierVerified: Bool

    /// Next step the signup UI should show.
    let nextStep: String
}
