import Foundation
import Vapor

actor RedisRuntimeGovernanceDigestTracker {
    struct Policy: Sendable, Equatable {
        let enabled: Bool
        let historyLimit: Int
        let changeScoreDeltaThreshold: Int
        let domainSummaryIntervalEvents: Int
        let domainSummaryHistoryLimit: Int

        static let disabled = Policy(
            enabled: false,
            historyLimit: 0,
            changeScoreDeltaThreshold: 0,
            domainSummaryIntervalEvents: 0,
            domainSummaryHistoryLimit: 0
        )

        static let `default` = Policy(
            enabled: true,
            historyLimit: 128,
            changeScoreDeltaThreshold: 15,
            domainSummaryIntervalEvents: 20,
            domainSummaryHistoryLimit: 64
        )

        var normalized: Policy {
            guard enabled else {
                return .disabled
            }
            return Policy(
                enabled: true,
                historyLimit: max(16, historyLimit),
                changeScoreDeltaThreshold: max(5, changeScoreDeltaThreshold),
                domainSummaryIntervalEvents: max(5, domainSummaryIntervalEvents),
                domainSummaryHistoryLimit: max(8, domainSummaryHistoryLimit)
            )
        }
    }

    struct DigestEvent: Sendable, Equatable {
        let key: String
        let digest: RedisRuntimeGovernanceDigest
        let timestamp: Date
        let significantChange: Bool
    }

    struct Snapshot: Sendable, Equatable {
        let key: String
        let eventCount: Int
        let lastDigest: RedisRuntimeGovernanceDigest?
        let significantChangeCount: Int
        let totalEvents: Int

        var metadata: Logger.Metadata {
            [
                "redis_runtime_governance_digest_tracker_key": .string(key),
                "redis_runtime_governance_digest_tracker_event_count": .string(String(eventCount)),
                "redis_runtime_governance_digest_tracker_significant_change_count": .string(String(significantChangeCount)),
                "redis_runtime_governance_digest_tracker_total_events": .string(String(totalEvents)),
                "redis_runtime_governance_digest_tracker_last_risk_score": .string(String(lastDigest?.riskScore ?? -1)),
                "redis_runtime_governance_digest_tracker_last_risk_band": .string(lastDigest?.riskBand ?? "unknown")
            ]
        }
    }


    struct DomainSummarySnapshot: Sendable, Equatable {
        let domain: RedisLimiterDomain
        let summaryCount: Int
        let lastSummary: RedisRuntimeGovernanceDigestDomainSummary?

        var metadata: Logger.Metadata {
            [
                "redis_runtime_governance_digest_domain_summary_count": .string(String(summaryCount)),
                "redis_runtime_governance_digest_domain_summary_last_band": .string(lastSummary?.overallRiskBand ?? "unknown"),
                "redis_runtime_governance_digest_domain_summary_last_avg_risk": .string(String(format: "%.2f", lastSummary?.averageRiskScore ?? 0))
            ]
        }
    }

    private struct State: Sendable {
        var policy: Policy
        var events: [DigestEvent]
        var significantChangeCount: Int
        var totalEvents: Int
    }

    static let shared = RedisRuntimeGovernanceDigestTracker()

    private var states: [String: State] = [:]
    private var lastDomainSummaryByDomain: [RedisLimiterDomain: RedisRuntimeGovernanceDigestDomainSummary] = [:]
    private var domainSummaryHistoryByDomain: [RedisLimiterDomain: [RedisRuntimeGovernanceDigestDomainSummary]] = [:]

    func configure(
        domain: RedisLimiterDomain,
        endpoint: RedisRuntimeEndpoint?,
        policy: Policy,
        logger: Logger
    ) {
        let normalized = policy.normalized
        let key = RedisRuntimeGovernanceTracker.monitorKey(domain: domain, endpoint: endpoint)

        if normalized.enabled == false {
            states[key] = nil
            logger.notice(
                "Redis governance digest tracker disabled",
                metadata: [
                    "\(domain.metadataPrefix)_redis_runtime_governance_digest_tracker_enabled": .string("false"),
                    "\(domain.metadataPrefix)_redis_runtime_governance_digest_tracker_key": .string(key)
                ]
            )
            return
        }

        let priorEvents = states[key]?.events ?? []
        let priorSignificant = states[key]?.significantChangeCount ?? 0
        let priorTotalEvents = states[key]?.totalEvents ?? priorEvents.count

        states[key] = State(
            policy: normalized,
            events: Array(priorEvents.suffix(normalized.historyLimit)),
            significantChangeCount: priorSignificant,
            totalEvents: priorTotalEvents
        )

        logger.notice(
            "Redis governance digest tracker configured",
            metadata: [
                "\(domain.metadataPrefix)_redis_runtime_governance_digest_tracker_enabled": .string("true"),
                "\(domain.metadataPrefix)_redis_runtime_governance_digest_tracker_key": .string(key),
                "\(domain.metadataPrefix)_redis_runtime_governance_digest_tracker_history_limit": .string(String(normalized.historyLimit)),
                "\(domain.metadataPrefix)_redis_runtime_governance_digest_tracker_score_delta_threshold": .string(String(normalized.changeScoreDeltaThreshold)),
                "\(domain.metadataPrefix)_redis_runtime_governance_digest_tracker_domain_summary_interval_events": .string(String(normalized.domainSummaryIntervalEvents)),
                "\(domain.metadataPrefix)_redis_runtime_governance_digest_tracker_domain_summary_history_limit": .string(String(normalized.domainSummaryHistoryLimit))
            ]
        )
    }

    func recordAndLog(
        digest: RedisRuntimeGovernanceDigest,
        domain: RedisLimiterDomain,
        endpoint: RedisRuntimeEndpoint?,
        logger: Logger,
        metadataPrefix: String
    ) {
        let key = RedisRuntimeGovernanceTracker.monitorKey(domain: domain, endpoint: endpoint)

        guard var state = states[key], state.policy.enabled else {
            RedisRuntimeGovernanceDigestReporter.logDigest(
                digest,
                logger: logger,
                metadataPrefix: metadataPrefix
            )
            return
        }

        let previous = state.events.last?.digest
        let significantChange = isSignificantChange(
            current: digest,
            previous: previous,
            scoreDeltaThreshold: state.policy.changeScoreDeltaThreshold
        )

        let event = DigestEvent(
            key: key,
            digest: digest,
            timestamp: Date(),
            significantChange: significantChange
        )
        state.events.append(event)
        if state.events.count > state.policy.historyLimit {
            state.events = Array(state.events.suffix(state.policy.historyLimit))
        }
        if significantChange {
            state.significantChangeCount += 1
        }
        state.totalEvents += 1

        states[key] = state

        if significantChange {
            RedisRuntimeGovernanceDigestReporter.logDigestIfSignificant(
                current: digest,
                previous: previous,
                logger: logger,
                metadataPrefix: metadataPrefix
            )
        } else {
            RedisRuntimeGovernanceDigestReporter.logDigest(
                digest,
                logger: logger,
                metadataPrefix: metadataPrefix
            )
        }


        if state.totalEvents % state.policy.domainSummaryIntervalEvents == 0 {
            let domainDigests = latestDigestsByKey(for: domain)
            let summary = RedisRuntimeGovernanceDigestDomainReporter.summarize(
                domain: domain,
                digestsByKey: domainDigests,
                significantChangeCount: state.significantChangeCount
            )
            let previousSummary = lastDomainSummaryByDomain[domain]
            let materialShift = RedisRuntimeGovernanceDigestDomainReporter.hasMaterialShift(
                previous: previousSummary,
                current: summary
            )
            RedisRuntimeGovernanceDigestDomainReporter.logSummary(
                summary,
                logger: logger,
                metadataPrefix: metadataPrefix,
                force: materialShift
            )
            lastDomainSummaryByDomain[domain] = summary
            var history = domainSummaryHistoryByDomain[domain] ?? []
            history.append(summary)
            if history.count > state.policy.domainSummaryHistoryLimit {
                history = Array(history.suffix(state.policy.domainSummaryHistoryLimit))
            }
            domainSummaryHistoryByDomain[domain] = history
        }

        await RedisRuntimeGovernanceDigestAuditTrail.shared.record(
            digest: digest,
            significantChange: significantChange,
            logger: logger,
            metadataPrefix: metadataPrefix
        )

        let trackerSnapshot = Snapshot(
            key: key,
            eventCount: state.events.count,
            lastDigest: state.events.last?.digest,
            significantChangeCount: state.significantChangeCount,
            totalEvents: state.totalEvents
        )
        var metadata = trackerSnapshot.metadata
        metadata["\(metadataPrefix)_redis_runtime_governance_digest_tracker_significant_change"] = .string(significantChange ? "true" : "false")

        logger.notice(
            "Redis governance digest tracker snapshot",
            metadata: metadata
        )
    }

    func snapshot(
        domain: RedisLimiterDomain,
        endpoint: RedisRuntimeEndpoint?
    ) -> Snapshot {
        let key = RedisRuntimeGovernanceTracker.monitorKey(domain: domain, endpoint: endpoint)
        guard let state = states[key] else {
            return Snapshot(
                key: key,
                eventCount: 0,
                lastDigest: nil,
                significantChangeCount: 0,
                totalEvents: 0
            )
        }

        return Snapshot(
            key: key,
            eventCount: state.events.count,
            lastDigest: state.events.last?.digest,
            significantChangeCount: state.significantChangeCount,
            totalEvents: state.totalEvents
        )
    }

    func recentEvents(
        domain: RedisLimiterDomain,
        endpoint: RedisRuntimeEndpoint?,
        limit: Int = 20
    ) -> [DigestEvent] {
        let key = RedisRuntimeGovernanceTracker.monitorKey(domain: domain, endpoint: endpoint)
        guard let state = states[key] else {
            return []
        }

        let bounded = max(1, min(limit, state.policy.historyLimit))
        return Array(state.events.suffix(bounded))
    }



    func domainSummarySnapshot(
        domain: RedisLimiterDomain
    ) -> DomainSummarySnapshot {
        let history = domainSummaryHistoryByDomain[domain] ?? []
        return DomainSummarySnapshot(
            domain: domain,
            summaryCount: history.count,
            lastSummary: history.last
        )
    }

    func recentDomainSummaries(
        domain: RedisLimiterDomain,
        limit: Int = 20
    ) -> [RedisRuntimeGovernanceDigestDomainSummary] {
        let history = domainSummaryHistoryByDomain[domain] ?? []

        let configuredLimit = states
            .filter { $0.key.hasPrefix("\(domain.rawValue):") }
            .map { $0.value.policy.domainSummaryHistoryLimit }
            .max() ?? 20

        let bounded = max(1, min(limit, configuredLimit))
        return Array(history.suffix(bounded))
    }

    private func latestDigestsByKey(for domain: RedisLimiterDomain) -> [String: RedisRuntimeGovernanceDigest] {
        var result: [String: RedisRuntimeGovernanceDigest] = [:]
        for (key, state) in states {
            guard key.hasPrefix("\(domain.rawValue):") else {
                continue
            }
            if let digest = state.events.last?.digest {
                result[key] = digest
            }
        }
        return result
    }

    private func isSignificantChange(
        current: RedisRuntimeGovernanceDigest,
        previous: RedisRuntimeGovernanceDigest?,
        scoreDeltaThreshold: Int
    ) -> Bool {
        guard let previous else {
            return true
        }

        if previous.riskBand != current.riskBand {
            return true
        }

        if abs(previous.riskScore - current.riskScore) >= scoreDeltaThreshold {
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
}
