//
//  SignupStartResponseDTO.swift
//  Muses
//
//  Client response payload returned after starting a signup draft.
//

import Foundation

/// Mirrors the backend signup-start response contract exactly.
///
/// This tells the client:
/// - which draft was created
/// - which draft token belongs to it
/// - which verification method continues next
/// - which next step should be shown
struct SignupStartResponseDTO: Codable, Sendable { // Codable is required for JSON decoding and Sendable keeps it safe across async boundaries.

    /// Authoritative signup draft identifier.
    let draftId: UUID

    /// Opaque resumable signup draft token.
    let draftToken: String

    /// Selected verification method for this draft.
    let verificationMethod: String

    /// Next step the signup UI should show.
    let nextStep: String

    // Server-authoritative draft expiration timestamp for local resume guards.
    let expiresAt: Date

    /// Server-authoritative OTP expiration for the initial verification challenge.
    let verificationExpiresAt: Date

    /// Server-authoritative resend cooldown completion for the initial verification challenge.
    let resendAvailableAt: Date
}


/// Request payload for moving a signup draft back one step.
struct SignupBackRequestDTO: Codable, Sendable {
    let draftId: UUID
}

/// Response payload for moving a signup draft back one step.
struct SignupBackResponseDTO: Codable, Sendable {
    let draftId: UUID
    let currentStep: String
    let expiresAt: Date
}
