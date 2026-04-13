import Foundation

/// Canonical header and payload keys used by rate-limit middleware.
///
/// Centralizing these names prevents accidental drift between middleware paths and
/// keeps response contracts explicit when observability headers expand.
enum RateLimitHeaderContracts {
    enum Auth {
        static let remaining = "X-Auth-RateLimit-Remaining"
        static let reset = "X-Auth-RateLimit-Reset"
        static let retryAfter = "Retry-After"

        static let bypass = "X-Auth-RateLimit-Bypass"
        static let bypassReason = "X-Auth-RateLimit-Bypass-Reason"

        static let policy = "X-Auth-RateLimit-Policy"
        static let policyPath = "X-Auth-RateLimit-Policy-Path"
        static let policyMethod = "X-Auth-RateLimit-Policy-Method"

        static let keyMode = "X-Auth-RateLimit-Key-Mode"
        static let bucketFingerprint = "X-Auth-RateLimit-Bucket-Fingerprint"

        static let exceededError = "auth_rate_limit_exceeded"
    }

    enum Global {
        static let retryAfter = "Retry-After"

        static let bypass = "X-RateLimit-Bypass"
        static let bypassReason = "X-RateLimit-Bypass-Reason"

        static let policy = "X-RateLimit-Policy"
        static let policyPath = "X-RateLimit-Policy-Path"
        static let policyMethod = "X-RateLimit-Policy-Method"

        static let keyMode = "X-RateLimit-Key-Mode"
        static let bucketFingerprint = "X-RateLimit-Bucket-Fingerprint"

        static let exceededError = "rate_limit_exceeded"
    }
}
