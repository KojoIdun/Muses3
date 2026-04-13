import Foundation
import Vapor

actor RedisRuntimeGovernanceDigestTracker {
    struct Policy: Sendable, Equatable {
        let enabled: Bool
        let historyLimit: Int
        let changeScoreDeltaThreshold: Int

        static let disabled = Policy(
            enabled: false,
            historyLimit: 0,
            changeScoreDeltaThreshold: 0
        )

        static let `default` = Policy(
            enabled: true,
            historyLimit: 128,
            changeScoreDeltaThreshold: 15
        )

        var normalized: Policy {
            guard enabled else {
                return .disabled
            }
            return Policy(
                enabled: true,
                historyLimit: max(16, historyLimit),
                changeScoreDeltaThreshold: max(5, changeScoreDeltaThreshold)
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

        var metadata: Logger.Metadata {
            [
                "redis_runtime_governance_digest_tracker_key": .string(key),
                "redis_runtime_governance_digest_tracker_event_count": .string(String(eventCount)),
                "redis_runtime_governance_digest_tracker_significant_change_count": .string(String(significantChangeCount)),
                "redis_runtime_governance_digest_tracker_last_risk_score": .string(String(lastDigest?.riskScore ?? -1)),
                "redis_runtime_governance_digest_tracker_last_risk_band": .string(lastDigest?.riskBand ?? "unknown")
            ]
        }
    }

    private struct State: Sendable {
        var policy: Policy
        var events: [DigestEvent]
        var significantChangeCount: Int
    }

    static let shared = RedisRuntimeGovernanceDigestTracker()

    private var states: [String: State] = [:]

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

        states[key] = State(
            policy: normalized,
            events: Array(priorEvents.suffix(normalized.historyLimit)),
            significantChangeCount: priorSignificant
        )

        logger.notice(
            "Redis governance digest tracker configured",
            metadata: [
                "\(domain.metadataPrefix)_redis_runtime_governance_digest_tracker_enabled": .string("true"),
                "\(domain.metadataPrefix)_redis_runtime_governance_digest_tracker_key": .string(key),
                "\(domain.metadataPrefix)_redis_runtime_governance_digest_tracker_history_limit": .string(String(normalized.historyLimit)),
                "\(domain.metadataPrefix)_redis_runtime_governance_digest_tracker_score_delta_threshold": .string(String(normalized.changeScoreDeltaThreshold))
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

        let trackerSnapshot = Snapshot(
            key: key,
            eventCount: state.events.count,
            lastDigest: state.events.last?.digest,
            significantChangeCount: state.significantChangeCount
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
                significantChangeCount: 0
            )
        }

        return Snapshot(
            key: key,
            eventCount: state.events.count,
            lastDigest: state.events.last?.digest,
            significantChangeCount: state.significantChangeCount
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
