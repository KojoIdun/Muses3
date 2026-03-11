//
//  SignupDisplayNameResponseDTO.swift
//  Muses3
//
//  Created by Kojo  on 3/11/26.
//

import Foundation // Needed for UUID because the backend echoes the updated signup draft identity.

/// Response payload returned after successful signup display-name submission.
struct SignupDisplayNameResponseDTO: Codable, Sendable { // Codable enables JSON decoding from the API client and Sendable keeps concurrency use explicit.

    /// The signup draft that was successfully updated.
    let draftId: UUID // Echoed draft identity lets the client keep continuity stable across signup steps.

    /// The exact display name value the server accepted after sanitization.
    let displayName: String // Server-accepted display name keeps client state aligned with persisted server truth.

    /// The next signup step the client should move to.
    let nextStep: String // Backend-authoritative next-step value keeps flow progression synchronized across client and server.
}
