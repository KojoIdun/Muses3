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
        }

        let code: String
        let message: String
        let severity: Severity

        var metadata: Logger.Metadata {
            [
                "rate_limit_middleware_diag_contract_issue_code": .string(code),
                "rate_limit_middleware_diag_contract_issue_message": .string(message),
                "rate_limit_middleware_diag_contract_issue_severity": .string(severity.rawValue)
            ]
        }
    }

    struct Report: Sendable, Equatable {
        let issues: [InvariantIssue]
        let computedAt: String
        let authPresent: Bool
        let globalPresent: Bool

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

        var metadata: Logger.Metadata {
            var metadata: Logger.Metadata = [
                "rate_limit_middleware_diag_contract_computed_at": .string(computedAt),
                "rate_limit_middleware_diag_contract_issue_count": .string(String(issues.count)),
                "rate_limit_middleware_diag_contract_has_errors": .string(hasErrors ? "true" : "false"),
                "rate_limit_middleware_diag_contract_has_warnings": .string(hasWarnings ? "true" : "false"),
                "rate_limit_middleware_diag_contract_auth_present": .string(authPresent ? "true" : "false"),
                "rate_limit_middleware_diag_contract_global_present": .string(globalPresent ? "true" : "false")
            ]

            if issues.isEmpty {
                metadata["rate_limit_middleware_diag_contract_status"] = .string("clean")
                return metadata
            }

            for (index, issue) in issues.prefix(8).enumerated() {
                metadata["rate_limit_middleware_diag_contract_issue_\(index)_code"] = .string(issue.code)
                metadata["rate_limit_middleware_diag_contract_issue_\(index)_message"] = .string(issue.message)
                metadata["rate_limit_middleware_diag_contract_issue_\(index)_severity"] = .string(issue.severity.rawValue)
            }

            if issues.count > 8 {
                metadata["rate_limit_middleware_diag_contract_issue_truncated"] = .string("true")
            }

            return metadata
        }
    }

    static func evaluate(
        auth: AuthRateLimitMiddleware.RuntimeDiagnosticsSnapshot?,
        global: GlobalRateLimitMiddleware.RuntimeDiagnosticsSnapshot?,
        summary: [String: String]
    ) -> Report {
        var issues: [InvariantIssue] = []

        validateSnapshotPresence(auth: auth, global: global, issues: &issues)
        validateAuthSnapshot(auth, issues: &issues)
        validateGlobalSnapshot(global, issues: &issues)
        validateCrossDomainParity(auth: auth, global: global, issues: &issues)
        validateSummary(summary, issues: &issues)

        return Report(
            issues: issues,
            computedAt: Date().ISO8601Format(),
            authPresent: auth != nil,
            globalPresent: global != nil
        )
    }

    static func logReport(
        auth: AuthRateLimitMiddleware.RuntimeDiagnosticsSnapshot?,
        global: GlobalRateLimitMiddleware.RuntimeDiagnosticsSnapshot?,
        summary: [String: String],
        logger: Logger
    ) {
        let report = evaluate(auth: auth, global: global, summary: summary)
        var metadata = report.metadata
        summary.forEach { key, value in
            metadata[key] = .string(value)
        }

        switch report.topLevel {
        case .error:
            logger.error("Rate-limit middleware diagnostics contract check", metadata: metadata)
        case .warning:
            logger.warning("Rate-limit middleware diagnostics contract check", metadata: metadata)
        default:
            logger.notice("Rate-limit middleware diagnostics contract check", metadata: metadata)
        }
    }

    private static func validateSnapshotPresence(
        auth: AuthRateLimitMiddleware.RuntimeDiagnosticsSnapshot?,
        global: GlobalRateLimitMiddleware.RuntimeDiagnosticsSnapshot?,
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
        }
    }

    private static func validateAuthSnapshot(
        _ auth: AuthRateLimitMiddleware.RuntimeDiagnosticsSnapshot?,
        issues: inout [InvariantIssue]
    ) {
        guard let auth else { return }

        if auth.parsedPolicyCount > auth.configuredPolicyCount {
            issues.append(
                InvariantIssue(
                    code: "auth_parsed_exceeds_configured",
                    message: "Auth parsed policy count exceeds configured policy count.",
                    severity: .error
                )
            )
        }

        if auth.exemptPatternAccepted > auth.exemptPatternTotal {
            issues.append(
                InvariantIssue(
                    code: "auth_exempt_accepted_exceeds_total",
                    message: "Auth exempt accepted count exceeds total configured exempt patterns.",
                    severity: .error
                )
            )
        }

        if auth.ignoredPolicyCount > auth.configuredPolicyCount {
            issues.append(
                InvariantIssue(
                    code: "auth_ignored_exceeds_configured",
                    message: "Auth ignored policy count exceeds configured policy count.",
                    severity: .error
                )
            )
        }
    }

    private static func validateGlobalSnapshot(
        _ global: GlobalRateLimitMiddleware.RuntimeDiagnosticsSnapshot?,
        issues: inout [InvariantIssue]
    ) {
        guard let global else { return }

        if global.policyAcceptedCount > global.policyRawCount {
            issues.append(
                InvariantIssue(
                    code: "global_accepted_exceeds_raw",
                    message: "Global accepted policy count exceeds raw configured policy count.",
                    severity: .error
                )
            )
        }

        if global.exemptPatternAccepted > global.exemptPatternTotal {
            issues.append(
                InvariantIssue(
                    code: "global_exempt_accepted_exceeds_total",
                    message: "Global exempt accepted count exceeds total configured exempt patterns.",
                    severity: .error
                )
            )
        }

        if global.policyIgnoredCount > global.policyRawCount {
            issues.append(
                InvariantIssue(
                    code: "global_ignored_exceeds_raw",
                    message: "Global ignored policy count exceeds raw configured policy count.",
                    severity: .error
                )
            )
        }
    }

    private static func validateCrossDomainParity(
        auth: AuthRateLimitMiddleware.RuntimeDiagnosticsSnapshot?,
        global: GlobalRateLimitMiddleware.RuntimeDiagnosticsSnapshot?,
        issues: inout [InvariantIssue]
    ) {
        guard let auth, let global else { return }

        if auth.emitPolicyHeaders != global.emitPolicyHeaders {
            issues.append(
                InvariantIssue(
                    code: "policy_header_parity_mismatch",
                    message: "Auth/global emitPolicyHeaders flags differ; this can cause operator confusion.",
                    severity: .warning
                )
            )
        }

        if auth.emitBypassHeaders != global.emitBypassHeaders {
            issues.append(
                InvariantIssue(
                    code: "bypass_header_parity_mismatch",
                    message: "Auth/global emitBypassHeaders flags differ; ensure this is intentional.",
                    severity: .warning
                )
            )
        }

        if auth.emitBypassReasonHeaders != global.emitBypassReasonHeaders {
            issues.append(
                InvariantIssue(
                    code: "bypass_reason_header_parity_mismatch",
                    message: "Auth/global emitBypassReasonHeaders flags differ; ensure this is intentional.",
                    severity: .warning
                )
            )
        }
    }

    private static func validateSummary(
        _ summary: [String: String],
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
            issues.append(
                InvariantIssue(
                    code: "summary_key_missing_\(key)",
                    message: "Summary metadata key is missing: \(key)",
                    severity: .warning
                )
            )
        }

        let parsedScores = [
            int(summary, key: "rate_limit_middleware_diag_summary_auth_score"),
            int(summary, key: "rate_limit_middleware_diag_summary_global_score"),
            int(summary, key: "rate_limit_middleware_diag_summary_score_delta"),
            int(summary, key: "rate_limit_middleware_diag_summary_combined_advisories"),
            int(summary, key: "rate_limit_middleware_diag_summary_history_count")
        ]

        if parsedScores.contains(where: { $0 < 0 }) {
            issues.append(
                InvariantIssue(
                    code: "summary_negative_value_detected",
                    message: "Summary contains negative values, which violates diagnostics contract expectations.",
                    severity: .error
                )
            )
        }
    }

    private static func int(_ dictionary: [String: String], key: String) -> Int {
        guard let raw = dictionary[key], let parsed = Int(raw) else {
            return 0
        }
        return parsed
    }
}
