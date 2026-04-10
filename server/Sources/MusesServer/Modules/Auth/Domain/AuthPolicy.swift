import Foundation
import Vapor

/// Authentication lifetime and policy guardrails.
///
/// This policy object centralizes lifetime defaults so refresh/session paths
/// don't hardcode values across multiple services.
enum AuthPolicy {
    /// Maximum lifetime for a refresh-token family lineage.
    /// Default: 30 days.
    static var refreshFamilyAbsoluteLifetime: TimeInterval {
        let fallback: TimeInterval = 60 * 60 * 24 * 30
        guard let configured = Environment.get("AUTH_REFRESH_FAMILY_MAX_AGE_SECONDS").flatMap(Double.init) else {
            return fallback
        }
        return max(60, configured)
    }

    /// Allowed clock skew for comparing expiration/lifetime windows.
    /// Default: 120 seconds.
    static var clockSkewAllowance: TimeInterval {
        let fallback: TimeInterval = 120
        guard let configured = Environment.get("AUTH_CLOCK_SKEW_SECONDS").flatMap(Double.init) else {
            return fallback
        }
        return max(0, configured)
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
