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

        for (key, value) in summarizePolicyRules(AppConfig.Auth.RateLimit.effectivePoliciesRaw, namespace: "auth") {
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

        for (key, value) in summarizePolicyRules(AppConfig.RateLimit.policiesRaw, namespace: "global") {
            values[key] = value
        }

        return values
    }

    private static func summarizePolicyRules(
        _ rawPolicies: String?,
        namespace: String
    ) -> [String: String] {
        guard let rawPolicies else {
            return [
                "\(namespace)_rate_limit_policy_rule_count": "0",
                "\(namespace)_rate_limit_policy_exact_rule_count": "0",
                "\(namespace)_rate_limit_policy_prefix_rule_count": "0",
                "\(namespace)_rate_limit_policy_method_qualified_rule_count": "0",
                "\(namespace)_rate_limit_policy_invalid_rule_count": "0",
                "\(namespace)_rate_limit_policy_duplicate_rule_count": "0"
            ]
        }

        var total = 0
        var exact = 0
        var prefix = 0
        var methodQualified = 0
        var invalid = 0
        var duplicate = 0
        var invalidBudget = 0
        var validBudget = 0
        var seenRules: Set<String> = []

        for token in rawPolicies.split(separator: ",", omittingEmptySubsequences: true) {
            let entry = String(token).trimmingCharacters(in: .whitespacesAndNewlines)
            guard entry.isEmpty == false else { continue }
            total += 1

            let pair = entry.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            guard pair.count == 2 else {
                invalid += 1
                continue
            }

            let key = String(pair[0]).trimmingCharacters(in: .whitespacesAndNewlines)
            let value = String(pair[1]).trimmingCharacters(in: .whitespacesAndNewlines)

            guard key.isEmpty == false, value.isEmpty == false else {
                invalid += 1
                continue
            }

            if parsedBudget(value) == nil {
                invalidBudget += 1
            } else {
                validBudget += 1
            }

            let signature = "\(key)=\(value)"
            if seenRules.contains(signature) {
                duplicate += 1
            } else {
                seenRules.insert(signature)
            }

            if key.contains(":") {
                methodQualified += 1
            }

            if key.hasSuffix("*") {
                prefix += 1
            } else {
                exact += 1
            }
        }

        return [
            "\(namespace)_rate_limit_policy_rule_count": String(total),
            "\(namespace)_rate_limit_policy_exact_rule_count": String(exact),
            "\(namespace)_rate_limit_policy_prefix_rule_count": String(prefix),
            "\(namespace)_rate_limit_policy_method_qualified_rule_count": String(methodQualified),
            "\(namespace)_rate_limit_policy_invalid_rule_count": String(invalid),
            "\(namespace)_rate_limit_policy_duplicate_rule_count": String(duplicate),
            "\(namespace)_rate_limit_policy_valid_budget_count": String(validBudget),
            "\(namespace)_rate_limit_policy_invalid_budget_count": String(invalidBudget)
        ]
    }

    private static func parsedBudget(_ raw: String) -> (limit: Int, window: Int)? {
        let parts = raw.split(separator: "/", maxSplits: 1, omittingEmptySubsequences: false)
        guard parts.count == 2 else {
            return nil
        }

        let rawLimit = String(parts[0]).trimmingCharacters(in: .whitespacesAndNewlines)
        let rawWindow = String(parts[1]).trimmingCharacters(in: .whitespacesAndNewlines)
        guard
            let parsedLimit = Int(rawLimit),
            let parsedWindow = Int(rawWindow),
            parsedLimit > 0,
            parsedWindow > 0
        else {
            return nil
        }

        return (parsedLimit, parsedWindow)
    }

    private static func boolString(_ value: Bool) -> String {
        value ? "true" : "false"
    }
}
