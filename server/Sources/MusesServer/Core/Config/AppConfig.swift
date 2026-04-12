import Foundation
import Vapor

enum AppConfig {
    enum Auth {
        enum JWT {
            enum BearerValidationFailureMode: String, Equatable {
                case passthrough
                case unauthorized
                case unauthorizedTokenOnly
            }

            enum FailureTelemetryLevel: String, Equatable {
                case none
                case kind
                case kindAndCode
            }

            enum StartupValidationMode: String, Equatable {
                case off
                case warn
                case fail
            }

            static var issuer: String {
                normalizedString(Environment.get("JWT_ISSUER")) ?? "muses-server"
            }

            static var audience: String {
                normalizedString(Environment.get("JWT_AUDIENCE")) ?? "muses-ios"
            }

            static var accessTokenTTLSeconds: Int {
                let fallback = 900
                guard let parsed = Environment.get("JWT_ACCESS_TTL_SECONDS").flatMap(Int.init) else {
                    return fallback
                }
                return max(60, parsed)
            }

            static var activeSigningSecret: String {
                normalizedString(Environment.get("JWT_SIGNING_SECRET")) ?? "dev-signing-secret-change-me"
            }

            static var activeKeyID: String {
                normalizedString(Environment.get("JWT_ACTIVE_KID")) ?? "default"
            }

            /// Optional comma-separated `kid:secret` mappings used during
            /// verification-only windows when rotating active keys.
            static var previousSecretsByKeyID: [String: String] {
                parseKeySecretMap(Environment.get("JWT_PREVIOUS_SIGNING_SECRETS"))
            }

            /// Determines middleware behavior when a bearer token is present but JWT validation fails.
            /// - passthrough: leave request anonymous and continue chain (default for compatibility).
            /// - unauthorized: fail request with 401 to avoid ambiguous anonymous fallback for malformed/stale tokens.
            static var bearerValidationFailureMode: BearerValidationFailureMode {
                guard
                    let raw = normalizedString(Environment.get("JWT_BEARER_FAILURE_MODE"))?.lowercased()
                else {
                    return .passthrough
                }

                switch raw {
                case BearerValidationFailureMode.unauthorized.rawValue, "reject":
                    return .unauthorized
                case "invalid_token_only", "token_only":
                    return .unauthorizedTokenOnly
                case BearerValidationFailureMode.unauthorizedTokenOnly.rawValue:
                    return .unauthorizedTokenOnly
                case BearerValidationFailureMode.passthrough.rawValue:
                    return .passthrough
                default:
                    return .passthrough
                }
            }

            /// Controls JWT bearer validation failure telemetry metadata granularity:
            /// - none: suppress failure kind/code metadata
            /// - kind: emit only normalized failure kind
            /// - kindAndCode: emit kind + specific error code (default)
            static var failureTelemetryLevel: FailureTelemetryLevel {
                guard
                    let raw = normalizedString(Environment.get("JWT_FAILURE_TELEMETRY_LEVEL"))?.lowercased()
                else {
                    return .kindAndCode
                }

                switch raw {
                case FailureTelemetryLevel.none.rawValue, "off":
                    return .none
                case FailureTelemetryLevel.kind.rawValue:
                    return .kind
                case FailureTelemetryLevel.kindAndCode.rawValue, "detailed", "full":
                    return .kindAndCode
                default:
                    return .kindAndCode
                }
            }

            /// Controls startup-time JWT configuration validation behavior.
            /// - off: skip proactive validation
            /// - warn: log configuration failures but allow startup
            /// - fail: abort startup on configuration failure
            static var startupValidationMode: StartupValidationMode {
                guard
                    let raw = normalizedString(Environment.get("JWT_STARTUP_VALIDATION_MODE"))?.lowercased()
                else {
                    return .warn
                }

                switch raw {
                case StartupValidationMode.off.rawValue, "disabled":
                    return .off
                case StartupValidationMode.warn.rawValue, "log":
                    return .warn
                case StartupValidationMode.fail.rawValue, "strict", "enforce":
                    return .fail
                default:
                    return .warn
                }
            }
        }

        enum RateLimit {
            /// Enables auth-route limiter middleware for public auth endpoints.
            ///
            /// Default is `false` to preserve behavior in environments that have not
            /// opted into auth-rate limiting at route registration yet.
            static var enabled: Bool {
                parseBool(Environment.get("AUTH_RATE_LIMIT_ENABLED"), defaultValue: false)
            }

            /// Default limiter budget for auth routes when no per-path override exists.
            static var maxRequests: Int {
                let fallback = 10
                guard let parsed = Environment.get("AUTH_RATE_LIMIT_MAX_REQUESTS").flatMap(Int.init) else {
                    return fallback
                }
                return max(1, parsed)
            }

            /// Default limiter rolling window in seconds.
            static var windowSeconds: TimeInterval {
                let fallback: TimeInterval = 60
                guard let parsed = Environment.get("AUTH_RATE_LIMIT_WINDOW_SECONDS").flatMap(Double.init) else {
                    return fallback
                }
                return max(1, parsed)
            }

            /// Comma-separated per-path overrides in the format:
            /// `/auth/login=5/60,/auth/signup/*=20/300`
            static var policiesRaw: String? {
                normalizedString(Environment.get("AUTH_RATE_LIMIT_POLICIES"))
            }

            /// The middleware selector backend (`in_memory` default, `redis` optional).
            static var backend: String {
                normalizedString(Environment.get("AUTH_RATE_LIMIT_BACKEND")) ?? "in_memory"
            }

            /// Optional Redis URL for future distributed limiter backing store.
            static var redisURL: String? {
                normalizedString(Environment.get("AUTH_RATE_LIMIT_REDIS_URL"))
            }

            /// Optional Redis key prefix (or default if omitted).
            static var redisKeyPrefix: String {
                normalizedString(Environment.get("AUTH_RATE_LIMIT_REDIS_KEY_PREFIX"))
                    ?? AuthRateLimitRedisConfiguration.defaultKeyPrefix
            }
        }

        /// Maximum number of concurrently active sessions per user.
        static var maxConcurrentSessions: Int {
            let fallback = 5
            guard let parsed = Environment.get("MAX_CONCURRENT_SESSIONS").flatMap(Int.init) else {
                return fallback
            }
            return max(1, parsed)
        }

        /// Absolute age cap for a refresh-family lineage in seconds.
        static var refreshFamilyMaxAgeSeconds: TimeInterval {
            let fallback: TimeInterval = 60 * 60 * 24 * 30
            guard let parsed = Environment.get("AUTH_REFRESH_FAMILY_MAX_AGE_SECONDS").flatMap(Double.init) else {
                return fallback
            }
            return max(60, parsed)
        }

        /// Clock skew allowance for auth token comparisons.
        static var clockSkewSeconds: TimeInterval {
            let fallback: TimeInterval = 120
            guard let parsed = Environment.get("AUTH_CLOCK_SKEW_SECONDS").flatMap(Double.init) else {
                return fallback
            }
            return max(0, parsed)
        }

        /// Allow internal actor headers only when explicitly enabled and secreted.
        static var internalActorHeadersEnabled: Bool {
            parseBool(Environment.get("ENABLE_INTERNAL_ACTOR_HEADERS"), defaultValue: false)
        }

        static var internalActorSharedSecret: String? {
            guard let value = Environment.get("INTERNAL_ACTOR_SHARED_SECRET")?.trimmingCharacters(in: .whitespacesAndNewlines),
                value.isEmpty == false
            else {
                return nil
            }
            return value
        }
    }

    private static func parseBool(_ raw: String?, defaultValue: Bool) -> Bool {
        guard let normalized = raw?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
            normalized.isEmpty == false
        else {
            return defaultValue
        }

        if ["1", "true", "yes", "on"].contains(normalized) {
            return true
        }
        if ["0", "false", "no", "off"].contains(normalized) {
            return false
        }

        return defaultValue
    }

    private static func normalizedString(_ raw: String?) -> String? {
        guard let normalized = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
            normalized.isEmpty == false
        else {
            return nil
        }
        return normalized
    }

    /// Parses comma-separated `kid:secret` pairs.
    /// Invalid, blank, or duplicate-kid entries are ignored.
    private static func parseKeySecretMap(_ raw: String?) -> [String: String] {
        guard let raw, raw.isEmpty == false else {
            return [:]
        }

        var parsed: [String: String] = [:]

        for entry in raw.split(separator: ",") {
            let parts = entry.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
            guard parts.count == 2 else { continue }

            let kid = String(parts[0]).trimmingCharacters(in: .whitespacesAndNewlines)
            let secret = String(parts[1]).trimmingCharacters(in: .whitespacesAndNewlines)
            guard kid.isEmpty == false, secret.isEmpty == false else { continue }
            guard parsed[kid] == nil else { continue }

            parsed[kid] = secret
        }

        return parsed
    }
}
