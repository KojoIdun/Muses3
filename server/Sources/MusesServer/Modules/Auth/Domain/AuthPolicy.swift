import Foundation
import Vapor

/// Authentication lifetime and policy guardrails.
///
/// This policy object centralizes lifetime defaults so refresh/session paths
/// don't hardcode values across multiple services.
enum AuthPolicy {
    struct SessionLifetimeSnapshot: Sendable, Equatable {
        let createdAt: Date
        let lastSeenAt: Date
        let now: Date
    }

    struct RefreshFamilyLifetimeSnapshot: Sendable, Equatable {
        let lineageIssuedAt: Date
        let latestTokenIssuedAt: Date
        let tokenExpiresAt: Date
        let now: Date
    }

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
        static let maximumDisplayNameLength = 64
        static let displayNameAllowedCharacters = " .'\"!&,-"

        static let maximumCountryCodeLength = 3
        static let maximumLocationFieldLength = 80

        static let maximumFashionInterests = 10
    }

    /// Maximum lifetime for a refresh-token family lineage.
    /// Default: 30 days.
    static var refreshFamilyAbsoluteLifetime: TimeInterval {
        AppConfig.Auth.refreshFamilyMaxAgeSeconds
    }

    /// Maximum idle lifetime for refresh-family activity.
    ///
    /// Evaluated from the latest active refresh record issue timestamp.
    static var refreshFamilyIdleLifetime: TimeInterval {
        AppConfig.Auth.refreshFamilyIdleTimeoutSeconds
    }

    /// Maximum inactivity window for DB session rows.
    static var sessionIdleLifetime: TimeInterval {
        AppConfig.Auth.sessionIdleTimeoutSeconds
    }

    /// Maximum absolute age for DB session rows.
    static var sessionAbsoluteLifetime: TimeInterval {
        AppConfig.Auth.sessionAbsoluteLifetimeSeconds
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

    /// Returns true only when refresh-family inactivity is still within policy.
    static func isRefreshFamilyWithinIdleLifetime(
        lastIssuedAt: Date,
        now: Date = Date()
    ) -> Bool {
        let idleExpiry = lastIssuedAt.addingTimeInterval(refreshFamilyIdleLifetime)
        return now <= idleExpiry.addingTimeInterval(clockSkewAllowance)
    }

    /// Throws unauthorized when refresh-family inactivity exceeds policy.
    static func enforceRefreshFamilyIdleLifetime(
        lastIssuedAt: Date,
        now: Date = Date()
    ) throws {
        guard isRefreshFamilyWithinIdleLifetime(lastIssuedAt: lastIssuedAt, now: now) else {
            throw Abort(.unauthorized, reason: "Refresh token idle lifetime exceeded")
        }
    }

    /// Returns true only if session idle timeout has not been exceeded.
    static func isSessionWithinIdleLifetime(
        lastSeenAt: Date,
        now: Date = Date()
    ) -> Bool {
        let idleExpiry = lastSeenAt.addingTimeInterval(sessionIdleLifetime)
        return now <= idleExpiry.addingTimeInterval(clockSkewAllowance)
    }

    /// Returns true only if session age is inside absolute-lifetime policy.
    static func isSessionWithinAbsoluteLifetime(
        createdAt: Date,
        now: Date = Date()
    ) -> Bool {
        let absoluteExpiry = createdAt.addingTimeInterval(sessionAbsoluteLifetime)
        return now <= absoluteExpiry.addingTimeInterval(clockSkewAllowance)
    }

    /// Throws unauthorized when session idle boundary is exceeded.
    static func enforceSessionIdleLifetime(
        lastSeenAt: Date,
        now: Date = Date()
    ) throws {
        guard isSessionWithinIdleLifetime(lastSeenAt: lastSeenAt, now: now) else {
            throw Abort(.unauthorized, reason: "Session idle lifetime exceeded")
        }
    }

    /// Throws unauthorized when session absolute-lifetime boundary is exceeded.
    static func enforceSessionAbsoluteLifetime(
        createdAt: Date,
        now: Date = Date()
    ) throws {
        guard isSessionWithinAbsoluteLifetime(createdAt: createdAt, now: now) else {
            throw Abort(.unauthorized, reason: "Session absolute lifetime exceeded")
        }
    }

    /// Evaluates all layered refresh-family constraints in canonical order.
    ///
    /// Order:
    /// 1. Token expiry
    /// 2. Family absolute lifetime
    /// 3. Family idle lifetime
    static func enforceRefreshFamilyLifetime(_ snapshot: RefreshFamilyLifetimeSnapshot) throws {
        try enforceNotExpired(expiresAt: snapshot.tokenExpiresAt, now: snapshot.now)
        try enforceRefreshFamilyAbsoluteLifetime(issuedAt: snapshot.lineageIssuedAt, now: snapshot.now)
        try enforceRefreshFamilyIdleLifetime(lastIssuedAt: snapshot.latestTokenIssuedAt, now: snapshot.now)
    }

    /// Evaluates layered DB session lifetime constraints in canonical order.
    ///
    /// Order:
    /// 1. Absolute session age
    /// 2. Session idle inactivity
    static func enforceSessionLifetime(_ snapshot: SessionLifetimeSnapshot) throws {
        try enforceSessionAbsoluteLifetime(createdAt: snapshot.createdAt, now: snapshot.now)
        try enforceSessionIdleLifetime(lastSeenAt: snapshot.lastSeenAt, now: snapshot.now)
    }
}
