import Foundation
import Logging

/// Startup-time configuration validation helpers for auth/global limiter stacks.
///
/// These checks are advisory (warn/info) and do not change request-path behavior.
enum RateLimitConfigurationGuardrails {
    enum Severity: String, Sendable {
        case info
        case warning
    }

    struct Issue: Sendable, Equatable {
        let key: String
        let message: String
        let severity: Severity
    }

    struct Report: Sendable, Equatable {
        let namespace: String
        let issues: [Issue]

        var hasWarnings: Bool {
            issues.contains(where: { $0.severity == .warning })
        }

        func metadata() -> Logger.Metadata {
            var output: Logger.Metadata = [
                "\(namespace)_rate_limit_guardrail_issue_count": .string(String(issues.count)),
                "\(namespace)_rate_limit_guardrail_warning_count": .string(String(issues.filter { $0.severity == .warning }.count)),
                "\(namespace)_rate_limit_guardrail_info_count": .string(String(issues.filter { $0.severity == .info }.count))
            ]

            for (index, issue) in issues.enumerated() {
                output["\(namespace)_rate_limit_guardrail_issue_\(index)_key"] = .string(issue.key)
                output["\(namespace)_rate_limit_guardrail_issue_\(index)_severity"] = .string(issue.severity.rawValue)
                output["\(namespace)_rate_limit_guardrail_issue_\(index)_message"] = .string(issue.message)
            }

            return output
        }
    }

    static func authReport() -> Report {
        var issues: [Issue] = []

        if AppConfig.Auth.RateLimit.enabled == false,
           AppConfig.Auth.RateLimit.emitPolicyHeaders || AppConfig.Auth.RateLimit.emitBucketDebugHeaders
        {
            issues.append(
                Issue(
                    key: "auth_headers_disabled_by_limiter_off",
                    message: "Auth limiter is disabled but auth limiter response headers are enabled; flags will not emit unless middleware is enabled.",
                    severity: .info
                )
            )
        }

        if AppConfig.Auth.RateLimit.cleanupSampleRatePermille == 0,
           AppConfig.Auth.RateLimit.maxTrackedKeys > 100_000
        {
            issues.append(
                Issue(
                    key: "auth_cleanup_disabled_high_capacity",
                    message: "Cleanup sampling is disabled while max tracked keys is very high; memory usage could grow under sustained load.",
                    severity: .warning
                )
            )
        }

        if AppConfig.Auth.RateLimit.throttleCooldownThreshold > 0,
           AppConfig.Auth.RateLimit.throttleCooldownSeconds == 0
        {
            issues.append(
                Issue(
                    key: "auth_cooldown_threshold_without_duration",
                    message: "Cooldown threshold is configured but cooldown duration is zero; cooldown behavior remains disabled.",
                    severity: .warning
                )
            )
        }

        if AppConfig.Auth.RateLimit.throttleCooldownSeconds > 0,
           AppConfig.Auth.RateLimit.throttleCooldownThreshold == 0
        {
            issues.append(
                Issue(
                    key: "auth_cooldown_duration_without_threshold",
                    message: "Cooldown duration is configured but threshold is zero; cooldown behavior remains disabled.",
                    severity: .warning
                )
            )
        }

        if AppConfig.Auth.RateLimit.keyMode == .subjectOnly,
           AppConfig.Auth.RateLimit.profile == .strict
        {
            issues.append(
                Issue(
                    key: "auth_subject_only_strict_profile",
                    message: "Strict profile with subject-only keying can create broad shared buckets across endpoints.",
                    severity: .info
                )
            )
        }

        if AppConfig.Auth.RateLimit.trustForwardedForHeader,
           AppConfig.Auth.RateLimit.subjectMode == .remoteOnly
        {
            issues.append(
                Issue(
                    key: "auth_forwarded_flag_unused",
                    message: "AUTH_RATE_LIMIT_TRUST_X_FORWARDED_FOR is enabled but subject mode is remoteOnly; forwarded header is ignored.",
                    severity: .info
                )
            )
        }

        if AppConfig.Auth.RateLimit.effectivePoliciesRaw == nil,
           AppConfig.Auth.RateLimit.profile == .custom
        {
            issues.append(
                Issue(
                    key: "auth_custom_profile_without_policies",
                    message: "Auth profile is custom with no AUTH_RATE_LIMIT_POLICIES configured; default route policy map is empty.",
                    severity: .warning
                )
            )
        }

        return Report(namespace: "auth", issues: issues)
    }

    static func globalReport() -> Report {
        var issues: [Issue] = []

        if AppConfig.RateLimit.enabled == false,
           AppConfig.RateLimit.emitPolicyHeaders || AppConfig.RateLimit.emitBucketDebugHeaders
        {
            issues.append(
                Issue(
                    key: "global_headers_disabled_by_limiter_off",
                    message: "Global limiter is disabled but global limiter response headers are enabled; headers remain inactive while disabled.",
                    severity: .info
                )
            )
        }

        if AppConfig.RateLimit.throttleCooldownThreshold > 0,
           AppConfig.RateLimit.throttleCooldownSeconds == 0
        {
            issues.append(
                Issue(
                    key: "global_cooldown_threshold_without_duration",
                    message: "Global cooldown threshold configured without cooldown seconds; cooldown behavior remains disabled.",
                    severity: .warning
                )
            )
        }

        if AppConfig.RateLimit.throttleCooldownSeconds > 0,
           AppConfig.RateLimit.throttleCooldownThreshold == 0
        {
            issues.append(
                Issue(
                    key: "global_cooldown_duration_without_threshold",
                    message: "Global cooldown seconds configured without threshold; cooldown behavior remains disabled.",
                    severity: .warning
                )
            )
        }

        if AppConfig.RateLimit.trustForwardedForHeader,
           AppConfig.RateLimit.subjectMode == .remoteOnly
        {
            issues.append(
                Issue(
                    key: "global_forwarded_flag_unused",
                    message: "GLOBAL_RATE_LIMIT_TRUST_X_FORWARDED_FOR is enabled but subject mode is remoteOnly; forwarded header is ignored.",
                    severity: .info
                )
            )
        }

        if AppConfig.RateLimit.defaultLimitPerWindow <= 3,
           AppConfig.RateLimit.defaultWindowSeconds >= 300
        {
            issues.append(
                Issue(
                    key: "global_very_low_limit_long_window",
                    message: "Very low global default limit with long window may impact normal clients under bursty traffic.",
                    severity: .info
                )
            )
        }

        return Report(namespace: "global", issues: issues)
    }

    static func logAuth(logger: Logger) {
        let report = authReport()
        log(report: report, logger: logger, messageBase: "Auth limiter guardrails")
    }

    static func logGlobal(logger: Logger) {
        let report = globalReport()
        log(report: report, logger: logger, messageBase: "Global limiter guardrails")
    }

    private static func log(report: Report, logger: Logger, messageBase: String) {
        let metadata = report.metadata()
        if report.hasWarnings {
            logger.warning("\(messageBase) loaded with warnings", metadata: metadata)
            return
        }
        logger.info("\(messageBase) loaded", metadata: metadata)
    }
}
