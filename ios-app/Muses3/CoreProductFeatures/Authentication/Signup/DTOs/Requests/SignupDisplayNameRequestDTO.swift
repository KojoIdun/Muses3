//
//  Untitled.swift
//  Muses3
//
//  Created by Kojo  on 3/11/26.
//

import Foundation // Needed for UUID because the request must identify which signup draft is being updated.

/// Request payload for attaching a display name to an existing signup draft.
///
/// This DTO is used only at the client transport boundary.
/// It should not contain presentation logic or local validation rules.
struct SignupDisplayNameRequestDTO: Codable, Sendable { // Codable enables JSON encoding for the API client and Sendable keeps concurrency use explicit.

    /// Identifies the signup draft that is currently on the display-name step.
    let draftId: UUID // Draft identity is required so the backend can update the correct in-progress signup draft.

    /// Raw display name entered by the user.
    let displayName: String // Raw boundary input is carried here and will be sanitized again at the API client boundary before transport.
}
