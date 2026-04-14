import Foundation
import Vapor

enum RateLimitMiddlewareDiagnosticsRunbook {
    struct Recommendation: Sendable, Equatable {
        let code: String
        let message: String
        let severity: Logger.Level

        var metadata: Logger.Metadata {
            [
                "rate_limit_middleware_diag_runbook_code": .string(code),
                "rate_limit_middleware_diag_runbook_message": .string(message),
                "rate_limit_middleware_diag_runbook_severity": .string(severityLabel(severity))
            ]
        }
    }

    static func recommendations(
        from summary: [String: String]
    ) -> [Recommendation] {
        let authScore = int(summary, key: "rate_limit_middleware_diag_summary_auth_score")
        let globalScore = int(summary, key: "rate_limit_middleware_diag_summary_global_score")
        let scoreDelta = int(summary, key: "rate_limit_middleware_diag_summary_score_delta")
        let combinedAdvisories = int(summary, key: "rate_limit_middleware_diag_summary_combined_advisories")

        var output: [Recommendation] = []

        if authScore >= 60 {
            output.append(
                Recommendation(
                    code: "auth_middleware_diag_high_score",
                    message: "Auth middleware diagnostics score is high. Review auth policy overrides and bypass/header settings.",
                    severity: .warning
                )
            )
        }

        if globalScore >= 60 {
            output.append(
                Recommendation(
                    code: "global_middleware_diag_high_score",
                    message: "Global middleware diagnostics score is high. Review global policy overrides and exempt-path configuration.",
                    severity: .warning
                )
            )
        }

        if scoreDelta >= 40 {
            output.append(
                Recommendation(
                    code: "cross_domain_diag_score_drift",
                    message: "Auth/global diagnostics score drift is large. Reconcile policy and exempt-path hygiene between domains.",
                    severity: .warning
                )
            )
        }

        if combinedAdvisories >= 10 {
            output.append(
                Recommendation(
                    code: "cross_domain_diag_advisory_burst",
                    message: "Combined diagnostics advisories are elevated. Audit recent configuration changes before rollout.",
                    severity: .warning
                )
            )
        }

        if output.isEmpty {
            output.append(
                Recommendation(
                    code: "cross_domain_diag_healthy",
                    message: "Middleware diagnostics are within expected bounds.",
                    severity: .notice
                )
            )
        }

        return output
    }

    static func metadata(
        recommendations: [Recommendation]
    ) -> Logger.Metadata {
        var metadata: Logger.Metadata = [
            "rate_limit_middleware_diag_runbook_recommendation_count": .string(String(recommendations.count))
        ]

        let topSeverity = recommendations.map(\.severity).max(by: severityRank(_: ) < severityRank(_: )) ?? .notice
        metadata["rate_limit_middleware_diag_runbook_top_severity"] = .string(severityLabel(topSeverity))

        for (index, recommendation) in recommendations.prefix(6).enumerated() {
            metadata["rate_limit_middleware_diag_runbook_\(index)_code"] = .string(recommendation.code)
            metadata["rate_limit_middleware_diag_runbook_\(index)_message"] = .string(recommendation.message)
            metadata["rate_limit_middleware_diag_runbook_\(index)_severity"] = .string(severityLabel(recommendation.severity))
        }

        if recommendations.count > 6 {
            metadata["rate_limit_middleware_diag_runbook_truncated"] = .string("true")
        }

        return metadata
    }

    static func logRecommendations(
        summary: [String: String],
        logger: Logger
    ) {
        let recommendations = recommendations(from: summary)
        var metadata = metadata(recommendations: recommendations)
        for (key, value) in summary {
            metadata[key] = .string(value)
        }

        let topSeverity = recommendations.map(\.severity).max(by: severityRank(_: ) < severityRank(_: )) ?? .notice
        switch topSeverity {
        case .error:
            logger.error("Rate-limit middleware diagnostics runbook", metadata: metadata)
        case .warning:
            logger.warning("Rate-limit middleware diagnostics runbook", metadata: metadata)
        default:
            logger.notice("Rate-limit middleware diagnostics runbook", metadata: metadata)
        }
    }

    private static func int(_ dictionary: [String: String], key: String) -> Int {
        guard let value = dictionary[key], let parsed = Int(value) else {
            return 0
        }
        return parsed
    }

    private static func severityRank(_ severity: Logger.Level) -> Int {
        switch severity {
        case .trace: return 0
        case .debug: return 1
        case .info: return 2
        case .notice: return 3
        case .warning: return 4
        case .error: return 5
        case .critical: return 6
        }
    }

    private static func severityLabel(_ severity: Logger.Level) -> String {
        switch severity {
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
