import Foundation
import Vapor

struct RedisRuntimeGovernanceDigestDomainSummary: Sendable, Equatable {
    let domain: RedisLimiterDomain
    let keyCount: Int
    let eventCount: Int
    let significantChangeCount: Int
    let lowRiskCount: Int
    let mediumRiskCount: Int
    let highRiskCount: Int
    let criticalRiskCount: Int
    let averageRiskScore: Double
    let maxRiskScore: Int
    let minRiskScore: Int

    var metadata: Logger.Metadata {
        [
            "redis_runtime_governance_digest_domain": .string(domain.rawValue),
            "redis_runtime_governance_digest_domain_key_count": .string(String(keyCount)),
            "redis_runtime_governance_digest_domain_event_count": .string(String(eventCount)),
            "redis_runtime_governance_digest_domain_significant_change_count": .string(String(significantChangeCount)),
            "redis_runtime_governance_digest_domain_low_count": .string(String(lowRiskCount)),
            "redis_runtime_governance_digest_domain_medium_count": .string(String(mediumRiskCount)),
            "redis_runtime_governance_digest_domain_high_count": .string(String(highRiskCount)),
            "redis_runtime_governance_digest_domain_critical_count": .string(String(criticalRiskCount)),
            "redis_runtime_governance_digest_domain_average_risk_score": .string(String(format: "%.2f", averageRiskScore)),
            "redis_runtime_governance_digest_domain_max_risk_score": .string(String(maxRiskScore)),
            "redis_runtime_governance_digest_domain_min_risk_score": .string(String(minRiskScore)),
            "redis_runtime_governance_digest_domain_risk_band": .string(overallRiskBand)
        ]
    }

    var overallRiskBand: String {
        if criticalRiskCount > 0 { return "critical" }
        if highRiskCount > 0 { return "high" }
        if mediumRiskCount > 0 { return "medium" }
        return "low"
    }

    var compactDescription: String {
        [
            "domain=\(domain.rawValue)",
            "keys=\(keyCount)",
            "events=\(eventCount)",
            "significant=\(significantChangeCount)",
            "risk_counts=\(lowRiskCount)/\(mediumRiskCount)/\(highRiskCount)/\(criticalRiskCount)",
            "avg=\(String(format: "%.2f", averageRiskScore))",
            "max=\(maxRiskScore)",
            "min=\(minRiskScore)",
            "overall=\(overallRiskBand)"
        ].joined(separator: " ")
    }
}

enum RedisRuntimeGovernanceDigestDomainReporter {
    static func summarize(
        domain: RedisLimiterDomain,
        digestsByKey: [String: RedisRuntimeGovernanceDigest],
        significantChangeCount: Int
    ) -> RedisRuntimeGovernanceDigestDomainSummary {
        let digests = Array(digestsByKey.values)

        var low = 0
        var medium = 0
        var high = 0
        var critical = 0
        var totalRisk = 0
        var minRisk = Int.max
        var maxRisk = Int.min

        for digest in digests {
            totalRisk += digest.riskScore
            minRisk = min(minRisk, digest.riskScore)
            maxRisk = max(maxRisk, digest.riskScore)

            switch digest.riskBand {
            case "low":
                low += 1
            case "medium":
                medium += 1
            case "high":
                high += 1
            default:
                critical += 1
            }
        }

        let count = max(1, digests.count)
        let average = Double(totalRisk) / Double(count)
        let boundedMin = digests.isEmpty ? 0 : minRisk
        let boundedMax = digests.isEmpty ? 0 : maxRisk

        return RedisRuntimeGovernanceDigestDomainSummary(
            domain: domain,
            keyCount: digestsByKey.count,
            eventCount: digests.count,
            significantChangeCount: significantChangeCount,
            lowRiskCount: low,
            mediumRiskCount: medium,
            highRiskCount: high,
            criticalRiskCount: critical,
            averageRiskScore: average,
            maxRiskScore: boundedMax,
            minRiskScore: boundedMin
        )
    }

    static func logSummary(
        _ summary: RedisRuntimeGovernanceDigestDomainSummary,
        logger: Logger,
        metadataPrefix: String,
        force: Bool = false
    ) {
        guard force || shouldLog(summary) else {
            return
        }

        var metadata = summary.metadata
        metadata["\(metadataPrefix)_redis_runtime_governance_digest_domain_summary"] = .string(summary.compactDescription)

        switch summary.overallRiskBand {
        case "low":
            logger.notice("Redis governance digest domain summary", metadata: metadata)
        case "medium":
            logger.info("Redis governance digest domain summary", metadata: metadata)
        case "high":
            logger.warning("Redis governance digest domain summary", metadata: metadata)
        default:
            logger.error("Redis governance digest domain summary", metadata: metadata)
        }
    }

    static func shouldLog(
        _ summary: RedisRuntimeGovernanceDigestDomainSummary
    ) -> Bool {
        if summary.criticalRiskCount > 0 {
            return true
        }

        if summary.highRiskCount > 0, summary.significantChangeCount > 0 {
            return true
        }

        if summary.averageRiskScore >= 45 {
            return true
        }

        if summary.significantChangeCount >= 3 {
            return true
        }

        return false
    }

    static func hasMaterialShift(
        previous: RedisRuntimeGovernanceDigestDomainSummary?,
        current: RedisRuntimeGovernanceDigestDomainSummary
    ) -> Bool {
        guard let previous else {
            return true
        }

        if previous.overallRiskBand != current.overallRiskBand {
            return true
        }

        if abs(previous.averageRiskScore - current.averageRiskScore) >= 8 {
            return true
        }

        if previous.criticalRiskCount != current.criticalRiskCount {
            return true
        }

        if previous.highRiskCount != current.highRiskCount {
            return true
        }

        if previous.significantChangeCount != current.significantChangeCount {
            return true
        }

        return false
    }
}
