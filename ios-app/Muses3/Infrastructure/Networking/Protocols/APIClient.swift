//
//  APIClient.swift
//  Muses3
//
//  Created by Kojo  on 3/2/26.
//
//  Defines the networking boundary for the application.
//  The Interactor depends on this protocol, not a concrete implementation.
//

import Foundation // Needed for async support and Date handling.

// MARK: - APIClient Protocol

/// Defines the minimal authentication contract required by the Login vertical slice.
/// We keep this protocol extremely small to respect vertical completion discipline.
protocol APIClient { // Protocol instead of concrete type so we can inject mocks and real implementations later.

    /// Performs authentication against the backend.
    ///
    /// - Parameter request: The login request DTO containing username and password.
    /// - Returns: A login response DTO containing user/session information.
    /// - Throws: Networking or decoding errors.
    func authenticate(_ request: LoginRequestDTO) async throws -> LoginResponseDTO
        
}
