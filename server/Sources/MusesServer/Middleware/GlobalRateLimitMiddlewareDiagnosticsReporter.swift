import Foundation
import Vapor

struct GlobalRateLimitMiddlewareDiagnosticsAssessment: Sendable, Equatable {
    let severity: Logger.Level
    let score: Int
    let advisories: [String]
    let compactDescription: String

    var metadata: Logger.Metadata {
        [
            "global_rate_limit_runtime_diagnostics_score": .string(String(score)),
            "global_rate_limit_runtime_diagnostics_severity": .string(severityLabel(severity)),
            "global_rate_limit_runtime_diagnostics_advisory_count": .string(String(advisories.count)),
            "global_rate_limit_runtime_diagnostics_advisories": .array(advisories.map { .string($0) }),
            "global_rate_limit_runtime_diagnostics_compact_description": .string(compactDescription)
        ]
    }
}

enum GlobalRateLimitMiddlewareDiagnosticsReporter {
    static func assess(
        snapshot: GlobalRateLimitMiddleware.RuntimeDiagnosticsSnapshot
    ) -> GlobalRateLimitMiddlewareDiagnosticsAssessment {
        let advisories = advisoryMessages(snapshot: snapshot)
        let score = riskScore(snapshot: snapshot, advisories: advisories)
        let severity = severityLevel(score: score)
        let compactDescription = compactDescription(snapshot: snapshot, score: score, advisories: advisories)

        return GlobalRateLimitMiddlewareDiagnosticsAssessment(
            severity: severity,
            score: score,
            advisories: advisories,
            compactDescription: compactDescription
        )
    }

    static func logRuntimeSnapshot(
        snapshot: GlobalRateLimitMiddleware.RuntimeDiagnosticsSnapshot,
        logger: Logger
    ) {
        let assessment = assess(snapshot: snapshot)
        var metadata = snapshotMetadata(snapshot)
        for (key, value) in assessment.metadata {
            metadata[key] = value
        }

        switch assessment.severity {
        case .error:
            logger.error("Global middleware runtime diagnostics snapshot", metadata: metadata)
        case .warning:
            logger.warning("Global middleware runtime diagnostics snapshot", metadata: metadata)
        default:
            logger.notice("Global middleware runtime diagnostics snapshot", metadata: metadata)
        }

        Task {
            await RateLimitMiddlewareDiagnosticsCoordinator.shared.recordGlobal(
                score: assessment.score,
                severity: severityLabel(assessment.severity),
                advisories: assessment.advisories,
                compactDescription: assessment.compactDescription,
                logger: logger
            )
        }
    }

    private static func snapshotMetadata(
        _ snapshot: GlobalRateLimitMiddleware.RuntimeDiagnosticsSnapshot
    ) -> Logger.Metadata {
        snapshot.metadata.reduce(into: Logger.Metadata()) { partial, entry in
            partial[entry.key] = .string(entry.value)
        }
    }

    static func advisoryMessages(
        snapshot: GlobalRateLimitMiddleware.RuntimeDiagnosticsSnapshot
    ) -> [String] {
        var advisories: [String] = []

        if snapshot.defaultLimitPerWindow <= 10 {
            advisories.append("aggressive_default_limit")
        }
        if snapshot.defaultWindowSeconds >= 600 {
            advisories.append("very_high_default_window")
        }
        if snapshot.policyRawCount == 0 {
            advisories.append("no_policy_overrides_configured")
        }
        if snapshot.policyIgnoredCount > 0 {
            advisories.append("ignored_policy_entries_detected")
        }
        if snapshot.prefixRuleCount > 0, snapshot.exactRuleCount == 0 {
            advisories.append("prefix_only_policy_rules")
        }
        if snapshot.methodQualifiedRuleCount == 0, snapshot.policyAcceptedCount > 0 {
            advisories.append("no_method_qualified_policy_rules")
        }
        if snapshot.exemptPatternAccepted > 10 {
            advisories.append("high_exempt_path_count")
        }
        if snapshot.exemptPatternIgnored > 0 {
            advisories.append("ignored_exempt_path_entries")
        }
        if snapshot.emitPolicyHeaders == false {
            advisories.append("policy_headers_disabled")
        }
        if snapshot.emitBypassHeaders == false {
            advisories.append("bypass_headers_disabled")
        }
        if snapshot.emitBypassReasonHeaders == false {
            advisories.append("bypass_reason_headers_disabled")
        }

        return advisories
    }

    static func riskScore(
        snapshot: GlobalRateLimitMiddleware.RuntimeDiagnosticsSnapshot,
        advisories: [String]
    ) -> Int {
        var score = 0

        if snapshot.defaultLimitPerWindow <= 10 {
            score += 10
        } else if snapshot.defaultLimitPerWindow <= 30 {
            score += 5
        }
        if snapshot.defaultWindowSeconds >= 600 {
            score += 10
        } else if snapshot.defaultWindowSeconds >= 300 {
            score += 5
        }
        if snapshot.policyRawCount == 0 {
            score += 6
        }
        if snapshot.policyIgnoredCount > 0 {
            score += min(30, snapshot.policyIgnoredCount * 5)
        }
        if snapshot.prefixRuleCount > 0, snapshot.exactRuleCount == 0 {
            score += 8
        }
        if snapshot.methodQualifiedRuleCount == 0, snapshot.policyAcceptedCount > 0 {
            score += 6
        }
        if snapshot.exemptPatternAccepted > 10 {
            score += 6
        }
        if snapshot.exemptPatternIgnored > 0 {
            score += min(10, snapshot.exemptPatternIgnored * 2)
        }
        if snapshot.emitPolicyHeaders == false {
            score += 6
        }
        if snapshot.emitBypassHeaders == false {
            score += 4
        }
        if snapshot.emitBypassReasonHeaders == false {
            score += 4
        }

        if advisories.count >= 6 {
            score += 8
        } else if advisories.count >= 3 {
            score += 4
        }

        return min(100, score)
    }

    static func severityLevel(score: Int) -> Logger.Level {
        switch score {
        case 0..<20:
            return .notice
        case 20..<45:
            return .info
        case 45..<70:
            return .warning
        default:
            return .error
        }
    }

    static func compactDescription(
        snapshot: GlobalRateLimitMiddleware.RuntimeDiagnosticsSnapshot,
        score: Int,
        advisories: [String]
    ) -> String {
        [
            "default=\(snapshot.defaultLimitPerWindow)/\(snapshot.defaultWindowSeconds)",
            "policies=raw:\(snapshot.policyRawCount),accepted:\(snapshot.policyAcceptedCount),ignored:\(snapshot.policyIgnoredCount),exact:\(snapshot.exactRuleCount),prefix:\(snapshot.prefixRuleCount),method:\(snapshot.methodQualifiedRuleCount),any:\(snapshot.anyMethodRuleCount)",
            "exempt=total:\(snapshot.exemptPatternTotal),accepted:\(snapshot.exemptPatternAccepted),ignored:\(snapshot.exemptPatternIgnored)",
            "headers=policy:\(snapshot.emitPolicyHeaders ? "on" : "off"),bypass:\(snapshot.emitBypassHeaders ? "on" : "off"),bypass_reason:\(snapshot.emitBypassReasonHeaders ? "on" : "off")",
            "score=\(score)",
            "advisories=\(advisories.joined(separator: ","))"
        ].joined(separator: " ")
    }

    private static func severityLabel(_ level: Logger.Level) -> String {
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
