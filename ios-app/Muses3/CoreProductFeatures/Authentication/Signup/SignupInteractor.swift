//
//  SignupInteractor.swift
//  Muses3
//
//  Created by Kojo  on 3/8/26.
//
//  Shared signup business-logic boundary.
//
//  This interactor:
//  - sanitizes and validates flow inputs before networking
//  - calls the API client for draft creation
//  - calls the API client for draft verification
//  - returns typed DTO responses back to the presenter
//
//  It intentionally does not own SwiftUI state or navigation.
//

import Foundation // Needed for Date, UUID, Locale, and String sanitization used by signup requests.

/// Business-logic boundary for the signup flow.
///
/// This protocol keeps the presenter decoupled from the concrete interactor implementation.
protocol SignupInteracting { // Protocol boundary allows tests to inject a fake interactor and keeps presenter logic isolated.

    /// Starts the signup draft on the backend.
    func startSignup(
        birthday: Date,
        method: String,
        email: String?,
        phone: String?
    ) async throws -> SignupStartResponseDTO

    /// Verifies the signup draft's identifier code on the backend.
    func verifySignupCode(
        draftId: UUID,
        code: String,
        type: String
    ) async throws -> SignupVerifyCodeResponseDTO
}

final class SignupInteractor: SignupInteracting { // Concrete interactor for signup draft creation and draft verification.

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

    // MARK: - Signup Verify Code

    func verifySignupCode(
        draftId: UUID,
        code: String,
        type: String
    ) async throws -> SignupVerifyCodeResponseDTO {

        let sanitizedCode = code // Verification code is boundary input and must be normalized before transport.
            .trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental edge whitespace from pasted codes.

        let normalizedType = type // Verification type is boundary input and must be normalized before transport.
            .trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental edge whitespace from picker or stored values.
            .lowercased(with: Locale(identifier: "en_US_POSIX")) // Normalize case using a stable locale so supported values compare deterministically.

        guard sanitizedCode.isEmpty == false else { // Reject empty codes before the request reaches networking.
            throw APIClientError.invalidInput(reason: "Verification code is required.") // Typed invalid-input error keeps presenter mapping deterministic.
        }

        guard normalizedType == "email" || normalizedType == "phone" else { // Only allow the two currently supported verification channel values.
            throw APIClientError.invalidInput(reason: "Verification type is required.") // Typed invalid-input error protects against corrupt flow state.
        }

        let request = SignupVerifyCodeDTO(
            draftId: draftId, // Preserve server-authoritative draft identity for draft-bound verification.
            code: sanitizedCode, // Send normalized OTP candidate for server-side hash comparison.
            type: normalizedType // Send normalized verification channel so backend checks the correct challenge bucket.
        )

        return try await apiClient.confirmSignupVerification(request) // Delegate transport and decoding to the API client so interactor stays business-logic focused.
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
