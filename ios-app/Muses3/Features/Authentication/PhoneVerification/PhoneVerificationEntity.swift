//
//  PhoneVerificationEntity.swift
//  Muses3
//
//  Created by Kojo  on 3/7/26.
//
//  Defines the validation entities for the PhoneVerification feature.
//

import Foundation // Needed for String handling and CharacterSet checks used by validation.

// MARK: - PhoneVerificationEntity Namespace

enum PhoneVerificationEntity { // Enum namespace avoids polluting the global type space while grouping verification-specific value types.

    // MARK: - Raw Code Input

    struct RawCodeInput { // Raw user input is intentionally untrusted until validated.
        let value: String // Stores the exact text entered by the user so validation can sanitize and inspect it.

        init(_ value: String) { // Lightweight initializer keeps raw boundary input construction simple.
            self.value = value // Preserve the raw text exactly as typed so validation can decide what is acceptable.
        }
    }

    // MARK: - Verified Code

    struct VerifiedCode { // VerifiedCode represents a code that passed validation and is safe for the interactor to use.
        let value: String // Stores the sanitized 6-digit verification code.

        init?(_ raw: RawCodeInput) { // Failable initializer ensures invalid input never becomes a verified domain value.

            let trimmed = raw.value.trimmingCharacters(in: .whitespacesAndNewlines) // Remove surrounding whitespace so pasted codes behave predictably.
            let digitsOnly = CharacterSet.decimalDigits // Define the allowed character set because OTP codes must be numeric only.

            guard trimmed.count == SignupInputPolicy.verificationCodeLength else { // Enforce configured OTP length because the backend expects a fixed-length code.
                return nil // Refuse construction so invalid user input cannot move deeper into the pipeline.
            }

            guard trimmed.unicodeScalars.allSatisfy({ digitsOnly.contains($0) }) else { // Ensure every character is a decimal digit so letters/symbols are rejected early.
                return nil // Refuse construction so malformed codes never reach the interactor.
            }

            self.value = trimmed // Persist the sanitized validated code because it is now safe for backend submission.
        }
    }
}
