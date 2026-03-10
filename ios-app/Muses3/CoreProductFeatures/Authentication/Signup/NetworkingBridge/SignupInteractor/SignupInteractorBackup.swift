/*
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
//  - calls the API client for username availability
//  - calls the API client for signup verification-code resend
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
        birthday: Date, // Birthday collected earlier in the signup flow.
        method: String, // Selected identifier method, currently email or phone.
        email: String?, // Optional email when email signup was selected.
        phone: String? // Optional phone when phone signup was selected.
    ) async throws -> SignupStartResponseDTO // Returns typed draft-start response from backend.

    /// Verifies the signup draft's identifier code on the backend.
    func verifySignupCode(
        draftId: UUID, // Draft identity used by backend to resolve the active signup attempt.
        code: String, // Raw verification code candidate typed by the user.
        type: String // Channel type, currently expected to be email or phone.
    ) async throws -> SignupVerifyCodeResponseDTO // Returns typed verification response from backend.

    /// Checks and reserves a username for the signup draft on the backend.
    func checkSignupUsername(
        draftId: UUID, // Draft identity used by backend to resolve username reservation ownership.
        username: String // Raw username candidate typed by the user.
    ) async throws -> SignupUsernameCheckResponseDTO // Returns typed username availability/reservation response.

    /// Requests a fresh signup draft verification code from the backend.
    func resendSignupVerificationCode(
        draftId: UUID, // Draft identity used by backend to resolve which verification challenge bucket to refresh.
        type: String // Channel type, currently expected to be email or phone.
    ) async throws -> SignupResendCodeResponseDTO // Returns typed resend response containing authoritative resend timing data.
    
    /// Attaches a password to the active signup draft on the backend.
    func submitSignupPassword(
        draftId: UUID, // Draft identity used by backend to resolve which signup draft should receive the password hash.
        password: String // Raw password typed by the user that must be sanitized and validated before transport.
    ) async throws -> SignupPasswordResponseDTO // Returns typed next-step metadata from the backend.
}

final class SignupInteractor: SignupInteracting { // Concrete interactor for signup draft creation, verification, username checking, and resend behavior.

    // MARK: - Dependencies

    private let apiClient: any APIClient // Networking boundary dependency used to talk to the backend.

    // MARK: - Init

    init(apiClient: any APIClient) { // Injecting the protocol keeps the interactor testable and decoupled from concrete transport.
        self.apiClient = apiClient // Store client dependency because all backend signup calls depend on it.
    }

    // MARK: - Signup Start

    func startSignup(
        birthday: Date, // Birthday collected earlier in the signup flow.
        method: String, // Selected identifier method from the UI.
        email: String?, // Optional email value when email path is selected.
        phone: String? // Optional phone value when phone path is selected.
    ) async throws -> SignupStartResponseDTO { // Starts a backend signup draft after sanitization and validation.

        let normalizedMethod = method // Boundary user input is always untrusted and must be normalized before transport.
            .trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental edge whitespace so picker or text-based values behave predictably.
            .lowercased(with: Locale(identifier: "en_US_POSIX")) // Normalize case using a stable locale so supported values compare deterministically.

        guard normalizedMethod == "email" || normalizedMethod == "phone" else { // Only allow the two currently supported signup identifier paths.
            throw APIClientError.invalidInput(reason: "Unsupported signup method.") // Typed invalid-input error keeps presenter mapping deterministic.
        }

        let sanitizedEmail = sanitizeEmail(email) // Sanitize optional email once at the interactor boundary so networking receives normalized data.
        let sanitizedPhone = sanitizePhone(phone) // Sanitize optional phone once at the interactor boundary so networking receives normalized data.

        if normalizedMethod == "email" { // Email path requires a real email value and must not proceed with nil.
            guard let sanitizedEmail, sanitizedEmail.isEmpty == false else { // Ensure the required email exists after sanitization.
                throw APIClientError.invalidInput(reason: "Email is required.") // Fail fast before network when the flow is incomplete.
            }
        }

        if normalizedMethod == "phone" { // Phone path requires a real phone value and must not proceed with nil.
            guard let sanitizedPhone, sanitizedPhone.isEmpty == false else { // Ensure the required phone exists after sanitization.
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
        draftId: UUID, // Draft identity used by backend to resolve active signup verification context.
        code: String, // Raw verification code candidate typed by the user.
        type: String // Raw verification channel type from flow state.
    ) async throws -> SignupVerifyCodeResponseDTO { // Confirms the draft-bound identifier code on the backend.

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

    // MARK: - Signup Username Check

    func checkSignupUsername(
        draftId: UUID, // Draft identity used by backend to resolve username reservation ownership.
        username: String // Raw username candidate typed by the user.
    ) async throws -> SignupUsernameCheckResponseDTO { // Checks and reserves a username for the draft.

        let sanitizedUsername = username // Username is boundary input and must be normalized before transport.
            .trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental edge whitespace from typed or pasted usernames.
            .lowercased(with: Locale(identifier: "en_US_POSIX")) // Normalize case using a stable locale so uniqueness behavior stays deterministic.

        guard sanitizedUsername.isEmpty == false else { // Reject empty username before the request reaches networking.
            throw APIClientError.invalidInput(reason: "Username is required.") // Typed invalid-input error keeps presenter mapping deterministic.
        }

        let request = SignupUsernameCheckRequestDTO(
            draftId: draftId, // Preserve authoritative draft identity for reservation ownership.
            username: sanitizedUsername // Send normalized username candidate to the backend.
        )

        return try await apiClient.checkSignupUsername(request) // Delegate transport and decoding to the API client so interactor stays business-logic focused.
    }

    // MARK: - Signup Resend Verification Code

    func resendSignupVerificationCode(
        draftId: UUID, // Draft identity used by backend to resolve which challenge bucket should receive a new code.
        type: String // Raw verification channel type from flow state.
    ) async throws -> SignupResendCodeResponseDTO { // Requests a fresh verification code for the active signup draft.

        let normalizedType = type // Verification type is boundary input and must be normalized before transport.
            .trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental edge whitespace from stored or UI-provided values.
            .lowercased(with: Locale(identifier: "en_US_POSIX")) // Normalize case using a stable locale so supported values compare deterministically.

        guard normalizedType == "email" || normalizedType == "phone" else { // Only allow the two currently supported signup verification channels.
            throw APIClientError.invalidInput(reason: "Verification type is required.") // Typed invalid-input error protects against corrupt flow state.
        }

        let request = SignupResendCodeRequestDTO(
            draftId: draftId, // Preserve server-authoritative draft identity for resend ownership.
            type: normalizedType // Send normalized verification channel so backend refreshes the correct challenge bucket.
        )

        return try await apiClient.resendSignupVerificationCode(request) // Delegate transport and decoding to the API client so interactor stays business-logic focused.
    }
    // MARK: - Signup Password

    func submitSignupPassword(
        draftId: UUID, // Draft identity used by backend to resolve which signup draft should receive the password hash.
        password: String // Raw password typed by the user.
    ) async throws -> SignupPasswordResponseDTO { // Attaches a password to the active signup draft after client-side boundary validation.

        let sanitizedPassword = password.trimmingCharacters(in: .whitespacesAndNewlines) // Trim accidental outer whitespace so pasted values do not fail for invisible boundary reasons.

        guard sanitizedPassword.isEmpty == false else { // Empty passwords must be rejected before any request reaches networking.
            throw APIClientError.invalidInput(reason: "Password is required.") // Typed invalid-input error keeps presenter behavior deterministic.
        }

        guard sanitizedPassword.count >= 8 else { // Mirror baseline server minimum length locally so the user gets immediate feedback without an avoidable round trip.
            throw APIClientError.invalidInput(reason: "Password must contain at least 8 characters, one uppercase letter, one lowercase letter, one number, and one symbol.") // Match the requirements-style UX message used by the password screen.
        }

        guard sanitizedPassword.count <= 128 else { // Mirror server maximum length locally so extreme input never leaves the client boundary.
            throw APIClientError.invalidInput(reason: "Password is too long.") // Typed invalid-input error keeps overflow cases deterministic.
        }

        guard containsUppercaseCharacter(sanitizedPassword) else { // Require an uppercase character locally so the field can stay aligned with server truth.
            throw APIClientError.invalidInput(reason: "Password must contain at least 8 characters, one uppercase letter, one lowercase letter, one number, and one symbol.") // Reuse one stable requirements message for the password slice.
        }

        guard containsLowercaseCharacter(sanitizedPassword) else { // Require a lowercase character locally so the field can stay aligned with server truth.
            throw APIClientError.invalidInput(reason: "Password must contain at least 8 characters, one uppercase letter, one lowercase letter, one number, and one symbol.") // Reuse one stable requirements message for the password slice.
        }

        guard containsNumericCharacter(sanitizedPassword) else { // Require a digit locally so the field can stay aligned with server truth.
            throw APIClientError.invalidInput(reason: "Password must contain at least 8 characters, one uppercase letter, one lowercase letter, one number, and one symbol.") // Reuse one stable requirements message for the password slice.
        }

        guard containsSymbolCharacter(sanitizedPassword) else { // Require a symbol locally so the field can stay aligned with server truth.
            throw APIClientError.invalidInput(reason: "Password must contain at least 8 characters, one uppercase letter, one lowercase letter, one number, and one symbol.") // Reuse one stable requirements message for the password slice.
        }

        let request = SignupPasswordRequestDTO(
            draftId: draftId, // Preserve the authoritative draft identity returned by the backend earlier in the signup flow.
            password: sanitizedPassword // Send the minimally sanitized password exactly once across the transport boundary.
        )

        return try await apiClient.submitSignupPassword(request) // Delegate transport and decoding to the API client so the interactor remains a business-logic boundary.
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
    
    /// Returns true when the candidate contains at least one uppercase letter.
    private func containsUppercaseCharacter(_ value: String) -> Bool { // Small helper isolates one local password rule so the interactor remains readable and testable.
        value.unicodeScalars.contains { scalar in // Iterate scalar-by-scalar so category checks stay deterministic at the client boundary.
            CharacterSet.uppercaseLetters.contains(scalar) // One uppercase scalar is enough to satisfy this local rule.
        }
    }

    /// Returns true when the candidate contains at least one lowercase letter.
    private func containsLowercaseCharacter(_ value: String) -> Bool { // Small helper isolates one local password rule so the interactor remains readable and testable.
        value.unicodeScalars.contains { scalar in // Iterate scalar-by-scalar so category checks stay deterministic at the client boundary.
            CharacterSet.lowercaseLetters.contains(scalar) // One lowercase scalar is enough to satisfy this local rule.
        }
    }

    /// Returns true when the candidate contains at least one digit.
    private func containsNumericCharacter(_ value: String) -> Bool { // Small helper isolates one local password rule so the interactor remains readable and testable.
        value.unicodeScalars.contains { scalar in // Iterate scalar-by-scalar so numeric checks stay deterministic at the client boundary.
            CharacterSet.decimalDigits.contains(scalar) // One digit is enough to satisfy this local rule.
        }
    }

    /// Returns true when the candidate contains at least one symbol or punctuation character.
    private func containsSymbolCharacter(_ value: String) -> Bool { // Small helper isolates one local password rule so the interactor remains readable and testable.
        value.unicodeScalars.contains { scalar in // Iterate scalar-by-scalar so symbol checks stay deterministic at the client boundary.
            CharacterSet.symbols.contains(scalar) || CharacterSet.punctuationCharacters.contains(scalar) // Accept either symbol or punctuation because the current product requirement treats both as satisfying the symbol rule.
        }
    }
}
*/
