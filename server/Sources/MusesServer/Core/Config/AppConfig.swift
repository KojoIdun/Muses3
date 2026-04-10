import Foundation
import Vapor

enum AppConfig {
    enum Auth {
        /// Maximum number of concurrently active legacy sessions per user.
        static var maxConcurrentSessions: Int {
            let fallback = 5
            guard let parsed = Environment.get("MAX_CONCURRENT_SESSIONS").flatMap(Int.init) else {
                return fallback
            }
            return max(1, parsed)
        }

        /// Feature flag used during D16 cutover.
        static var disableLegacySessionRefresh: Bool {
            parseBool(Environment.get("AUTH_DISABLE_LEGACY_SESSION_REFRESH"), defaultValue: false)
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
}
