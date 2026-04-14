import Foundation
import Vapor

enum RateLimitMiddlewareDiagnosticsContract {
    struct InvariantIssue: Sendable, Equatable {
        enum Severity: String, Sendable {
            case warning
            case error

            var loggerLevel: Logger.Level {
                switch self {
                case .warning:
                    return .warning
                case .error:
                    return .error
                }
            }

            var rank: Int {
                switch self {
                case .warning:
                    return 1
                case .error:
                    return 2
                }
            }
        }

        let code: String
        let message: String
        let severity: Severity
    }

    struct Policy: Sendable, Equatable {
        let minimumLevel: Logger.Level
        let duplicateSuppressionSeconds: TimeInterval
        let maxIssueMetadataEntries: Int
        let requireBothSnapshots: Bool

        static let `default` = Policy(
            minimumLevel: .notice,
            duplicateSuppressionSeconds: 120,
            maxIssueMetadataEntries: 8,
            requireBothSnapshots: false
        )

        var normalized: Policy {
            Policy(
                minimumLevel: normalizedLevel(minimumLevel),
                duplicateSuppressionSeconds: max(0, min(3_600, duplicateSuppressionSeconds)),
                maxIssueMetadataEntries: max(1, min(24, maxIssueMetadataEntries)),
                requireBothSnapshots: requireBothSnapshots
            )
        }

        static func fromEnvironment(
            minimumLevel: String? = Environment.get("RATE_LIMIT_MIDDLEWARE_DIAGNOSTICS_CONTRACT_MIN_LEVEL"),
            duplicateSuppressionSeconds: String? = Environment.get("RATE_LIMIT_MIDDLEWARE_DIAGNOSTICS_CONTRACT_SUPPRESSION_SECONDS"),
            maxIssueMetadataEntries: String? = Environment.get("RATE_LIMIT_MIDDLEWARE_DIAGNOSTICS_CONTRACT_MAX_METADATA_ISSUES"),
            requireBothSnapshots: String? = Environment.get("RATE_LIMIT_MIDDLEWARE_DIAGNOSTICS_CONTRACT_REQUIRE_BOTH")
        ) -> Policy {
            Policy(
                minimumLevel: parseLevel(minimumLevel) ?? Policy.default.minimumLevel,
                duplicateSuppressionSeconds: parseTime(duplicateSuppressionSeconds, fallback: Policy.default.duplicateSuppressionSeconds),
                maxIssueMetadataEntries: parseInt(maxIssueMetadataEntries, fallback: Policy.default.maxIssueMetadataEntries),
                requireBothSnapshots: parseBool(requireBothSnapshots, fallback: Policy.default.requireBothSnapshots)
            ).normalized
        }

        private static func parseLevel(_ raw: String?) -> Logger.Level? {
            guard let value = raw?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() else {
                return nil
            }
            switch value {
            case "trace": return .trace
            case "debug": return .debug
            case "info": return .info
            case "notice": return .notice
            case "warning": return .warning
            case "error": return .error
            case "critical": return .critical
            default: return nil
            }
        }

        private static func parseTime(_ raw: String?, fallback: TimeInterval) -> TimeInterval {
            guard let value = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
                  let parsed = TimeInterval(value),
                  parsed >= 0
            else {
                return fallback
            }
            return parsed
        }

        private static func parseInt(_ raw: String?, fallback: Int) -> Int {
            guard let value = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
                  let parsed = Int(value),
                  parsed > 0
            else {
                return fallback
            }
            return parsed
        }

        private static func parseBool(_ raw: String?, fallback: Bool) -> Bool {
            guard let value = raw?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() else {
                return fallback
            }
            switch value {
            case "1", "true", "yes", "y", "on":
                return true
            case "0", "false", "no", "n", "off":
                return false
            default:
                return fallback
            }
        }

        private func normalizedLevel(_ level: Logger.Level) -> Logger.Level {
            switch level {
            case .trace, .debug, .info:
                return .notice
            case .notice, .warning, .error, .critical:
                return level
            }
        }
    }

    struct Report: Sendable, Equatable {
        let issues: [InvariantIssue]
        let computedAt: String
        let authPresent: Bool
        let globalPresent: Bool
        let fingerprint: String

        var hasErrors: Bool {
            issues.contains { $0.severity == .error }
        }

        var hasWarnings: Bool {
            issues.contains { $0.severity == .warning }
        }

        var topLevel: Logger.Level {
            if hasErrors {
                return .error
            }
            if hasWarnings {
                return .warning
            }
            return .notice
        }

        func metadata(maxIssues: Int) -> Logger.Metadata {
            var metadata: Logger.Metadata = [
                "rate_limit_middleware_diag_contract_computed_at": .string(computedAt),
                "rate_limit_middleware_diag_contract_issue_count": .string(String(issues.count)),
                "rate_limit_middleware_diag_contract_has_errors": .string(hasErrors ? "true" : "false"),
                "rate_limit_middleware_diag_contract_has_warnings": .string(hasWarnings ? "true" : "false"),
                "rate_limit_middleware_diag_contract_auth_present": .string(authPresent ? "true" : "false"),
                "rate_limit_middleware_diag_contract_global_present": .string(globalPresent ? "true" : "false"),
                "rate_limit_middleware_diag_contract_fingerprint": .string(fingerprint)
            ]

            if issues.isEmpty {
                metadata["rate_limit_middleware_diag_contract_status"] = .string("clean")
                return metadata
            }

            for (index, issue) in issues.prefix(maxIssues).enumerated() {
                metadata["rate_limit_middleware_diag_contract_issue_\(index)_code"] = .string(issue.code)
                metadata["rate_limit_middleware_diag_contract_issue_\(index)_message"] = .string(issue.message)
                metadata["rate_limit_middleware_diag_contract_issue_\(index)_severity"] = .string(issue.severity.rawValue)
            }

            if issues.count > maxIssues {
                metadata["rate_limit_middleware_diag_contract_issue_truncated"] = .string("true")
            }

            return metadata
        }
    }

    private actor ReporterState {
        private var policy: Policy = .default
        private var isConfigured = false
        private var lastFingerprint: String?
        private var lastEmittedAt: Date?

        func configureIfNeeded(logger: Logger) {
            guard isConfigured == false else {
                return
            }
            isConfigured = true
            policy = Policy.fromEnvironment()

            logger.notice(
                "Rate-limit middleware diagnostics contract policy configured",
                metadata: [
                    "rate_limit_middleware_diag_contract_min_level": .string(levelLabel(policy.minimumLevel)),
                    "rate_limit_middleware_diag_contract_suppression_seconds": .string(String(Int(policy.duplicateSuppressionSeconds))),
                    "rate_limit_middleware_diag_contract_max_metadata_issues": .string(String(policy.maxIssueMetadataEntries)),
                    "rate_limit_middleware_diag_contract_require_both": .string(policy.requireBothSnapshots ? "true" : "false")
                ]
            )
        }

        func policySnapshot() -> Policy {
            policy
        }

        func shouldEmit(report: Report, now: Date) -> Bool {
            if policy.duplicateSuppressionSeconds <= 0 {
                lastFingerprint = report.fingerprint
                lastEmittedAt = now
                return true
            }

            if let lastFingerprint,
               lastFingerprint == report.fingerprint,
               let lastEmittedAt,
               now.timeIntervalSince(lastEmittedAt) < policy.duplicateSuppressionSeconds {
                return false
            }

            self.lastFingerprint = report.fingerprint
            self.lastEmittedAt = now
            return true
        }
    }

    private static let state = ReporterState()

    static func evaluate(
        auth: AuthRateLimitMiddleware.RuntimeDiagnosticsSnapshot?,
        global: GlobalRateLimitMiddleware.RuntimeDiagnosticsSnapshot?,
        summary: [String: String],
        policy: Policy
    ) -> Report {
        var issues: [InvariantIssue] = []

        validateSnapshotPresence(auth: auth, global: global, policy: policy, issues: &issues)
        validateAuthSnapshot(auth, issues: &issues)
        validateGlobalSnapshot(global, issues: &issues)
        validateCrossDomainParity(auth: auth, global: global, issues: &issues)
        validateSummary(summary, auth: auth, global: global, issues: &issues)

        let fingerprint = fingerprint(for: issues)
        return Report(
            issues: issues,
            computedAt: Date().ISO8601Format(),
            authPresent: auth != nil,
            globalPresent: global != nil,
            fingerprint: fingerprint
        )
    }

    static func logReport(
        auth: AuthRateLimitMiddleware.RuntimeDiagnosticsSnapshot?,
        global: GlobalRateLimitMiddleware.RuntimeDiagnosticsSnapshot?,
        summary: [String: String],
        logger: Logger
    ) async {
        await state.configureIfNeeded(logger: logger)
        let policy = await state.policySnapshot()
        let report = evaluate(auth: auth, global: global, summary: summary, policy: policy)

        guard shouldEmit(for: report, policy: policy) else {
            return
        }

        let now = Date()
        guard await state.shouldEmit(report: report, now: now) else {
            return
        }

        var metadata = report.metadata(maxIssues: policy.maxIssueMetadataEntries)
        summary.forEach { key, value in
            metadata[key] = .string(value)
        }

        log(report: report, policy: policy, metadata: metadata, logger: logger)
    }

    private static func log(
        report: Report,
        policy: Policy,
        metadata: Logger.Metadata,
        logger: Logger
    ) {
        if report.topLevel == .error {
            logger.error("Rate-limit middleware diagnostics contract check", metadata: metadata)
            return
        }

        if report.topLevel == .warning {
            switch policy.minimumLevel {
            case .error, .critical:
                logger.error("Rate-limit middleware diagnostics contract check (promoted)", metadata: metadata)
            default:
                logger.warning("Rate-limit middleware diagnostics contract check", metadata: metadata)
            }
            return
        }

        logger.notice("Rate-limit middleware diagnostics contract check", metadata: metadata)
    }

    private static func shouldEmit(for report: Report, policy: Policy) -> Bool {
        switch policy.minimumLevel {
        case .critical:
            return report.topLevel == .error
        case .error:
            return report.topLevel == .error
        case .warning:
            return report.topLevel == .warning || report.topLevel == .error
        default:
            return true
        }
    }

    private static func validateSnapshotPresence(
        auth: AuthRateLimitMiddleware.RuntimeDiagnosticsSnapshot?,
        global: GlobalRateLimitMiddleware.RuntimeDiagnosticsSnapshot?,
        policy: Policy,
        issues: inout [InvariantIssue]
    ) {
        if auth == nil && global == nil {
            issues.append(
                InvariantIssue(
                    code: "both_snapshots_missing",
                    message: "Auth and global middleware snapshots are both unavailable.",
                    severity: .warning
                )
            )
            return
        }

        if policy.requireBothSnapshots {
            if auth == nil {
                issues.append(
                    InvariantIssue(
                        code: "auth_snapshot_missing",
                        message: "Policy requires both snapshots but auth snapshot is missing.",
                        severity: .warning
                    )
                )
            }
            if global == nil {
                issues.append(
                    InvariantIssue(
                        code: "global_snapshot_missing",
                        message: "Policy requires both snapshots but global snapshot is missing.",
                        severity: .warning
                    )
                )
            }
        }
    }

    private static func validateAuthSnapshot(
        _ auth: AuthRateLimitMiddleware.RuntimeDiagnosticsSnapshot?,
        issues: inout [InvariantIssue]
    ) {
        guard let auth else { return }

        if auth.parsedPolicyCount > auth.configuredPolicyCount {
            issues.append(InvariantIssue(code: "auth_parsed_exceeds_configured", message: "Auth parsed policy count exceeds configured policy count.", severity: .error))
        }

        if auth.exemptPatternAccepted > auth.exemptPatternTotal {
            issues.append(InvariantIssue(code: "auth_exempt_accepted_exceeds_total", message: "Auth exempt accepted count exceeds total configured exempt patterns.", severity: .error))
        }

        if auth.ignoredPolicyCount > auth.configuredPolicyCount {
            issues.append(InvariantIssue(code: "auth_ignored_exceeds_configured", message: "Auth ignored policy count exceeds configured policy count.", severity: .error))
        }
    }

    private static func validateGlobalSnapshot(
        _ global: GlobalRateLimitMiddleware.RuntimeDiagnosticsSnapshot?,
        issues: inout [InvariantIssue]
    ) {
        guard let global else { return }

        if global.policyAcceptedCount > global.policyRawCount {
            issues.append(InvariantIssue(code: "global_accepted_exceeds_raw", message: "Global accepted policy count exceeds raw configured policy count.", severity: .error))
        }

        if global.exemptPatternAccepted > global.exemptPatternTotal {
            issues.append(InvariantIssue(code: "global_exempt_accepted_exceeds_total", message: "Global exempt accepted count exceeds total configured exempt patterns.", severity: .error))
        }

        if global.policyIgnoredCount > global.policyRawCount {
            issues.append(InvariantIssue(code: "global_ignored_exceeds_raw", message: "Global ignored policy count exceeds raw configured policy count.", severity: .error))
        }
    }

    private static func validateCrossDomainParity(
        auth: AuthRateLimitMiddleware.RuntimeDiagnosticsSnapshot?,
        global: GlobalRateLimitMiddleware.RuntimeDiagnosticsSnapshot?,
        issues: inout [InvariantIssue]
    ) {
        guard let auth, let global else { return }

        if auth.emitPolicyHeaders != global.emitPolicyHeaders {
            issues.append(InvariantIssue(code: "policy_header_parity_mismatch", message: "Auth/global emitPolicyHeaders flags differ; this can cause operator confusion.", severity: .warning))
        }

        if auth.emitBypassHeaders != global.emitBypassHeaders {
            issues.append(InvariantIssue(code: "bypass_header_parity_mismatch", message: "Auth/global emitBypassHeaders flags differ; ensure this is intentional.", severity: .warning))
        }

        if auth.emitBypassReasonHeaders != global.emitBypassReasonHeaders {
            issues.append(InvariantIssue(code: "bypass_reason_header_parity_mismatch", message: "Auth/global emitBypassReasonHeaders flags differ; ensure this is intentional.", severity: .warning))
        }
    }

    private static func validateSummary(
        _ summary: [String: String],
        auth: AuthRateLimitMiddleware.RuntimeDiagnosticsSnapshot?,
        global: GlobalRateLimitMiddleware.RuntimeDiagnosticsSnapshot?,
        issues: inout [InvariantIssue]
    ) {
        let requiredKeys = [
            "rate_limit_middleware_diag_summary_auth_score",
            "rate_limit_middleware_diag_summary_global_score",
            "rate_limit_middleware_diag_summary_score_delta",
            "rate_limit_middleware_diag_summary_combined_advisories",
            "rate_limit_middleware_diag_summary_history_count"
        ]

        for key in requiredKeys where summary[key] == nil {
            issues.append(InvariantIssue(code: "summary_key_missing_\(key)", message: "Summary metadata key is missing: \(key)", severity: .warning))
        }

        let authScore = int(summary, key: "rate_limit_middleware_diag_summary_auth_score")
        let globalScore = int(summary, key: "rate_limit_middleware_diag_summary_global_score")
        let summaryDelta = int(summary, key: "rate_limit_middleware_diag_summary_score_delta")
        let combinedAdvisories = int(summary, key: "rate_limit_middleware_diag_summary_combined_advisories")
        let historyCount = int(summary, key: "rate_limit_middleware_diag_summary_history_count")

        let numericValues = [authScore, globalScore, summaryDelta, combinedAdvisories, historyCount]
        if numericValues.contains(where: { $0 < 0 }) {
            issues.append(InvariantIssue(code: "summary_negative_value_detected", message: "Summary contains negative values, which violates diagnostics contract expectations.", severity: .error))
        }

        if auth != nil, global != nil {
            let computedDelta = abs(authScore - globalScore)
            if computedDelta != summaryDelta {
                issues.append(InvariantIssue(code: "summary_delta_mismatch", message: "Summary score delta does not match auth/global score difference.", severity: .warning))
            }
        }
    }

    private static func fingerprint(for issues: [InvariantIssue]) -> String {
        if issues.isEmpty {
            return "clean"
        }

        let basis = issues
            .map { "\($0.severity.rawValue):\($0.code)" }
            .sorted()
            .joined(separator: "|")
        return String(basis.hashValue)
    }

    private static func int(_ dictionary: [String: String], key: String) -> Int {
        guard let raw = dictionary[key], let parsed = Int(raw) else {
            return 0
        }
        return parsed
    }

    private static func levelLabel(_ level: Logger.Level) -> String {
        switch level {
        case .trace: return "trace"
        case .debug: return "debug"
        case .info: return "info"
        case .notice: return "notice"
        case .warning: return "warning"
        case .error: return "error"
        case .critical: return "critical"
        }
    }
}
