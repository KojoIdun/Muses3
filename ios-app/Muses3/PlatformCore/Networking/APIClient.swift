//
//  APIClient.swift
//  Muses3
//
//  Defines the networking boundary for the application.
//  Interactors depend on this protocol rather than a concrete client.
//

import Foundation

// MARK: - APIClient Protocol

/// Defines the authentication networking contract used by the Auth feature slice.
///
/// The protocol stays intentionally small and only exposes
/// the endpoints required by the current vertical slice.
protocol APIClient {

    /// Performs authentication against the backend.
    ///
    /// Endpoint:
    /// POST /auth/login
    ///
    /// - Parameter request: Login credentials DTO.
    /// - Returns: LoginResponseDTO describing session or verification requirement.
    func authenticate(_ request: LoginRequestDTO) async throws -> LoginResponseDTO

    /// Confirms a verification code.
    ///
    /// Endpoint:
    /// POST /auth/verify
    ///
    /// - Parameters:
    ///   - userID: User attempting verification
    ///   - code: 6 digit verification code
    ///   - type: verification channel ("email" or "phone")
    ///
    /// - Returns: LoginResponseDTO containing session token on success.
    func confirmVerification(
        userID: UUID,
        code: String,
        type: String
    ) async throws -> LoginResponseDTO

    /// Requests a resend of the verification code.
    ///
    /// Endpoint:
    /// POST /auth/resend
    ///
    /// - Parameters:
    ///   - userID: User requesting resend
    ///   - type: verification channel ("email" or "phone")
    func resendVerification(
        userID: UUID,
        type: String
    ) async throws
}
