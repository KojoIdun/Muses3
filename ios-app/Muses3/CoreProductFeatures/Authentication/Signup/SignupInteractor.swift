//
//  SignupInteractor.swift
//  Muses3
//
//  Created by Kojo  on 3/8/26.
//

import Foundation

/// Business-logic boundary for the signup flow.
///
/// This interactor:
/// - sanitizes and validates flow inputs before networking
/// - calls the API client for draft creation
/// - returns typed DTO responses back to the presenter
///
/// It intentionally does not own SwiftUI state or navigation.
protocol SignupInteracting { // Protocol keeps presenter decoupled from the concrete interactor implementation.

    /// Starts the signup draft on the backend.
    func startSignup(
        birthday: Date,
        method: String,
        email: String?,
        phone: String?
    ) async throws -> SignupStartResponseDTO
}

final class SignupInteractor: SignupInteracting { // Concrete interactor for signup draft creation.

    // MARK: - Dependencies

    private let apiClient: any APIClient // Networking boundary dependency used to talk to the backend.

    // MARK: - Init

    init(apiClient: any APIClient) { // Injecting the protocol keeps the interactor testable and decoupled from concrete transport.
        self.apiClient = apiClient // Store client dependency because all backend signup calls depend on it.
    }

    // MARK: - Signup Start

    func startSignup(
        birthday: Date,
        method: String,
        email: String?,
        phone: String?
    ) async throws -> SignupStartResponseDTO {

        let normalizedMethod = method // Boundary user input is always untrusted and must be normalized before transport.
            .trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental edge whitespace so picker or text-based values behave predictably.
            .lowercased(with: Locale(identifier: "en_US_POSIX")) // Normalize case using a stable locale so supported values compare deterministically.

        guard normalizedMethod == "email" || normalizedMethod == "phone" else { // Only allow the two currently supported signup identifier paths.
            throw APIClientError.invalidInput(reason: "Unsupported signup method.") // Typed invalid-input error keeps presenter mapping deterministic.
        }

        let sanitizedEmail = sanitizeEmail(email) // Sanitize optional email once at the interactor boundary so networking receives normalized data.
        let sanitizedPhone = sanitizePhone(phone) // Sanitize optional phone once at the interactor boundary so networking receives normalized data.

        if normalizedMethod == "email" { // Email path requires a real email value and must not proceed with nil.
            guard let sanitizedEmail, sanitizedEmail.isEmpty == false else {
                throw APIClientError.invalidInput(reason: "Email is required.") // Fail fast before network when the flow is incomplete.
            }
        }

        if normalizedMethod == "phone" { // Phone path requires a real phone value and must not proceed with nil.
            guard let sanitizedPhone, sanitizedPhone.isEmpty == false else {
                throw APIClientError.invalidInput(reason: "Phone is required.") // Fail fast before network when the flow is incomplete.
            }
        }

        let request = SignupStartRequestDTO(
            birthday: birthday, // Preserve birthday exactly because server-side age policy remains authoritative.
            method: normalizedMethod, // Send normalized supported signup method.
            email: sanitizedEmail, // Send normalized email when present.
            phone: sanitizedPhone // Send normalized phone when present.
        )

        return try await apiClient.startSignup(request) // Delegate the actual transport call to the API client so interactor stays business-logic focused.
    }

    // MARK: - Helpers

    private func sanitizeEmail(_ raw: String?) -> String? { // Local helper keeps email normalization consistent before the DTO crosses the network boundary.
        guard let raw else { return nil } // Preserve nil when the email path is not selected.
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental pasted edge whitespace.
        guard trimmed.isEmpty == false else { return nil } // Collapse empty strings to nil for one consistent "missing" state.
        return trimmed.lowercased(with: Locale(identifier: "en_US_POSIX")) // Normalize case using a stable locale for deterministic transport.
    }

    private func sanitizePhone(_ raw: String?) -> String? { // Local helper keeps phone normalization consistent before the DTO crosses the network boundary.
        guard let raw else { return nil } // Preserve nil when the phone path is not selected.
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental pasted edge whitespace.
        guard trimmed.isEmpty == false else { return nil } // Collapse empty strings to nil for one consistent "missing" state.
        let filtered = trimmed.filter { character in // Keep only characters currently allowed by the backend normalization policy.
            character.isNumber || character == "+" // Preserve digits and plus sign for normalized phone values.
        }
        guard filtered.isEmpty == false else { return nil } // Collapse unusable phone content to nil for one consistent "missing" state.
        return filtered // Return normalized phone value.
    }
}
