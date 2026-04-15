//
//  AuthDTO.swift
//  Muses3
//
//  Created by Kojo on 3/2/26.
//
//  Data Transfer Objects for authentication.
//  DTOs exist ONLY to cross the network boundary.
//

import Foundation // Needed for Date and Codable support.


// MARK: - LoginRequestDTO

/// DTO sent to the backend when performing login.
/// This must mirror the Vapor login request body exactly.
/// It represents untrusted network input and should be validated
/// before being used inside the app domain.
struct LoginRequestDTO: Codable, Sendable {

    /// Lowercased login identifier from validated input (username/email/phone).
    let username: String

    /// Raw password from the user.
    /// This will be transmitted over HTTPS and verified server-side using bcrypt.
    let password: String
}


// MARK: - LoginResponseDTO

/// DTO returned by the backend on successful authentication.
/// This represents the server's confirmation that a session
/// has been created and a token issued.
struct LoginResponseDTO: Codable, Sendable {

    /// Unique identifier for the authenticated user.
    /// The app converts this into a strongly typed `UserID` value.
    let userId: String

    /// JWT access token for authenticated API calls.
    /// This is nil whenever verification is still required.
    let accessToken: String?

    /// Server-authoritative JWT access token expiration timestamp.
    let accessTokenExpiresAt: Date?

    /// Refresh-family token used to rotate and mint fresh JWT access tokens.
    /// This is nil whenever verification is still required.
    let refreshToken: String?

    /// Server-authoritative refresh token expiration timestamp.
    let refreshTokenExpiresAt: Date?

    /// Indicates the user must verify email/phone before login completes
    let verificationRequired: Bool

    let verificationType: String?

    /// Server-authoritative verification-code expiration for auto-started challenges.
    let verificationExpiresAt: Date?

    /// Server-authoritative resend availability for auto-started challenges.
    let verificationResendAvailableAt: Date?

    /// If multiple channels are available,
    /// server provides all options.
    let availableVerificationTypes: [String]?
}
