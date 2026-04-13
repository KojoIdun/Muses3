import Foundation
import Vapor

/// Centralizes startup-time limiter safeguard logging so auth/global middleware
/// can emit consistent metadata for rollout checks without duplicating keys.
enum RateLimitRuntimeSafeguardsReporter {
    static func logAuthStartup(logger: Logger) {
        logger.info(
            "Auth limiter runtime safeguards loaded",
            metadata: authMetadata()
        )
    }

    static func logGlobalStartup(logger: Logger) {
        logger.info(
            "Global limiter runtime safeguards loaded",
            metadata: globalMetadata()
        )
    }

    static func authMetadata() -> Logger.Metadata {
        var metadata: Logger.Metadata = [:]
        for (key, value) in authMetadataValues() {
            metadata[key] = .string(value)
        }
        return metadata
    }

    static func globalMetadata() -> Logger.Metadata {
        var metadata: Logger.Metadata = [:]
        for (key, value) in globalMetadataValues() {
            metadata[key] = .string(value)
        }
        return metadata
    }

    private static func authMetadataValues() -> [String: String] {
        var values: [String: String] = [
            "auth_rate_limit_enabled": boolString(AppConfig.Auth.RateLimit.enabled),
            "auth_rate_limit_backend": AppConfig.Auth.RateLimit.backend,
            "auth_rate_limit_subject_mode": AppConfig.Auth.RateLimit.subjectMode.rawValue,
            "auth_rate_limit_key_mode": AppConfig.Auth.RateLimit.keyMode.rawValue,
            "auth_rate_limit_profile": AppConfig.Auth.RateLimit.profile.rawValue,
            "auth_rate_limit_default_max_requests": String(AppConfig.Auth.RateLimit.maxRequests),
            "auth_rate_limit_default_window_seconds": String(Int(AppConfig.Auth.RateLimit.windowSeconds)),
            "auth_rate_limit_cleanup_sample_rate_permille": String(AppConfig.Auth.RateLimit.cleanupSampleRatePermille),
            "auth_rate_limit_cleanup_interval_seconds": String(Int(AppConfig.Auth.RateLimit.cleanupIntervalSeconds)),
            "auth_rate_limit_max_tracked_keys": String(AppConfig.Auth.RateLimit.maxTrackedKeys),
            "auth_rate_limit_max_timestamps_per_key": String(AppConfig.Auth.RateLimit.maxTimestampsPerKey),
            "auth_rate_limit_throttle_cooldown_threshold": String(AppConfig.Auth.RateLimit.throttleCooldownThreshold),
            "auth_rate_limit_throttle_cooldown_seconds": String(Int(AppConfig.Auth.RateLimit.throttleCooldownSeconds)),
            "auth_rate_limit_telemetry_mode": AppConfig.Auth.RateLimit.telemetryMode.rawValue,
            "auth_rate_limit_emit_policy_headers": boolString(AppConfig.Auth.RateLimit.emitPolicyHeaders),
            "auth_rate_limit_emit_bucket_debug_headers": boolString(AppConfig.Auth.RateLimit.emitBucketDebugHeaders),
            "auth_rate_limit_emit_bypass_headers": boolString(AppConfig.Auth.RateLimit.emitBypassHeaders),
            "auth_rate_limit_emit_bypass_reason_headers": boolString(AppConfig.Auth.RateLimit.emitBypassReasonHeaders),
            "auth_rate_limit_trust_x_forwarded_for": boolString(AppConfig.Auth.RateLimit.trustForwardedForHeader),
            "auth_rate_limit_exempt_path_count": String(AppConfig.Auth.RateLimit.exemptPaths.count),
            "auth_rate_limit_has_custom_policies": boolString(AppConfig.Auth.RateLimit.policiesRaw != nil),
            "auth_rate_limit_has_effective_policies": boolString(AppConfig.Auth.RateLimit.effectivePoliciesRaw != nil)
        ]

        let snapshot = RateLimitPolicyRolloutSnapshot.from(rawPolicies: AppConfig.Auth.RateLimit.effectivePoliciesRaw)
        for (key, value) in snapshot.metadata(namespace: "auth") {
            values[key] = value
        }

        return values
    }

    private static func globalMetadataValues() -> [String: String] {
        var values: [String: String] = [
            "global_rate_limit_enabled": boolString(AppConfig.RateLimit.enabled),
            "global_rate_limit_backend": AppConfig.RateLimit.backend,
            "global_rate_limit_subject_mode": AppConfig.RateLimit.subjectMode.rawValue,
            "global_rate_limit_default_limit": String(AppConfig.RateLimit.defaultLimitPerWindow),
            "global_rate_limit_default_window_seconds": String(AppConfig.RateLimit.defaultWindowSeconds),
            "global_rate_limit_throttle_cooldown_threshold": String(AppConfig.RateLimit.throttleCooldownThreshold),
            "global_rate_limit_throttle_cooldown_seconds": String(Int(AppConfig.RateLimit.throttleCooldownSeconds)),
            "global_rate_limit_telemetry_mode": AppConfig.RateLimit.telemetryMode.rawValue,
            "global_rate_limit_emit_policy_headers": boolString(AppConfig.RateLimit.emitPolicyHeaders),
            "global_rate_limit_emit_bucket_debug_headers": boolString(AppConfig.RateLimit.emitBucketDebugHeaders),
            "global_rate_limit_emit_bypass_headers": boolString(AppConfig.RateLimit.emitBypassHeaders),
            "global_rate_limit_emit_bypass_reason_headers": boolString(AppConfig.RateLimit.emitBypassReasonHeaders),
            "global_rate_limit_trust_x_forwarded_for": boolString(AppConfig.RateLimit.trustForwardedForHeader),
            "global_rate_limit_exempt_path_count": String(AppConfig.RateLimit.exemptPaths.count),
            "global_rate_limit_has_policy_overrides": boolString(AppConfig.RateLimit.policiesRaw != nil)
        ]

        let snapshot = RateLimitPolicyRolloutSnapshot.from(rawPolicies: AppConfig.RateLimit.policiesRaw)
        for (key, value) in snapshot.metadata(namespace: "global") {
            values[key] = value
        }

        return values
    }

    private static func boolString(_ value: Bool) -> String {
        value ? "true" : "false"
    }
}
