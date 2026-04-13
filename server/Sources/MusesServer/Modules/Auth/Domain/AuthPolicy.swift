import Foundation
import Vapor

/// Authentication lifetime and policy guardrails.
///
/// This policy object centralizes lifetime defaults so refresh/session paths
/// don't hardcode values across multiple services.
enum AuthPolicy {
    enum Verification {
        /// Number of digits in one-time verification codes.
        static let codeLength = 6

        /// Cooldown before another verification code may be requested.
        static let resendCooldown: TimeInterval = 30

        /// Maximum failed verification attempts before requiring a fresh code.
        static let maxAttempts = 5
    }

    enum Signup {
        static let minimumAllowedAgeYears = 13

        static let draftLifetime: TimeInterval = 60 * 60 * 24
        static let usernameReservationLifetime: TimeInterval = 60 * 10

        static let minimumUsernameLength = 3
        static let maximumUsernameLength = 30

        static let minimumPasswordLength = 8
        static let maximumPasswordLength = 32

        static let minimumDisplayNameLength = 1
        static let maximumDisplayNameLength = 30

        static let maximumCountryCodeLength = 3
        static let maximumLocationFieldLength = 80

        static let maximumFashionInterests = 10
    }

    /// Maximum lifetime for a refresh-token family lineage.
    /// Default: 30 days.
    static var refreshFamilyAbsoluteLifetime: TimeInterval {
        AppConfig.Auth.refreshFamilyMaxAgeSeconds
    }

    /// Allowed clock skew for comparing expiration/lifetime windows.
    /// Default: 120 seconds.
    static var clockSkewAllowance: TimeInterval {
        AppConfig.Auth.clockSkewSeconds
    }

    /// Returns true only when the lineage age is still within allowed bounds.
    static func isRefreshFamilyWithinAbsoluteLifetime(
        issuedAt: Date,
        now: Date = Date()
    ) -> Bool {
        let expiry = issuedAt.addingTimeInterval(refreshFamilyAbsoluteLifetime)
        return now <= expiry.addingTimeInterval(clockSkewAllowance)
    }

    /// Throws unauthorized if lineage exceeded absolute lifetime policy.
    static func enforceRefreshFamilyAbsoluteLifetime(
        issuedAt: Date,
        now: Date = Date()
    ) throws {
        guard isRefreshFamilyWithinAbsoluteLifetime(issuedAt: issuedAt, now: now) else {
            throw Abort(.unauthorized, reason: "Refresh token lifetime exceeded")
        }
    }

    /// Returns true only if token expiry has not passed (with skew allowance).
    static func isTokenNotExpired(
        expiresAt: Date,
        now: Date = Date()
    ) -> Bool {
        now <= expiresAt.addingTimeInterval(clockSkewAllowance)
    }

    /// Throws unauthorized when token expiration boundary is exceeded.
    static func enforceNotExpired(
        expiresAt: Date,
        now: Date = Date()
    ) throws {
        guard isTokenNotExpired(expiresAt: expiresAt, now: now) else {
            throw Abort(.unauthorized, reason: "Refresh token expired")
        }
    }
}
