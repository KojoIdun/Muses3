import Foundation
import Vapor

struct AuthRateLimitMiddlewareDiagnosticsAssessment: Sendable, Equatable {
    let severity: Logger.Level
    let score: Int
    let advisoryMessages: [String]
    let compactDescription: String

    var metadata: Logger.Metadata {
        [
            "auth_rate_limit_runtime_diagnostics_score": .string(String(score)),
            "auth_rate_limit_runtime_diagnostics_severity": .string(severity.label),
            "auth_rate_limit_runtime_diagnostics_advisory_count": .string(String(advisoryMessages.count)),
            "auth_rate_limit_runtime_diagnostics_advisories": .array(advisoryMessages.map { .string($0) }),
            "auth_rate_limit_runtime_diagnostics_compact_description": .string(compactDescription)
        ]
    }
}

enum AuthRateLimitMiddlewareDiagnosticsReporter {
    static func assess(
        snapshot: AuthRateLimitMiddleware.RuntimeDiagnosticsSnapshot
    ) -> AuthRateLimitMiddlewareDiagnosticsAssessment {
        let advisories = advisoryMessages(snapshot: snapshot)
        let score = riskScore(snapshot: snapshot, advisories: advisories)
        let severity = severityLevel(score: score)
        let description = compactDescription(snapshot: snapshot, score: score, advisories: advisories)

        return AuthRateLimitMiddlewareDiagnosticsAssessment(
            severity: severity,
            score: score,
            advisoryMessages: advisories,
            compactDescription: description
        )
    }

    static func logRuntimeSnapshot(
        snapshot: AuthRateLimitMiddleware.RuntimeDiagnosticsSnapshot,
        logger: Logger
    ) {
        let assessment = assess(snapshot: snapshot)
        var metadata = snapshotMetadata(snapshot)

        for (key, value) in assessment.metadata {
            metadata[key] = value
        }

        switch assessment.severity {
        case .error:
            logger.error("Auth middleware runtime diagnostics snapshot", metadata: metadata)
        case .warning:
            logger.warning("Auth middleware runtime diagnostics snapshot", metadata: metadata)
        default:
            logger.notice("Auth middleware runtime diagnostics snapshot", metadata: metadata)
        }

        Task {
            await RateLimitMiddlewareDiagnosticsCoordinator.shared.recordAuth(
                score: assessment.score,
                severity: assessment.severity.label,
                advisories: assessment.advisoryMessages,
                compactDescription: assessment.compactDescription,
                logger: logger
            )
        }
    }

    private static func snapshotMetadata(
        _ snapshot: AuthRateLimitMiddleware.RuntimeDiagnosticsSnapshot
    ) -> Logger.Metadata {
        snapshot.metadata.reduce(into: Logger.Metadata()) { partial, entry in
            partial[entry.key] = .string(entry.value)
        }
    }

    static func advisoryMessages(
        snapshot: AuthRateLimitMiddleware.RuntimeDiagnosticsSnapshot
    ) -> [String] {
        var messages: [String] = []

        if snapshot.backendType.lowercased().contains("redis") {
            messages.append("redis_backend_selected")
        }
        if snapshot.backendType.lowercased().contains("inmemory") || snapshot.backendType.lowercased().contains("authratelimitstore") {
            messages.append("in_memory_backend_selected")
        }
        if snapshot.defaultMaxRequests <= 2 {
            messages.append("aggressive_default_max_requests")
        }
        if snapshot.defaultWindowSeconds >= 600 {
            messages.append("very_high_default_window_seconds")
        }
        if snapshot.configuredPolicyCount == 0 {
            messages.append("no_policy_overrides_configured")
        }
        if snapshot.ignoredPolicyCount > 0 {
            messages.append("ignored_policy_entries_detected")
        }
        if snapshot.duplicatePolicyCount > 0 {
            messages.append("duplicate_policy_entries_detected")
        }
        if snapshot.prefixPolicyCount > 0, snapshot.exactPolicyCount == 0 {
            messages.append("prefix_only_policy_configuration")
        }
        if snapshot.methodQualifiedPolicyCount == 0, snapshot.configuredPolicyCount > 0 {
            messages.append("no_method_qualified_policies")
        }
        if snapshot.exemptPatternAccepted > 5 {
            messages.append("high_exempt_path_count")
        }
        if snapshot.exemptPatternIgnored > 0 {
            messages.append("ignored_exempt_path_entries")
        }
        if snapshot.emitPolicyHeaders == false {
            messages.append("policy_headers_disabled")
        }
        if snapshot.emitBypassHeaders == false {
            messages.append("bypass_headers_disabled")
        }
        if snapshot.emitBypassReasonHeaders == false {
            messages.append("bypass_reason_headers_disabled")
        }

        return messages
    }

    static func riskScore(
        snapshot: AuthRateLimitMiddleware.RuntimeDiagnosticsSnapshot,
        advisories: [String]
    ) -> Int {
        var score = 0

        if snapshot.ignoredPolicyCount > 0 {
            score += min(30, snapshot.ignoredPolicyCount * 5)
        }
        if snapshot.duplicatePolicyCount > 0 {
            score += min(20, snapshot.duplicatePolicyCount * 4)
        }
        if snapshot.defaultMaxRequests <= 2 {
            score += 12
        } else if snapshot.defaultMaxRequests <= 5 {
            score += 6
        }

        if snapshot.defaultWindowSeconds >= 600 {
            score += 8
        } else if snapshot.defaultWindowSeconds >= 300 {
            score += 4
        }

        if snapshot.configuredPolicyCount == 0 {
            score += 4
        }
        if snapshot.methodQualifiedPolicyCount == 0, snapshot.configuredPolicyCount > 0 {
            score += 6
        }
        if snapshot.prefixPolicyCount > 0, snapshot.exactPolicyCount == 0 {
            score += 10
        }
        if snapshot.exemptPatternIgnored > 0 {
            score += min(10, snapshot.exemptPatternIgnored * 2)
        }
        if snapshot.exemptPatternAccepted > 5 {
            score += 8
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

        // Small penalty when many advisories are present even if individual weights are low.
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
        snapshot: AuthRateLimitMiddleware.RuntimeDiagnosticsSnapshot,
        score: Int,
        advisories: [String]
    ) -> String {
        [
            "backend=\(snapshot.backendType)",
            "default=\(snapshot.defaultMaxRequests)/\(Int(snapshot.defaultWindowSeconds))",
            "policies=configured:\(snapshot.configuredPolicyCount),parsed:\(snapshot.parsedPolicyCount),ignored:\(snapshot.ignoredPolicyCount),duplicates:\(snapshot.duplicatePolicyCount),exact:\(snapshot.exactPolicyCount),prefix:\(snapshot.prefixPolicyCount),method:\(snapshot.methodQualifiedPolicyCount)",
            "exempt=total:\(snapshot.exemptPatternTotal),accepted:\(snapshot.exemptPatternAccepted),ignored:\(snapshot.exemptPatternIgnored)",
            "headers=policy:\(snapshot.emitPolicyHeaders ? "on" : "off"),bypass:\(snapshot.emitBypassHeaders ? "on" : "off"),bypass_reason:\(snapshot.emitBypassReasonHeaders ? "on" : "off")",
            "score=\(score)",
            "advisories=\(advisories.joined(separator: ","))"
        ].joined(separator: " ")
    }
}

private extension Logger.Level {
    var label: String {
        switch self {
        case .trace:
            return "trace"
        case .debug:
            return "debug"
        case .info:
            return "info"
        case .notice:
            return "notice"
        case .warning:
            return "warning"
        case .error:
            return "error"
        case .critical:
            return "critical"
        }
    }
}
