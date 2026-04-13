import Foundation
import Vapor

/// Centralized request-log metadata writer for rate-limit middleware.
///
/// Why this exists:
/// - keeps auth/global limiter telemetry keys stable across middleware paths,
/// - ensures logger metadata and request logging context stay in sync,
/// - allows telemetry-mode shaping (`off`/`basic`/`basicWithFingerprint`) in one place.
enum RateLimitTelemetryWriter {
    enum Decision: String, Sendable {
        case allowed
        case throttled
        case exempt
        case skippedDisabled = "skipped_disabled"
    }

    /// Writes auth limiter metadata according to configured telemetry mode.
    static func writeAuthMetadata(
        on request: Request,
        decision: Decision,
        normalizedPath: String,
        method: String,
        policySource: String,
        policyMatchPath: String,
        policyMatchMethod: String,
        policyMethodQualified: Bool,
        policyIsPrefix: Bool,
        maxRequests: Int,
        windowSeconds: TimeInterval,
        subjectMetadata: [String: String]?,
        modeLabel: String?,
        bucketFingerprint: String?,
        telemetryMode: AppConfig.Auth.RateLimit.TelemetryMode
    ) {
        guard telemetryMode != .off else { return }

        var metadata: [String: String] = [
            "auth_rate_limit_decision": decision.rawValue,
            "auth_rate_limit_path": normalizedPath,
            "auth_rate_limit_method": method,
            "auth_rate_limit_policy_source": policySource,
            "auth_rate_limit_policy_path": policyMatchPath,
            "auth_rate_limit_policy_method": policyMatchMethod,
            "auth_rate_limit_policy_method_qualified": policyMethodQualified ? "true" : "false",
            "auth_rate_limit_policy_is_prefix": policyIsPrefix ? "true" : "false",
            "auth_rate_limit_policy_class": policyClass(for: policySource),
            "auth_rate_limit_limit": String(maxRequests),
            "auth_rate_limit_window_seconds": normalizedWindow(windowSeconds),
            "auth_rate_limit_telemetry_mode": telemetryModeLabel(telemetryMode),
            "auth_rate_limit_outcome_class": outcomeClass(for: decision)
        ]

        if let modeLabel {
            metadata["auth_rate_limit_key_mode"] = modeLabel
        }

        if let subjectMetadata {
            for (key, value) in subjectMetadata {
                metadata[key] = value
            }
        }

        if telemetryMode == .basicWithFingerprint,
           let bucketFingerprint
        {
            metadata["auth_rate_limit_bucket_fingerprint"] = bucketFingerprint
        }

        attach(metadata: metadata, to: request)
    }

    /// Writes global limiter metadata according to configured telemetry mode.
    static func writeGlobalMetadata(
        on request: Request,
        decision: Decision,
        normalizedPath: String,
        method: String,
        policySource: String,
        policyMatchPath: String,
        policyMatchMethod: String,
        policyMethodQualified: Bool,
        policyIsPrefix: Bool,
        subjectMode: AppConfig.RateLimit.SubjectMode,
        limit: Int,
        windowSeconds: Int,
        subjectMetadata: [String: String]?,
        modeLabel: String?,
        bucketFingerprint: String?,
        telemetryMode: AppConfig.RateLimit.TelemetryMode
    ) {
        guard telemetryMode != .off else { return }

        var metadata: [String: String] = [
            "global_rate_limit_decision": decision.rawValue,
            "global_rate_limit_path": normalizedPath,
            "global_rate_limit_method": method,
            "global_rate_limit_policy_source": policySource,
            "global_rate_limit_policy_path": policyMatchPath,
            "global_rate_limit_policy_method": policyMatchMethod,
            "global_rate_limit_policy_method_qualified": policyMethodQualified ? "true" : "false",
            "global_rate_limit_policy_is_prefix": policyIsPrefix ? "true" : "false",
            "global_rate_limit_policy_class": policyClass(for: policySource),
            "global_rate_limit_subject_mode": subjectMode.rawValue,
            "global_rate_limit_limit": String(limit),
            "global_rate_limit_window_seconds": String(windowSeconds),
            "global_rate_limit_telemetry_mode": telemetryModeLabel(telemetryMode),
            "global_rate_limit_outcome_class": outcomeClass(for: decision)
        ]

        if let modeLabel {
            metadata["global_rate_limit_key_mode"] = modeLabel
        }

        if let subjectMetadata {
            for (key, value) in subjectMetadata {
                metadata[key] = value
            }
        }

        if telemetryMode == .basicWithFingerprint,
           let bucketFingerprint
        {
            metadata["global_rate_limit_bucket_fingerprint"] = bucketFingerprint
        }

        attach(metadata: metadata, to: request)
    }

    private static func normalizedWindow(_ windowSeconds: TimeInterval) -> String {
        let rounded = Int(windowSeconds.rounded())
        if abs(windowSeconds - TimeInterval(rounded)) <= 0.000_001 {
            return String(rounded)
        }
        return String(format: "%.3f", windowSeconds)
    }

    private static func telemetryModeLabel(_ mode: AppConfig.Auth.RateLimit.TelemetryMode) -> String {
        switch mode {
        case .off:
            return "off"
        case .basic:
            return "basic"
        case .basicWithFingerprint:
            return "basic_with_fingerprint"
        }
    }

    private static func telemetryModeLabel(_ mode: AppConfig.RateLimit.TelemetryMode) -> String {
        switch mode {
        case .off:
            return "off"
        case .basic:
            return "basic"
        case .basicWithFingerprint:
            return "basic_with_fingerprint"
        }
    }

    private static func outcomeClass(for decision: Decision) -> String {
        switch decision {
        case .allowed:
            return "pass"
        case .throttled:
            return "throttle"
        case .exempt, .skippedDisabled:
            return "bypass"
        }
    }

    private static func policyClass(for source: String) -> String {
        switch source {
        case "exact", "prefix":
            return "override"
        case "default":
            return "baseline"
        case "exempt", "disabled":
            return "bypass"
        default:
            return "unknown"
        }
    }

    /// Ensures request logging context and request logger metadata are both updated.
    private static func attach(metadata: [String: String], to request: Request) {
        guard metadata.isEmpty == false else { return }
        let mergedContext = request.loggingContext.merging(metadata)
        request.loggingContext = mergedContext
        request.logger = request.logger.with(context: mergedContext)
    }
}
