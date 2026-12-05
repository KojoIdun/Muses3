//
//  SignupStartRequestDTO.swift
//  Muses3
//
//  Client request payload used to start a signup draft.
//

import Foundation

/// Mirrors the backend signup-start request contract exactly.
///
/// This DTO is the first client/server boundary for signup.
/// It sends:
/// - birthday
/// - chosen identifier method
/// - email or phone depending on the selected path
struct SignupStartRequestDTO: Codable, Sendable { // Codable is required for JSON encoding and Sendable keeps it safe across async boundaries.

    /// User birthday collected during the first signup step.
    let birthday: Date

    /// Signup identifier method.
    ///
    /// Expected values:
    /// - "email"
    /// - "phone"
    let method: String

    /// Email when the chosen method is email.
    let email: String?

    /// Phone when the chosen method is phone.
    let phone: String?

    var supportsDraftCredential = true
}
