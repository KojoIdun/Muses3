import Foundation
import Vapor

/// Shared response-shaping helpers for auth/global rate-limit middleware.
///
/// Why this exists:
/// - keeps header and payload contract logic centralized,
/// - avoids repeated string/header math in middleware paths,
/// - makes future observability/header expansions safer and easier to audit.
enum RateLimitResponseComposer {
    /// Computed values used by throttled responses.
    struct RetryWindow {
        let resetEpochSeconds: String
        let retryAfterSeconds: String

        static func from(resetAt: Date) -> RetryWindow {
            RetryWindow(
                resetEpochSeconds: String(Int(resetAt.timeIntervalSince1970)),
                retryAfterSeconds: String(max(1, Int(resetAt.timeIntervalSinceNow)))
            )
        }
    }

    // MARK: - Auth limiter response contracts

    /// Writes standard auth limiter headers for an allowed response.
    static func applyAuthAllowedHeaders(
        to response: Response,
        remaining: Int,
        resetAt: Date
    ) {
        response.headers.replaceOrAdd(
            name: RateLimitHeaderContracts.Auth.remaining,
            value: String(remaining)
        )

        response.headers.replaceOrAdd(
            name: RateLimitHeaderContracts.Auth.reset,
            value: String(Int(resetAt.timeIntervalSince1970))
        )
    }

    /// Writes standard auth limiter headers for a throttled response.
    static func applyAuthThrottledHeaders(
        to response: Response,
        resetAt: Date
    ) {
        let retryWindow = RetryWindow.from(resetAt: resetAt)

        response.headers.replaceOrAdd(
            name: RateLimitHeaderContracts.Auth.remaining,
            value: "0"
        )

        response.headers.replaceOrAdd(
            name: RateLimitHeaderContracts.Auth.reset,
            value: retryWindow.resetEpochSeconds
        )

        response.headers.replaceOrAdd(
            name: RateLimitHeaderContracts.Auth.retryAfter,
            value: retryWindow.retryAfterSeconds
        )
    }

    /// Encodes canonical auth throttled payload into response body.
    static func encodeAuthThrottledPayload(on response: Response) throws {
        try response.content.encode(["error": RateLimitHeaderContracts.Auth.exceededError])
    }

    /// Writes policy observability headers when enabled.
    static func applyAuthPolicyHeadersIfEnabled(
        to response: Response,
        source: String,
        matchPath: String,
        matchMethod: String,
        enabled: Bool
    ) {
        guard enabled else { return }

        response.headers.replaceOrAdd(
            name: RateLimitHeaderContracts.Auth.policy,
            value: source
        )

        response.headers.replaceOrAdd(
            name: RateLimitHeaderContracts.Auth.policyPath,
            value: matchPath
        )

        response.headers.replaceOrAdd(
            name: RateLimitHeaderContracts.Auth.policyMethod,
            value: matchMethod
        )
    }

    /// Writes auth debug key headers when enabled.
    static func applyAuthBucketDebugHeadersIfEnabled(
        to response: Response,
        mode: String,
        fingerprint: String,
        enabled: Bool
    ) {
        guard enabled else { return }

        response.headers.replaceOrAdd(
            name: RateLimitHeaderContracts.Auth.keyMode,
            value: mode
        )

        response.headers.replaceOrAdd(
            name: RateLimitHeaderContracts.Auth.bucketFingerprint,
            value: fingerprint
        )
    }

    /// Writes auth bypass headers when enabled.
    static func applyAuthBypassHeadersIfEnabled(
        to response: Response,
        emitBypassHeaders: Bool,
        emitBypassReasonHeaders: Bool
    ) {
        guard emitBypassHeaders else { return }

        response.headers.replaceOrAdd(
            name: RateLimitHeaderContracts.Auth.bypass,
            value: "true"
        )

        if emitBypassReasonHeaders {
            response.headers.replaceOrAdd(
                name: RateLimitHeaderContracts.Auth.bypassReason,
                value: "exempt_path"
            )
        }
    }

    // MARK: - Global limiter response contracts

    /// Writes global limiter passthrough headers from GlobalRateLimiter response tuple.
    static func applyGlobalHeaders(
        to response: Response,
        headers: [(name: String, value: String)]
    ) {
        for header in headers {
            response.headers.replaceOrAdd(name: header.name, value: header.value)
        }
    }

    /// Writes standard global limiter throttled headers.
    static func applyGlobalThrottledHeaders(
        to response: Response,
        baseHeaders: [(name: String, value: String)],
        resetAt: Date
    ) {
        applyGlobalHeaders(to: response, headers: baseHeaders)
        let retryWindow = RetryWindow.from(resetAt: resetAt)
        response.headers.replaceOrAdd(
            name: RateLimitHeaderContracts.Global.retryAfter,
            value: retryWindow.retryAfterSeconds
        )
    }

    /// Encodes canonical global throttled payload into response body.
    static func encodeGlobalThrottledPayload(on response: Response) throws {
        try response.content.encode(["error": RateLimitHeaderContracts.Global.exceededError])
    }

    /// Writes global bucket debug headers when enabled.
    static func applyGlobalBucketDebugHeadersIfEnabled(
        to response: Response,
        mode: String,
        fingerprint: String,
        enabled: Bool
    ) {
        guard enabled else { return }

        response.headers.replaceOrAdd(
            name: RateLimitHeaderContracts.Global.keyMode,
            value: mode
        )

        response.headers.replaceOrAdd(
            name: RateLimitHeaderContracts.Global.bucketFingerprint,
            value: fingerprint
        )
    }

    /// Writes global policy headers when enabled.
    static func applyGlobalPolicyHeadersIfEnabled(
        to response: Response,
        source: String,
        matchPath: String,
        matchMethod: String,
        enabled: Bool
    ) {
        guard enabled else { return }

        response.headers.replaceOrAdd(
            name: RateLimitHeaderContracts.Global.policy,
            value: source
        )

        response.headers.replaceOrAdd(
            name: RateLimitHeaderContracts.Global.policyPath,
            value: matchPath
        )

        response.headers.replaceOrAdd(
            name: RateLimitHeaderContracts.Global.policyMethod,
            value: matchMethod
        )
    }

    /// Writes global bypass headers when enabled.
    static func applyGlobalBypassHeadersIfEnabled(
        to response: Response,
        emitBypassHeaders: Bool,
        emitBypassReasonHeaders: Bool
    ) {
        guard emitBypassHeaders else { return }

        response.headers.replaceOrAdd(
            name: RateLimitHeaderContracts.Global.bypass,
            value: "true"
        )

        if emitBypassReasonHeaders {
            response.headers.replaceOrAdd(
                name: RateLimitHeaderContracts.Global.bypassReason,
                value: "exempt_path"
            )
        }
    }
}
