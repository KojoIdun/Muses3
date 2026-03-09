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
}
