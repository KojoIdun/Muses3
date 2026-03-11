//
//  SignupVerifyCodeDTO.swift
//  Muses3
//
//  Client request payload for verifying a signup draft identifier code.
//

import Foundation

/// Draft-bound verification request.
///
/// This mirrors the backend contract used for:
/// POST /auth/signup/verify
struct SignupVerifyCodeDTO: Codable, Sendable { // Codable is required for JSON encoding and Sendable keeps it safe across async boundaries.

    /// Active signup draft identity.
    let draftId: UUID

    /// User-entered verification code.
    let code: String

    /// Verification channel type.
    ///
    /// Expected values:
    /// - "email"
    /// - "phone"
    let type: String
}
