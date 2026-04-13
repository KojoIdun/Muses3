import Foundation
import Logging

/// Shared startup diagnostics reporting for auth/global rate-limit policy resolvers.
///
/// Why this exists:
/// - keeps startup logging shape deterministic across middleware,
/// - avoids duplicated metadata merge logic,
/// - keeps warning/info decision rules centralized.
enum RateLimitPolicyDiagnosticsReporter {
    enum Domain: String, Sendable {
        case auth
        case global
    }

    struct StartupSummary: Equatable, Sendable {
        let domain: String
        let status: String
        let rawCount: Int
        let acceptedCount: Int
        let ignoredCount: Int
        let hasIssues: Bool
    }

    // MARK: - Auth

    static func authSummary(
        resolver: AuthRateLimitPolicyResolver
    ) -> StartupSummary {
        let diagnostics = resolver.diagnostics
        return StartupSummary(
            domain: "auth",
            status: diagnostics.hasIssues ? "has_issues" : "ok",
            rawCount: diagnostics.rawEntryCount,
            acceptedCount: diagnostics.acceptedEntryCount,
            ignoredCount: diagnostics.ignoredEntryCount,
            hasIssues: diagnostics.hasIssues
        )
    }

    static func authMetadata(
        resolver: AuthRateLimitPolicyResolver,
        extra: [String: String] = [:]
    ) -> Logger.Metadata {
        let summary = authSummary(resolver: resolver)
        let snapshotMetadata = RateLimitPolicyRolloutSnapshot
            .from(rawPolicies: AppConfig.Auth.RateLimit.effectivePoliciesRaw)
            .metadata(namespace: Domain.auth.rawValue)
        let canonicalSnapshotResult = RateLimitPolicyMetadataCanonicalizer.canonicalizeAuthResult(snapshotMetadata)
        let canonicalSnapshot = canonicalSnapshotResult
            .canonical
            .merging(canonicalSnapshotResult.passthrough) { _, newValue in newValue }
            .merging(RateLimitPolicyMetadataCanonicalizer.diagnosticsSummary(canonicalSnapshotResult)) { _, newValue in newValue }
        let resolverMetadata = resolver
            .diagnosticsMetadata()
            .merging(resolver.policyShapeMetadata()) { _, newValue in newValue }
            .merging(resolver.acceptedPolicySummaryMetadata()) { _, newValue in newValue }
            .merging(resolver.snapshotMetadata()) { _, newValue in newValue }
            .merging(resolver.methodDistributionMetadata()) { _, newValue in newValue }
        let driftMetadata = RateLimitPolicyDriftDetector
            .detectAuthDrift(
                resolverMetadata: resolverMetadata,
                snapshotMetadata: snapshotMetadata
            )
            .metadata()
        let metadata = resolver
            .diagnosticsMetadata()
            .merging(resolver.policyShapeMetadata()) { _, newValue in newValue }
            .merging(resolver.acceptedPolicySummaryMetadata()) { _, newValue in newValue }
            .merging(resolver.snapshotMetadata()) { _, newValue in newValue }
            .merging(resolver.methodDistributionMetadata()) { _, newValue in newValue }
            .merging(snapshotMetadata) { _, newValue in newValue }
            .merging(canonicalSnapshot) { _, newValue in newValue }
            .merging(driftMetadata) { _, newValue in newValue }
            .merging(extra) { _, newValue in newValue }

        var output: Logger.Metadata = [
            "rate_limit_policy_domain": .string(summary.domain),
            "rate_limit_policy_status": .string(summary.status),
            "rate_limit_policy_raw_count": .string(String(summary.rawCount)),
            "rate_limit_policy_accepted_count": .string(String(summary.acceptedCount)),
            "rate_limit_policy_ignored_count": .string(String(summary.ignoredCount))
        ]

        for (key, value) in metadata {
            output[key] = .string(value)
        }

        return output
    }

    static func logAuthStartup(
        logger: Logger,
        resolver: AuthRateLimitPolicyResolver,
        extra: [String: String] = [:]
    ) {
        let summary = authSummary(resolver: resolver)
        let metadata = authMetadata(resolver: resolver, extra: extra)
        if summary.hasIssues || hasDrift(namespace: .auth, metadata: metadata) {
            logger.warning(
                "Auth limiter policies loaded with ignored/invalid entries",
                metadata: metadata
            )
            return
        }
        logger.info(
            "Auth limiter policies loaded",
            metadata: metadata
        )
    }

    // MARK: - Global

    static func globalSummary(
        resolver: GlobalRateLimitPolicyResolver
    ) -> StartupSummary {
        let diagnosticsMetadata = resolver.diagnosticsMetadata()
        let status = diagnosticsMetadata["global_rate_limit_policy_status"] ?? "ok"
        let raw = Int(diagnosticsMetadata["global_rate_limit_policy_raw_count"] ?? "0") ?? 0
        let accepted = Int(diagnosticsMetadata["global_rate_limit_policy_accepted_count"] ?? "0") ?? 0
        let ignored = Int(diagnosticsMetadata["global_rate_limit_policy_ignored_count"] ?? "0") ?? 0
        return StartupSummary(
            domain: "global",
            status: status,
            rawCount: raw,
            acceptedCount: accepted,
            ignoredCount: ignored,
            hasIssues: status == "has_issues"
        )
    }

    static func globalMetadata(
        resolver: GlobalRateLimitPolicyResolver,
        extra: [String: String] = [:]
    ) -> Logger.Metadata {
        let summary = globalSummary(resolver: resolver)
        let snapshotMetadata = RateLimitPolicyRolloutSnapshot
            .from(rawPolicies: AppConfig.RateLimit.policiesRaw)
            .metadata(namespace: Domain.global.rawValue)
        let canonicalSnapshotResult = RateLimitPolicyMetadataCanonicalizer.canonicalizeGlobalResult(snapshotMetadata)
        let canonicalSnapshot = canonicalSnapshotResult
            .canonical
            .merging(canonicalSnapshotResult.passthrough) { _, newValue in newValue }
            .merging(RateLimitPolicyMetadataCanonicalizer.diagnosticsSummary(canonicalSnapshotResult)) { _, newValue in newValue }
        let resolverMetadata = resolver
            .diagnosticsMetadata()
            .merging(resolver.policyShapeMetadata()) { _, newValue in newValue }
        let driftMetadata = RateLimitPolicyDriftDetector
            .detectGlobalDrift(
                resolverMetadata: resolverMetadata,
                snapshotMetadata: snapshotMetadata
            )
            .metadata()
        let metadata = resolver
            .diagnosticsMetadata()
            .merging(resolver.policyShapeMetadata()) { _, newValue in newValue }
            .merging(snapshotMetadata) { _, newValue in newValue }
            .merging(canonicalSnapshot) { _, newValue in newValue }
            .merging(driftMetadata) { _, newValue in newValue }
            .merging(extra) { _, newValue in newValue }

        var output: Logger.Metadata = [
            "rate_limit_policy_domain": .string(summary.domain),
            "rate_limit_policy_status": .string(summary.status),
            "rate_limit_policy_raw_count": .string(String(summary.rawCount)),
            "rate_limit_policy_accepted_count": .string(String(summary.acceptedCount)),
            "rate_limit_policy_ignored_count": .string(String(summary.ignoredCount))
        ]

        for (key, value) in metadata {
            output[key] = .string(value)
        }

        return output
    }

    static func logGlobalStartup(
        logger: Logger,
        resolver: GlobalRateLimitPolicyResolver,
        extra: [String: String] = [:]
    ) {
        let summary = globalSummary(resolver: resolver)
        var metadata = globalMetadata(resolver: resolver, extra: extra)
        for (key, value) in startupControlMetadata(domain: .global) {
            metadata[key] = .string(value)
        }
        if summary.hasIssues || hasDrift(namespace: .global, metadata: metadata) {
            logger.warning(
                "Global limiter policies loaded with ignored/invalid entries",
                metadata: metadata
            )
            return
        }
        logger.info(
            "Global limiter policies loaded",
            metadata: metadata
        )
    }

    // MARK: - Shared helper for middleware-specific override counts

    static func enrichWithOverrideCounts(
        metadata: Logger.Metadata,
        configuredCount: Int,
        parsedCount: Int,
        duplicateCount: Int,
        exactCount: Int,
        prefixCount: Int,
        methodQualifiedCount: Int,
        anyMethodCount: Int
    ) -> Logger.Metadata {
        var output = metadata
        output["rate_limit_policy_configured_count"] = .string(String(configuredCount))
        output["rate_limit_policy_parsed_count"] = .string(String(parsedCount))
        output["rate_limit_policy_duplicate_count"] = .string(String(duplicateCount))
        output["rate_limit_policy_exact_count"] = .string(String(exactCount))
        output["rate_limit_policy_prefix_count"] = .string(String(prefixCount))
        output["rate_limit_policy_method_qualified_count"] = .string(String(methodQualifiedCount))
        output["rate_limit_policy_any_method_count"] = .string(String(anyMethodCount))
        return output
    }

    static func startupControlMetadata(domain: Domain) -> [String: String] {
        switch domain {
        case .auth:
            return [
                "rate_limit_enabled": boolString(AppConfig.Auth.RateLimit.enabled),
                "rate_limit_backend": AppConfig.Auth.RateLimit.backend,
                "rate_limit_telemetry_mode": AppConfig.Auth.RateLimit.telemetryMode.rawValue,
                "rate_limit_emit_policy_headers": boolString(AppConfig.Auth.RateLimit.emitPolicyHeaders),
                "rate_limit_emit_bucket_debug_headers": boolString(AppConfig.Auth.RateLimit.emitBucketDebugHeaders),
                "rate_limit_cleanup_sample_rate_permille": String(AppConfig.Auth.RateLimit.cleanupSampleRatePermille),
                "rate_limit_cleanup_interval_seconds": String(Int(AppConfig.Auth.RateLimit.cleanupIntervalSeconds)),
                "rate_limit_throttle_cooldown_threshold": String(AppConfig.Auth.RateLimit.throttleCooldownThreshold),
                "rate_limit_throttle_cooldown_seconds": String(Int(AppConfig.Auth.RateLimit.throttleCooldownSeconds))
            ]
        case .global:
            return [
                "rate_limit_enabled": boolString(AppConfig.RateLimit.enabled),
                "rate_limit_backend": AppConfig.RateLimit.backend,
                "rate_limit_telemetry_mode": AppConfig.RateLimit.telemetryMode.rawValue,
                "rate_limit_emit_policy_headers": boolString(AppConfig.RateLimit.emitPolicyHeaders),
                "rate_limit_emit_bucket_debug_headers": boolString(AppConfig.RateLimit.emitBucketDebugHeaders),
                "rate_limit_throttle_cooldown_threshold": String(AppConfig.RateLimit.throttleCooldownThreshold),
                "rate_limit_throttle_cooldown_seconds": String(Int(AppConfig.RateLimit.throttleCooldownSeconds))
            ]
        }
    }

    static func logAuthStartupWithOverrides(
        logger: Logger,
        resolver: AuthRateLimitPolicyResolver,
        configuredCount: Int,
        parsedCount: Int,
        duplicateCount: Int,
        exactCount: Int,
        prefixCount: Int,
        methodQualifiedCount: Int,
        anyMethodCount: Int
    ) {
        var metadata = authMetadata(resolver: resolver)
        for (key, value) in startupControlMetadata(domain: .auth) {
            metadata[key] = .string(value)
        }
        metadata = enrichWithOverrideCounts(
            metadata: metadata,
            configuredCount: configuredCount,
            parsedCount: parsedCount,
            duplicateCount: duplicateCount,
            exactCount: exactCount,
            prefixCount: prefixCount,
            methodQualifiedCount: methodQualifiedCount,
            anyMethodCount: anyMethodCount
        )

        let summary = authSummary(resolver: resolver)
        if summary.hasIssues || duplicateCount > 0 || configuredCount != parsedCount || hasDrift(namespace: .auth, metadata: metadata) {
            logger.warning(
                "Auth limiter policies loaded with ignored/overridden entries",
                metadata: metadata
            )
            return
        }

        logger.info(
            "Auth limiter policies loaded",
            metadata: metadata
        )
    }

    private static func boolString(_ value: Bool) -> String {
        value ? "true" : "false"
    }

    private static func hasDrift(
        namespace: Domain,
        metadata: Logger.Metadata
    ) -> Bool {
        let key = "\(namespace.rawValue)_rate_limit_policy_drift_detected"
        guard let value = metadata[key] else {
            return false
        }
        switch value {
        case .string(let raw):
            return raw == "true"
        case .stringConvertible(let raw):
            return raw.description == "true"
        default:
            return false
        }
    }
}
