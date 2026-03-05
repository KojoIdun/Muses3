//
//  AuthDTO.swift
//  Muses3
//
//  Created by Kojo  on 3/2/26.
//
//  Data Transfer Objects for authentication.
//  DTOs exist ONLY to cross the network boundary.
//

import Foundation // Needed for Date and Codable.

// MARK: - LoginRequestDTO

/// DTO sent to the backend when performing login.
/// This should mirror your Vapor request body.
struct LoginRequestDTO: Codable, Sendable { // Codable allows encoding to JSON; Sendable future-proofs concurrency.

    let username: String // Lowercased username from validated input.
    let password: String // Raw password (validated but not normalized beyond trimming).
}

// MARK: - LoginResponseDTO

/// DTO returned by the backend on successful authentication.
/// This mirrors the Vapor login response shape.
struct LoginResponseDTO: Codable, Sendable { // Codable allows JSON decoding; Sendable for concurrency safety.

    let userId: String // Raw user ID from backend (will be converted to UserID domain type).
}
