//
//  SignupInteractor+Helpers.swift
//  Muses3
//
//  Created by Kojo  on 3/10/26.
//
//  Shared helper logic for the shared signup interactor.
//
//  This file exists so:
//  - SignupInteractor.swift can stop growing as one giant multi-step file,
//  - common sanitization and password-rule helpers stay centralized,
//  - step-specific interactor extension files can stay smaller and focused.
//
//  Important:
//  - this file does not introduce a new interactor type,
//  - this file extends the existing SignupInteractor type,
//  - existing referencers should keep calling the same method names.
//

import Foundation // Needed for CharacterSet and String normalization helpers used across signup interactor step files.

extension SignupInteractor { // Extend the existing concrete interactor so shared helpers remain available across step-specific files.

    // MARK: - Shared Sanitization

    func sanitizeEmail(
        _ rawValue: String? // Optional raw email value collected earlier in the signup flow.
    ) -> String? { // Normalizes optional email input before transport so backend uniqueness checks receive canonical data.

        guard let rawValue else { return nil } // Preserve nil when no email was provided so caller can decide whether that is valid for the chosen flow.
        let sanitized = rawValue // Boundary user input is always untrusted and must be normalized before transport.
            .trimmingCharacters(in: .whitespacesAndNewlines) // Remove accidental edge whitespace so pasted emails behave predictably.
            .lowercased(with: Locale(identifier: "en_US_POSIX")) // Normalize case using a stable locale so uniqueness checks remain deterministic.

        return sanitized.isEmpty ? nil : sanitized // Collapse empty-after-trimming values to nil so callers do not treat blank strings as meaningful input.
    }

    func sanitizePhone(
        _ rawValue: String? // Optional raw phone value collected earlier in the signup flow.
    ) -> String? { // Normalizes optional phone input before transport so backend receives a digits-only payload.

        guard let rawValue else { return nil } // Preserve nil when no phone was provided so caller can decide whether that is valid for the chosen flow.
        let digitsOnly = rawValue.filter(\.isNumber) // Keep only digits so formatting characters never cross the transport boundary.
        return digitsOnly.isEmpty ? nil : digitsOnly // Collapse empty-after-filtering values to nil so callers do not treat blank strings as meaningful input.
    }

    // MARK: - Shared Password Rule Helpers

    func containsUppercaseCharacter(
        _ value: String // Candidate password value being checked against the local password policy.
    ) -> Bool { // Returns true when the candidate contains at least one uppercase character.
        value.unicodeScalars.contains { scalar in // Iterate scalar-by-scalar so category checks stay deterministic at the client boundary.
            CharacterSet.uppercaseLetters.contains(scalar) // One uppercase scalar is enough to satisfy this local rule.
        }
    }

    func containsLowercaseCharacter(
        _ value: String // Candidate password value being checked against the local password policy.
    ) -> Bool { // Returns true when the candidate contains at least one lowercase character.
        value.unicodeScalars.contains { scalar in // Iterate scalar-by-scalar so category checks stay deterministic at the client boundary.
            CharacterSet.lowercaseLetters.contains(scalar) // One lowercase scalar is enough to satisfy this local rule.
        }
    }

    func containsNumericCharacter(
        _ value: String // Candidate password value being checked against the local password policy.
    ) -> Bool { // Returns true when the candidate contains at least one numeric character.
        value.unicodeScalars.contains { scalar in // Iterate scalar-by-scalar so numeric checks stay deterministic at the client boundary.
            CharacterSet.decimalDigits.contains(scalar) // One digit is enough to satisfy this local rule.
        }
    }

    func containsSymbolCharacter(
        _ value: String // Candidate password value being checked against the local password policy.
    ) -> Bool { // Returns true when the candidate contains at least one symbol or punctuation character.
        value.unicodeScalars.contains { scalar in // Iterate scalar-by-scalar so symbol checks stay deterministic at the client boundary.
            CharacterSet.symbols.contains(scalar) || CharacterSet.punctuationCharacters.contains(scalar) // Accept either symbol or punctuation because the current product rule treats both as satisfying the symbol requirement.
        }
    }
}
