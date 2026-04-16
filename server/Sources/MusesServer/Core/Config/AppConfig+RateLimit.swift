import Foundation
import Vapor

extension AppConfig {
    enum RateLimit {
        enum TelemetryMode: String, Equatable {
            case off
            case basic
            case basicWithFingerprint
        }


        enum SubjectMode: String, Equatable {
            case actorThenForwarded
            case actorThenRemoteOnly
            case remoteOnly
        }
        static var enabled: Bool {
            parseBool(Environment.get("GLOBAL_RATE_LIMIT_ENABLED"), defaultValue: true)
        }

        static var defaultLimitPerWindow: Int {
            let fallback = 120
            guard let parsed = Environment.get("GLOBAL_RATE_LIMIT_PER_WINDOW").flatMap(Int.init) else {
                return fallback
            }
            return max(1, parsed)
        }

        static var defaultWindowSeconds: Int {
            let fallback = 60
            guard let parsed = Environment.get("GLOBAL_RATE_LIMIT_WINDOW_SECONDS").flatMap(Int.init) else {
                return fallback
            }
            return max(1, parsed)
        }

        /// Optional comma-separated per-route policy overrides.
        /// Format: `/path=limit/window`, `/prefix/*=limit/window`, `METHOD:/path=limit/window`
        static var policiesRaw: String? {
            normalizedString(Environment.get("GLOBAL_RATE_LIMIT_POLICIES"))
        }

        /// Comma-separated literal or prefix (`*`) path exemptions from global limiter.
        /// Example: `/health,/compliance/*`
        static var exemptPaths: [String] {
            guard let raw = normalizedString(Environment.get("GLOBAL_RATE_LIMIT_EXEMPT_PATHS")) else {
                return ["/health"]
            }

            let parsed = parseExemptPaths(raw)
            return parsed.isEmpty ? ["/health"] : parsed
        }

        private static func parseExemptPaths(_ raw: String) -> [String] {
            var output: [String] = []
            var seen: Set<String> = []

            for entry in raw.split(separator: ",", omittingEmptySubsequences: true) {
                var candidate = String(entry).trimmingCharacters(in: .whitespacesAndNewlines)
                guard candidate.isEmpty == false else { continue }

                let isPrefix = candidate.hasSuffix("*")
                if isPrefix {
                    candidate = String(candidate.dropLast()).trimmingCharacters(in: .whitespacesAndNewlines)
                    guard candidate.isEmpty == false else { continue }
                }

                if candidate.hasPrefix("/") == false {
                    candidate = "/\(candidate)"
                }

                if candidate.count > 1 {
                    while candidate.hasSuffix("/") {
                        candidate.removeLast()
                    }
                }

                let normalized = isPrefix ? "\(candidate)*" : candidate
                if seen.contains(normalized) {
                    continue
                }

                seen.insert(normalized)
                output.append(normalized)
            }

            return output
        }

        static var backend: String {
            normalizedString(Environment.get("GLOBAL_RATE_LIMIT_BACKEND")) ?? "in_memory"
        }

        static var redisURL: String? {
            normalizedString(Environment.get("GLOBAL_RATE_LIMIT_REDIS_URL"))
        }

        static var redisKeyPrefix: String {
            normalizedString(Environment.get("GLOBAL_RATE_LIMIT_REDIS_KEY_PREFIX"))
                ?? GlobalRateLimitRedisConfiguration.defaultKeyPrefix
        }

        static var subjectMode: SubjectMode {
            guard let raw = normalizedString(Environment.get("GLOBAL_RATE_LIMIT_SUBJECT_MODE"))?.lowercased() else {
                return .actorThenForwarded
            }

            switch raw {
            case SubjectMode.actorThenForwarded.rawValue.lowercased(), "actor_forwarded", "default":
                return .actorThenForwarded
            case SubjectMode.actorThenRemoteOnly.rawValue.lowercased(), "actor_remote", "remote_no_forwarded":
                return .actorThenRemoteOnly
            case SubjectMode.remoteOnly.rawValue.lowercased(), "remote_only":
                return .remoteOnly
            default:
                return .actorThenForwarded
            }
        }

        static var trustForwardedForHeader: Bool {
            parseBool(Environment.get("GLOBAL_RATE_LIMIT_TRUST_X_FORWARDED_FOR"), defaultValue: true)
        }

        /// Emits explicit bypass marker headers for global exempt paths.
        /// Defaults false to preserve existing response headers by default.
        static var emitBypassHeaders: Bool {
            parseBool(Environment.get("GLOBAL_RATE_LIMIT_EMIT_BYPASS_HEADERS"), defaultValue: false)
        }

        /// Emits explicit bypass reason headers for global exempt paths.
        /// Defaults false so existing response header shape remains unchanged unless enabled.
        static var emitBypassReasonHeaders: Bool {
            parseBool(Environment.get("GLOBAL_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS"), defaultValue: false)
        }

        /// Emits optional global limiter key-mode/fingerprint diagnostics headers.
        /// Defaults false to preserve header contracts unless explicitly enabled.
        static var emitBucketDebugHeaders: Bool {
            parseBool(Environment.get("GLOBAL_RATE_LIMIT_EMIT_BUCKET_DEBUG_HEADERS"), defaultValue: false)
        }

        /// Emits global limiter policy headers (`default`/`exact`/`prefix`/`exempt`/`disabled`) for diagnostics.
        /// Defaults false to preserve response header shape unless explicitly enabled.
        static var emitPolicyHeaders: Bool {
            parseBool(Environment.get("GLOBAL_RATE_LIMIT_EMIT_POLICY_HEADERS"), defaultValue: false)
        }

        /// Number of consecutive global throttles required before cooldown
        /// activation for a limiter key.
        ///
        /// Default `0` keeps cooldown disabled for backward compatibility.
        static var throttleCooldownThreshold: Int {
            let fallback = 0
            guard let parsed = Environment.get("GLOBAL_RATE_LIMIT_THROTTLE_COOLDOWN_THRESHOLD").flatMap(Int.init) else {
                return fallback
            }
            return max(0, parsed)
        }

        /// Cooldown duration in seconds once global cooldown threshold is hit.
        ///
        /// Default `0` keeps cooldown behavior disabled.
        static var throttleCooldownSeconds: TimeInterval {
            let fallback: TimeInterval = 0
            guard let parsed = Environment.get("GLOBAL_RATE_LIMIT_THROTTLE_COOLDOWN_SECONDS").flatMap(Double.init) else {
                return fallback
            }
            return max(0, parsed)
        }

        /// Controls request-log metadata written by global limiter middleware.
        static var telemetryMode: TelemetryMode {
            guard let raw = normalizedString(Environment.get("GLOBAL_RATE_LIMIT_TELEMETRY_MODE"))?.lowercased() else {
                return .basic
            }

            switch raw {
            case TelemetryMode.off.rawValue:
                return .off
            case TelemetryMode.basic.rawValue:
                return .basic
            case TelemetryMode.basicWithFingerprint.rawValue.lowercased(), "basic_with_fingerprint", "fingerprint":
                return .basicWithFingerprint
            default:
                return .basic
            }
        }
    }
}
