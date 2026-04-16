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
                    return .fail
                }

                switch raw {
                case StartupValidationMode.off.rawValue, "disabled":
                    return .off
                case StartupValidationMode.warn.rawValue, "log":
                    return .warn
                case StartupValidationMode.fail.rawValue, "strict", "enforce":
                    return .fail
                default:
                    return .fail
                }
            }
        }

        enum RateLimit {
            enum Profile: String, Equatable {
                case conservative
                case strict
                case custom
            }

            enum SubjectMode: String, Equatable {
                case remoteOnly
                case forwardedOrRemote
            }

            enum KeyMode: String, Equatable {
                case subjectOnly
                case pathOnly
                case methodAndPath
            }

            enum TelemetryMode: String, Equatable {
                case off
                case basic
                case basicWithFingerprint
            }

            /// Enables auth-route limiter middleware for public auth endpoints.
            ///
            /// Default is `false` to preserve behavior in environments that have not
            /// opted into auth-rate limiting at route registration yet.
            static var enabled: Bool {
                parseBool(Environment.get("AUTH_RATE_LIMIT_ENABLED"), defaultValue: false)
            }

            /// Optional profile for shipping starter auth-rate-limit policies.
            /// - conservative: lower-friction defaults for gradual rollout
            /// - strict: tighter login/signup controls for elevated abuse windows
            /// - custom: requires explicit `AUTH_RATE_LIMIT_POLICIES`
            static var profile: Profile {
                guard let raw = normalizedString(Environment.get("AUTH_RATE_LIMIT_PROFILE"))?.lowercased() else {
                    return .conservative
                }

                switch raw {
                case Profile.conservative.rawValue:
                    return .conservative
                case Profile.strict.rawValue:
                    return .strict
                case Profile.custom.rawValue:
                    return .custom
                default:
                    return .conservative
                }
            }

            /// Effective policy map source used by auth route-limiter middleware.
            ///
            /// Precedence:
            /// 1) explicit `AUTH_RATE_LIMIT_POLICIES`
            /// 2) profile-derived defaults (unless profile is `custom`)
            static var effectivePoliciesRaw: String? {
                if let configured = policiesRaw {
                    return configured
                }

                switch profile {
                case .custom:
                    return nil
                case .conservative:
                    return conservativePoliciesRaw
                case .strict:
                    return strictPoliciesRaw
                }
            }

            private static var conservativePoliciesRaw: String {
                [
                    "/auth/login=8/60",
                    "/auth/verify=8/60",
                    "/auth/resend=4/300",
                    "/auth/signup/start=4/300",
                    "/auth/signup/resend=4/300"
                ].joined(separator: ",")
            }

            private static var strictPoliciesRaw: String {
                [
                    "/auth/login=4/60",
                    "/auth/verify=4/60",
                    "/auth/resend=2/300",
                    "/auth/signup/start=2/300",
                    "/auth/signup/verify=3/300",
                    "/auth/signup/resend=2/300",
                    "/auth/signup/username/check=8/300"
                ].joined(separator: ",")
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

            /// Optional auth-limiter exemption paths (exact or prefix `*`).
            /// Example: `/auth/health,/auth/public/*`
            static var exemptPaths: [String] {
                guard let raw = normalizedString(Environment.get("AUTH_RATE_LIMIT_EXEMPT_PATHS")) else {
                    return []
                }

                return parseExemptPaths(raw)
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
                    guard seen.contains(normalized) == false else { continue }
                    seen.insert(normalized)
                    output.append(normalized)
                }

                return output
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

            /// Defines how auth limiter keys derive client network identity.
            /// Default remains remote-only to preserve existing behavior.
            static var subjectMode: SubjectMode {
                guard let raw = normalizedString(Environment.get("AUTH_RATE_LIMIT_SUBJECT_MODE"))?.lowercased() else {
                    return .remoteOnly
                }

                switch raw {
                case SubjectMode.remoteOnly.rawValue.lowercased(), "remote_only":
                    return .remoteOnly
                case SubjectMode.forwardedOrRemote.rawValue.lowercased(), "forwarded", "xff":
                    return .forwardedOrRemote
                default:
                    return .remoteOnly
                }
            }

            /// Defines whether auth limiter buckets are shared per-path or split by method+path.
            /// Default remains path-only to preserve compatibility with existing deployments.
            static var keyMode: KeyMode {
                guard let raw = normalizedString(Environment.get("AUTH_RATE_LIMIT_KEY_MODE"))?.lowercased() else {
                    return .pathOnly
                }

                switch raw {
                case KeyMode.subjectOnly.rawValue.lowercased(), "subject", "subject_only":
                    return .subjectOnly
                case KeyMode.pathOnly.rawValue.lowercased(), "path", "path_only":
                    return .pathOnly
                case KeyMode.methodAndPath.rawValue.lowercased(), "method_path", "methodandpath":
                    return .methodAndPath
                default:
                    return .pathOnly
                }
            }

            /// Trusts `X-Forwarded-For` when subject mode is forwarded-enabled.
            /// Defaults false to avoid spoofable-header dependence in public deployments.
            static var trustForwardedForHeader: Bool {
                parseBool(Environment.get("AUTH_RATE_LIMIT_TRUST_X_FORWARDED_FOR"), defaultValue: false)
            }

            /// Emits explicit bypass marker headers for exempt auth paths.
            /// Defaults false to preserve prior response-header shape by default.
            static var emitBypassHeaders: Bool {
                parseBool(Environment.get("AUTH_RATE_LIMIT_EMIT_BYPASS_HEADERS"), defaultValue: false)
            }

            /// Emits explicit bypass reason headers for exempt auth paths.
            /// Defaults false so existing header contracts remain unchanged unless opted in.
            static var emitBypassReasonHeaders: Bool {
                parseBool(Environment.get("AUTH_RATE_LIMIT_EMIT_BYPASS_REASON_HEADERS"), defaultValue: false)
            }

            /// Emits policy-source headers (`default`/`exact`/`prefix`/`exempt`) for auth-limiter responses.
            /// Defaults false to preserve existing response header shapes unless explicitly enabled.
            static var emitPolicyHeaders: Bool {
                parseBool(Environment.get("AUTH_RATE_LIMIT_EMIT_POLICY_HEADERS"), defaultValue: false)
            }

            /// Emits additional auth limiter diagnostics headers that expose key mode and
            /// an obfuscated bucket fingerprint (never the raw subject key).
            /// Defaults false to avoid header-shape drift unless explicitly enabled.
            static var emitBucketDebugHeaders: Bool {
                parseBool(Environment.get("AUTH_RATE_LIMIT_EMIT_BUCKET_DEBUG_HEADERS"), defaultValue: false)
            }

            /// Approximate cleanup sampling rate per 1000 requests.
            ///
            /// A value of 1 means ~0.1% of requests trigger opportunistic in-memory
            /// limiter cleanup. Set to 0 to disable request-path cleanup sampling.
            static var cleanupSampleRatePermille: Int {
                let fallback = 1
                guard let parsed = Environment.get("AUTH_RATE_LIMIT_CLEANUP_SAMPLE_RATE_PERMILLE").flatMap(Int.init) else {
                    return fallback
                }
                return min(1_000, max(0, parsed))
            }

            /// Cleanup horizon in seconds used by opportunistic auth limiter sweeps.
            static var cleanupIntervalSeconds: TimeInterval {
                let fallback: TimeInterval = 300
                guard let parsed = Environment.get("AUTH_RATE_LIMIT_CLEANUP_INTERVAL_SECONDS").flatMap(Double.init) else {
                    return fallback
                }
                return max(30, parsed)
            }

            /// Upper bound for how many auth-limiter keys can be retained in memory.
            static var maxTrackedKeys: Int {
                let fallback = 50_000
                guard let parsed = Environment.get("AUTH_RATE_LIMIT_MAX_TRACKED_KEYS").flatMap(Int.init) else {
                    return fallback
                }
                return max(100, parsed)
            }

            /// Upper bound for per-key timestamp history retained in rolling windows.
            static var maxTimestampsPerKey: Int {
                let fallback = 256
                guard let parsed = Environment.get("AUTH_RATE_LIMIT_MAX_TIMESTAMPS_PER_KEY").flatMap(Int.init) else {
                    return fallback
                }
                return max(8, parsed)
            }

            /// Number of consecutive throttled decisions required before a cooldown
            /// window is activated for a key.
            ///
            /// Default `0` keeps cooldown logic disabled to preserve current behavior.
            static var throttleCooldownThreshold: Int {
                let fallback = 0
                guard let parsed = Environment.get("AUTH_RATE_LIMIT_THROTTLE_COOLDOWN_THRESHOLD").flatMap(Int.init) else {
                    return fallback
                }
                return max(0, parsed)
            }

            /// Cooldown duration (seconds) applied when throttle streak threshold
            /// is reached for a limiter key.
            ///
            /// Default `0` disables cooldown to preserve existing contracts.
            static var throttleCooldownSeconds: TimeInterval {
                let fallback: TimeInterval = 0
                guard let parsed = Environment.get("AUTH_RATE_LIMIT_THROTTLE_COOLDOWN_SECONDS").flatMap(Double.init) else {
                    return fallback
                }
                return max(0, parsed)
            }

            /// Controls request-log metadata written by auth limiter middleware.
            /// - off: no limiter telemetry metadata
            /// - basic: policy and key-mode metadata without bucket fingerprint
            /// - basicWithFingerprint: includes obfuscated bucket fingerprint
            static var telemetryMode: TelemetryMode {
                guard let raw = normalizedString(Environment.get("AUTH_RATE_LIMIT_TELEMETRY_MODE"))?.lowercased() else {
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

        /// Idle timeout for refresh-family activity.
        ///
        /// This bounds how long a refresh lineage may remain unused between
        /// successful rotations. The timer is evaluated from the most recent
        /// active token issuance timestamp in the family lineage.
        ///
        /// Default: 7 days.
        static var refreshFamilyIdleTimeoutSeconds: TimeInterval {
            let fallback: TimeInterval = 60 * 60 * 24 * 7
            guard let parsed = Environment.get("AUTH_REFRESH_FAMILY_IDLE_TIMEOUT_SECONDS").flatMap(Double.init) else {
                return fallback
            }
            return max(60, parsed)
        }

        /// Idle timeout for DB session records.
        ///
        /// `SessionSecurityService` updates session `lastSeenAt` during auth
        /// bundle issuance and refresh rotation, then evaluates this timeout
        /// against that moving activity watermark.
        ///
        /// Default: 12 hours.
        static var sessionIdleTimeoutSeconds: TimeInterval {
            let fallback: TimeInterval = 60 * 60 * 12
            guard let parsed = Environment.get("AUTH_SESSION_IDLE_TIMEOUT_SECONDS").flatMap(Double.init) else {
                return fallback
            }
            return max(60, parsed)
        }

        /// Absolute lifetime cap for session rows.
        ///
        /// Even if activity continues, session rows should eventually expire so
        /// long-lived device sessions are periodically re-established.
        ///
        /// Default: 30 days.
        static var sessionAbsoluteLifetimeSeconds: TimeInterval {
            let fallback: TimeInterval = 60 * 60 * 24 * 30
            guard let parsed = Environment.get("AUTH_SESSION_ABSOLUTE_LIFETIME_SECONDS").flatMap(Double.init) else {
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

    // MARK: - Storage
    //
    // These values configure the S3-compatible object store used for media uploads and downloads.
    //
    // Required env vars for any environment that serves media:
    //   AWS_ACCESS_KEY_ID      — IAM access key (or R2/MinIO equivalent)
    //   AWS_SECRET_ACCESS_KEY  — IAM secret key
    //   S3_BUCKET_NAME         — bucket that holds all app media
    //   S3_REGION              — AWS region string (e.g. "us-east-1")
    //
    // Optional env vars:
    //   S3_ENDPOINT            — override for non-AWS S3-compatible services (R2, MinIO, etc.)
    //                            Example: "https://<account>.r2.cloudflarestorage.com"
    //
    // Key-path conventions (enforced at upload-time by MediaService):
    //   profile-photos/draft-<draftId>/<uuid>.jpg   — signup-time profile photo
    //   profile-photos/user-<userId>/<uuid>.jpg     — post-signup profile photo updates (future)
    //
    // Adding a new media purpose in the future:
    //   1. Add a new path prefix to MediaService.allowedPurposes
    //   2. Add a new key-path convention comment here
    //   3. No S3StorageService changes required
    enum Storage {

        /// S3 bucket that holds all app media objects.
        static var s3Bucket: String {
            normalizedString(Environment.get("S3_BUCKET_NAME")) ?? "muses-dev"
        }

        /// AWS region (or R2/MinIO region equivalent). Defaults to us-east-1.
        static var s3Region: String {
            normalizedString(Environment.get("S3_REGION")) ?? "us-east-1"
        }

        /// Optional custom S3-compatible endpoint. When nil the standard AWS endpoint is used.
        static var s3Endpoint: String? {
            normalizedString(Environment.get("S3_ENDPOINT"))
        }

        /// IAM access key ID. Empty string signals unconfigured storage — server will log a warning.
        static var awsAccessKeyID: String {
            normalizedString(Environment.get("AWS_ACCESS_KEY_ID")) ?? ""
        }

        /// IAM secret access key. Empty string signals unconfigured storage.
        static var awsSecretAccessKey: String {
            normalizedString(Environment.get("AWS_SECRET_ACCESS_KEY")) ?? ""
        }

        /// TTL (seconds) for presigned PUT upload URLs. Short window reduces the risk of
        /// a stolen URL being used to upload arbitrary content to the bucket.
        static var presignedUploadTTLSeconds: Int { 900 } // 15 minutes

        /// TTL (seconds) for presigned GET download URLs served to authenticated clients.
        static var presignedDownloadTTLSeconds: Int { 3_600 } // 1 hour

        /// Maximum allowed byte size for a profile photo upload enforced via S3 policy header.
        static var maxProfilePhotoBytes: Int { 10 * 1_024 * 1_024 } // 10 MB

        /// Base URL the iOS device uses to reach this server.
        /// Used ONLY by LocalStorageService (dev fallback) to construct upload/download URLs.
        /// Must match the IP/host visible to the iOS device (e.g. LAN IP for physical devices).
        /// Defaults to http://localhost:8080 which works for the iOS Simulator.
        /// Override with STORAGE_LOCAL_BASE_URL env var for physical device testing.
        static var localBaseURL: String {
            normalizedString(Environment.get("STORAGE_LOCAL_BASE_URL")) ?? "http://localhost:8080"
        }
    }

    enum System {
        static var minimumClientVersion: String {
            normalizedString(Environment.get("MIN_CLIENT_VERSION")) ?? "1.0.0"
        }
        static var latestClientVersion: String {
            normalizedString(Environment.get("LATEST_CLIENT_VERSION")) ?? "1.0.0"
        }
        static var isForceUpdateEnabled: Bool {
            normalizedString(Environment.get("FORCE_UPDATE_ENABLED"))?.lowercased() == "true"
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
