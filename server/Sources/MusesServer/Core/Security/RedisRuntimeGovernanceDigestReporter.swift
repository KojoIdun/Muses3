import Foundation
import Vapor

struct RedisRuntimeGovernanceDigest: Sendable, Equatable {
    let domain: RedisLimiterDomain
    let monitorKey: String
    let context: String
    let severity: RedisRuntimeGovernanceSeverity?
    let decisionCount: Int
    let transitionCount: Int
    let consecutiveDegradedCount: Int
    let consecutiveUnhealthyCount: Int
    let domainTrackedEndpointCount: Int
    let domainUnhealthyEndpointCount: Int
    let domainEscalateRecommendedCount: Int
    let riskScore: Int

    var metadata: Logger.Metadata {
        [
            "redis_runtime_governance_digest_domain": .string(domain.rawValue),
            "redis_runtime_governance_digest_monitor_key": .string(monitorKey),
            "redis_runtime_governance_digest_context": .string(context),
            "redis_runtime_governance_digest_severity": .string(severity?.rawValue ?? "unknown"),
            "redis_runtime_governance_digest_decision_count": .string(String(decisionCount)),
            "redis_runtime_governance_digest_transition_count": .string(String(transitionCount)),
            "redis_runtime_governance_digest_consecutive_degraded": .string(String(consecutiveDegradedCount)),
            "redis_runtime_governance_digest_consecutive_unhealthy": .string(String(consecutiveUnhealthyCount)),
            "redis_runtime_governance_digest_domain_tracked_endpoint_count": .string(String(domainTrackedEndpointCount)),
            "redis_runtime_governance_digest_domain_unhealthy_endpoint_count": .string(String(domainUnhealthyEndpointCount)),
            "redis_runtime_governance_digest_domain_escalate_recommended_count": .string(String(domainEscalateRecommendedCount)),
            "redis_runtime_governance_digest_risk_score": .string(String(riskScore)),
            "redis_runtime_governance_digest_risk_band": .string(riskBand)
        ]
    }

    var riskBand: String {
        switch riskScore {
        case 0..<20:
            return "low"
        case 20..<50:
            return "medium"
        case 50..<80:
            return "high"
        default:
            return "critical"
        }
    }

    var compactDescription: String {
        [
            "domain=\(domain.rawValue)",
            "key=\(monitorKey)",
            "context=\(context)",
            "severity=\(severity?.rawValue ?? "unknown")",
            "decisions=\(decisionCount)",
            "transitions=\(transitionCount)",
            "degraded_streak=\(consecutiveDegradedCount)",
            "unhealthy_streak=\(consecutiveUnhealthyCount)",
            "domain_unhealthy=\(domainUnhealthyEndpointCount)",
            "domain_escalate=\(domainEscalateRecommendedCount)",
            "risk=\(riskScore):\(riskBand)"
        ].joined(separator: " ")
    }
}

enum RedisRuntimeGovernanceDigestReporter {
    static func buildDigest(
        domain: RedisLimiterDomain,
        endpoint: RedisRuntimeEndpoint?,
        context: String,
        trackerSnapshot: RedisRuntimeGovernanceTracker.Snapshot,
        domainSummary: RedisRuntimeGovernanceTracker.DomainSummary
    ) -> RedisRuntimeGovernanceDigest {
        let risk = riskScore(
            severity: trackerSnapshot.lastSeverity,
            consecutiveDegradedCount: trackerSnapshot.consecutiveDegradedCount,
            consecutiveUnhealthyCount: trackerSnapshot.consecutiveUnhealthyCount,
            transitionCount: trackerSnapshot.transitionCount,
            domainUnhealthyEndpointCount: domainSummary.unhealthyEndpointCount,
            domainEscalateRecommendedCount: domainSummary.escalateRecommendedCount
        )

        return RedisRuntimeGovernanceDigest(
            domain: domain,
            monitorKey: RedisRuntimeGovernanceTracker.monitorKey(domain: domain, endpoint: endpoint),
            context: context,
            severity: trackerSnapshot.lastSeverity,
            decisionCount: trackerSnapshot.decisionCount,
            transitionCount: trackerSnapshot.transitionCount,
            consecutiveDegradedCount: trackerSnapshot.consecutiveDegradedCount,
            consecutiveUnhealthyCount: trackerSnapshot.consecutiveUnhealthyCount,
            domainTrackedEndpointCount: domainSummary.trackedEndpointCount,
            domainUnhealthyEndpointCount: domainSummary.unhealthyEndpointCount,
            domainEscalateRecommendedCount: domainSummary.escalateRecommendedCount,
            riskScore: risk
        )
    }

    static func logDigest(
        _ digest: RedisRuntimeGovernanceDigest,
        logger: Logger,
        metadataPrefix: String
    ) {
        var metadata = digest.metadata
        metadata["\(metadataPrefix)_redis_runtime_governance_digest"] = .string(digest.compactDescription)

        switch digest.riskBand {
        case "low":
            logger.notice("Redis runtime governance digest", metadata: metadata)
        case "medium":
            logger.info("Redis runtime governance digest", metadata: metadata)
        case "high":
            logger.warning("Redis runtime governance digest", metadata: metadata)
        default:
            logger.error("Redis runtime governance digest", metadata: metadata)
        }
    }

    static func logDigestIfSignificant(
        current: RedisRuntimeGovernanceDigest,
        previous: RedisRuntimeGovernanceDigest?,
        logger: Logger,
        metadataPrefix: String
    ) {
        guard isSignificantChange(current: current, previous: previous) else {
            return
        }

        var metadata = current.metadata
        metadata["\(metadataPrefix)_redis_runtime_governance_digest"] = .string(current.compactDescription)

        if let previous {
            metadata["\(metadataPrefix)_redis_runtime_governance_digest_previous"] = .string(previous.compactDescription)
        }

        switch current.riskBand {
        case "low":
            logger.notice("Redis runtime governance digest changed", metadata: metadata)
        case "medium":
            logger.info("Redis runtime governance digest changed", metadata: metadata)
        case "high":
            logger.warning("Redis runtime governance digest changed", metadata: metadata)
        default:
            logger.error("Redis runtime governance digest changed", metadata: metadata)
        }
    }

    private static func isSignificantChange(
        current: RedisRuntimeGovernanceDigest,
        previous: RedisRuntimeGovernanceDigest?
    ) -> Bool {
        guard let previous else {
            return true
        }

        if previous.riskBand != current.riskBand {
            return true
        }

        if abs(previous.riskScore - current.riskScore) >= 15 {
            return true
        }

        if previous.domainUnhealthyEndpointCount != current.domainUnhealthyEndpointCount {
            return true
        }

        if previous.domainEscalateRecommendedCount != current.domainEscalateRecommendedCount {
            return true
        }

        if previous.consecutiveUnhealthyCount != current.consecutiveUnhealthyCount {
            return true
        }

        return false
    }

    private static func riskScore(
        severity: RedisRuntimeGovernanceSeverity?,
        consecutiveDegradedCount: Int,
        consecutiveUnhealthyCount: Int,
        transitionCount: Int,
        domainUnhealthyEndpointCount: Int,
        domainEscalateRecommendedCount: Int
    ) -> Int {
        var score = 0

        switch severity {
        case .healthy:
            score += 5
        case .degraded:
            score += 35
        case .unhealthy:
            score += 65
        case .none:
            score += 15
        }

        score += min(20, consecutiveDegradedCount * 3)
        score += min(25, consecutiveUnhealthyCount * 8)
        score += min(10, transitionCount / 4)
        score += min(25, domainUnhealthyEndpointCount * 6)
        score += min(15, domainEscalateRecommendedCount * 3)

        return min(100, max(0, score))
    }
}
