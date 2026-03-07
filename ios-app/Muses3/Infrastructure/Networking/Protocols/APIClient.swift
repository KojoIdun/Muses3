//
//  APIClient.swift
//  Muses3
//
//  Created by Kojo  on 3/2/26.
//
//  Defines the networking boundary for the application.
//  The Interactor depends on this protocol, not a concrete implementation.
//

import Foundation

// MARK: - APIClient Protocol

/// Defines the minimal authentication contract required by the Auth vertical slice.
/// This protocol intentionally stays small so the Interactor layer only depends
/// on the specific endpoints required for the current feature slice.
protocol APIClient {

    /// Performs authentication against the backend.
    ///
    /// Endpoint:
    /// POST /auth/login
    ///
    /// - Parameter request: The login request DTO containing username and password.
    /// - Returns: A login response DTO containing user/session information.
    /// - Throws: Networking or decoding errors.
    func authenticate(_ request: LoginRequestDTO) async throws -> LoginResponseDTO

    /// Confirms a verification code sent to the user.
    ///
    /// Endpoint:
    /// POST /auth/verify
    ///
    /// This endpoint completes login for accounts that require email or phone verification.
    ///
    /// - Parameter code: The 6-digit OTP verification code.
    /// - Returns: LoginResponseDTO containing the session token if verification succeeds.
    func confirmVerification(userID: UUID, code: String) async throws -> LoginResponseDTO

    /// Requests a new verification code.
    ///
    /// Endpoint:
    /// POST /auth/resend
    ///
    /// This is used when the user taps “Resend Code”.
    func resendVerification(userID: UUID) async throws
}
