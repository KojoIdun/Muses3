//
//  LoginEntity.swift
//  Muses3
//
//  VIPER Entity definitions for the Login module.
//  This file is intentionally "pure data + validation" so that:
//  - The View can safely collect raw user input without deciding business rules.
//  - The Interactor can demand validated input (and refuse unsafe/invalid input).
//  - The Presenter can format outcomes for display without knowing networking details.
//
//
//  LoginEntity.swift
//  Muses3
//
//  VIPER Entities for the Login module.
//  This file is intentionally "pure data + validation" only.
//

import Foundation // We need Foundation for Locale, CharacterSet, and Unicode scalar inspection.

// MARK: - LoginEntity Namespace

/// Namespace for Login VIPER entity definitions.
/// We use an enum-as-namespace to group related types without creating instances.
enum LoginEntity { // This scopes all login entities together so other modules don’t pollute global type space.

    // MARK: - Raw Input

    /// Raw user input for login (unsafe by default).
    /// This is what the View collects before we sanitize/validate.
    struct RawInput: Sendable, Equatable { // Sendable helps concurrency safety; Equatable helps testing.
        let username: String // Raw username text as typed/pasted by the user (untrusted).
        let password: String // Raw password text as typed/pasted by the user (untrusted).
    }

    // MARK: - Validated Input

    /// Validated + normalized login input (safe enough to use for business logic).
    /// The Interactor should require this type (not RawInput).
    struct ValidatedInput: Sendable, Equatable { // Value type snapshot for predictable behavior.
        let username: String // Normalized username (lowercase, stripped, validated).
        let password: String // Password after basic validation (kept as-is except trimming rules we define).
    }

    // MARK: - ValidationError

    /// Specific validation failures for login fields.
    /// Conforming to Error fixes the “does not conform to protocol 'Error'” problem.
    enum ValidationError: Error, Sendable, Equatable { // Error conformance allows throwing; Equatable helps tests.
        case emptyUsername // Username missing after trimming/sanitization.
        case invalidUsernameCharacters // Username contains characters we forbid (spaces, control chars, etc.).
        case usernameTooShort(min: Int) // Username length below our minimum.
        case usernameTooLong(max: Int) // Username length above our maximum.
        case emptyPassword // Password missing after trimming/sanitization.
        case passwordTooShort(min: Int) // Password length below our minimum.
        case passwordTooLong(max: Int) // Password length above our maximum.
    }

    // MARK: - Multi-error Wrapper

    /// A single Error value that can carry multiple validation issues.
    /// This avoids ever trying to `throw [ValidationError]`.
    struct ValidationFailures: Error, Sendable, Equatable { // Error lets us throw; Equatable lets us test exact sets.
        let errors: [ValidationError] // Ordered list of issues found during validation.

        init(_ errors: [ValidationError]) { // Dedicated initializer ensures we always wrap intentionally.
            self.errors = errors // Store the errors exactly as computed by validation.
        }
    }

    // MARK: - Validation Policy Constants

    private static let usernameMinLength: Int = AuthInputPolicy.Username.minimumLength // Minimum username length stays aligned with shared auth policy.
    private static let usernameMaxLength: Int = AuthInputPolicy.Username.maximumLength // Maximum username length stays aligned with shared auth policy.
    private static let passwordMinLength: Int = AuthInputPolicy.Password.minimumLength // Minimum password length stays aligned with shared auth policy.
    private static let passwordMaxLength: Int = AuthInputPolicy.Password.maximumLength // Maximum password length stays aligned with shared auth policy.

    // MARK: - Public Validation API

    /// Validates and normalizes a RawInput into ValidatedInput.
    /// - Throws: ValidationFailures containing all issues found, if any.
    static func validate(_ raw: RawInput) throws -> ValidatedInput { // Throws a SINGLE Error type on failure.
        let normalizedUsername = normalizeUsername(raw.username) // Sanitize + force stable lowercase.
        let normalizedPassword = normalizePassword(raw.password) // Sanitize password (minimal changes).

        var issues: [ValidationError] = [] // Collect issues so we can report multiple at once.

        // ---- Username checks ----
        if normalizedUsername.isEmpty { // Empty after trimming/sanitization means user provided no usable value.
            issues.append(.emptyUsername) // Record the specific failure.
        } else { // Only run deeper checks if we have something to check.
            if normalizedUsername.count < usernameMinLength { // Enforce lower bound for usability and policy.
                issues.append(.usernameTooShort(min: usernameMinLength)) // Report min required.
            }
            if normalizedUsername.count > usernameMaxLength { // Enforce upper bound to prevent abuse/layout issues.
                issues.append(.usernameTooLong(max: usernameMaxLength)) // Report max allowed.
            }
            if !isUsernameAllowed(normalizedUsername) { // Reject illegal characters / invisible separators / spaces.
                issues.append(.invalidUsernameCharacters) // Report invalid charset policy breach.
            }
        }

        // ---- Password checks ----
        if normalizedPassword.isEmpty { // Empty password is never acceptable.
            issues.append(.emptyPassword) // Record password missing.
        } else { // Only run length checks if there is content.
            if normalizedPassword.count < passwordMinLength { // Enforce baseline password length.
                issues.append(.passwordTooShort(min: passwordMinLength)) // Report required minimum.
            }
            if normalizedPassword.count > passwordMaxLength { // Prevent extreme payloads.
                issues.append(.passwordTooLong(max: passwordMaxLength)) // Report maximum allowed.
            }
        }

        if !issues.isEmpty { // If any issue was found, we fail validation.
            throw ValidationFailures(issues) // Throw ONE error value that carries MANY issues.
        }

        return ValidatedInput(username: normalizedUsername, password: normalizedPassword) // Return safe, normalized input.
    }

    // MARK: - Username Normalization

    /// Normalizes username in a stable, locale-independent way.
    /// Rules:
    /// - Remove “invisible separators” and control characters
    /// - Trim whitespace/newlines
    /// - Force lowercase using a stable locale
    private static func normalizeUsername(_ rawUsername: String) -> String { // Pure function: input -> normalized output.
        let stripped = stripInvisibleAndControlCharacters(from: rawUsername) // Prevent hidden Unicode causing mismatches.
        let trimmed = stripped.trimmingCharacters(in: .whitespacesAndNewlines) // Remove leading/trailing visible whitespace.
        let stableLocale = Locale(identifier: "en_US_POSIX") // Stable locale avoids Turkish-i and other locale traps.
        let lowered = trimmed.lowercased(with: stableLocale) // Enforce lowercase usernames using stable rules.
        return lowered // Return the canonical username representation.
    }

    // MARK: - Password Normalization

    /// Normalizes password with minimal transformation.
    /// We do NOT lowercase passwords and we avoid aggressive filtering.
    /// We only trim outer whitespace/newlines to avoid accidental paste artifacts.
    private static func normalizePassword(_ rawPassword: String) -> String { // Pure function: input -> normalized output.
        let trimmed = rawPassword.trimmingCharacters(in: .whitespacesAndNewlines) // Common UX: avoid accidental spaces.
        return trimmed // Return password unchanged otherwise (passwords are case-sensitive).
    }

    // MARK: - Allowed Username Character Policy

    /// Returns true if username contains only allowed characters.
    /// Policy (for now):
    /// - ASCII lowercase letters a-z
    /// - digits 0-9
    /// - underscore _
    /// - period .
    ///
    /// NOTE: Because we *normalize to lowercase*, we only accept lowercase here.
    private static func isUsernameAllowed(_ username: String) -> Bool { // Pure policy check.
        for scalar in username.unicodeScalars { // UnicodeScalar iteration ensures we see hidden/control characters too.
            if scalar.properties.isJoinControl { // Reject join controls (ZWJ/ZWNJ) which create invisible differences.
                return false // Hard fail: invisible joiners are not allowed in usernames.
            }
            if CharacterSet.controlCharacters.contains(scalar) { // Reject all control characters.
                return false // Hard fail: control characters are never valid in identifiers.
            }
            if CharacterSet.whitespacesAndNewlines.contains(scalar) { // Reject whitespace anywhere in username.
                return false // Hard fail: usernames cannot include spaces/newlines/tabs.
            }

            let v = scalar.value // Access the scalar numeric value for ASCII range checks.
            let isLowerAZ = (v >= 97 && v <= 122) // 'a'...'z' in ASCII.
            let isDigit = (v >= 48 && v <= 57) // '0'...'9' in ASCII.
            let isUnderscore = (v == 95) // '_' ASCII.
            let isPeriod = (v == 46) // '.' ASCII.

            if !(isLowerAZ || isDigit || isUnderscore || isPeriod) { // Anything else is forbidden by current policy.
                return false // Hard fail: this would cause inconsistent routing/URLs/search keys later.
            }
        }
        return true // All scalars passed our policy checks.
    }

    // MARK: - Invisible / Control Stripping

    /// Removes invisible separators and control characters that commonly break “same looking” strings.
    /// This is where we fix the “invisible separator problem.”
    private static func stripInvisibleAndControlCharacters(from input: String) -> String { // Pure sanitization helper.
        var outputScalars: [UnicodeScalar] = [] // Build a clean scalar array for precise filtering.
        outputScalars.reserveCapacity(input.unicodeScalars.count) // Reserve for performance on longer pastes.

        for scalar in input.unicodeScalars { // Inspect each scalar so we can remove dangerous invisible types.
            if scalar.properties.isJoinControl { // ZWJ / ZWNJ (common “looks same but isn’t” vectors).
                continue // Drop it to prevent identifier spoofing and mismatch bugs.
            }
            if CharacterSet.controlCharacters.contains(scalar) { // Includes NUL and other control chars.
                continue // Drop it because it can break networking, JSON, logs, and persistence.
            }
            // NOTE: We do NOT drop normal spaces here because we handle them by trimming and by username policy check.
            outputScalars.append(scalar) // Keep anything else for now.
        }

        return String(String.UnicodeScalarView(outputScalars)) // Rebuild string from filtered scalars.
    }
}
