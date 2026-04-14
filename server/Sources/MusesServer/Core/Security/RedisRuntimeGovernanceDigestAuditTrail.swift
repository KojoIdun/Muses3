import Foundation
import Vapor

actor RedisRuntimeGovernanceDigestAuditTrail {
    struct Policy: Sendable, Equatable {
        let enabled: Bool
        let historyLimit: Int
        let criticalOnly: Bool
        let snapshotIntervalEvents: Int

        static let disabled = Policy(
            enabled: false,
            historyLimit: 0,
            criticalOnly: false,
            snapshotIntervalEvents: 25
        )

        static let `default` = Policy(
            enabled: true,
            historyLimit: 256,
            criticalOnly: false,
            snapshotIntervalEvents: 0
        )

        var normalized: Policy {
            guard enabled else {
                return .disabled
            }

            return Policy(
                enabled: true,
                historyLimit: max(32, historyLimit),
                criticalOnly: criticalOnly,
                snapshotIntervalEvents: max(5, snapshotIntervalEvents)
            )
        }
    }

    struct Entry: Sendable, Equatable {
        let domain: RedisLimiterDomain
        let monitorKey: String
        let context: String
        let riskBand: String
        let riskScore: Int
        let significantChange: Bool
        let timestamp: Date

        var metadata: Logger.Metadata {
            [
                "redis_runtime_governance_audit_domain": .string(domain.rawValue),
                "redis_runtime_governance_audit_monitor_key": .string(monitorKey),
                "redis_runtime_governance_audit_context": .string(context),
                "redis_runtime_governance_audit_risk_band": .string(riskBand),
                "redis_runtime_governance_audit_risk_score": .string(String(riskScore)),
                "redis_runtime_governance_audit_significant_change": .string(significantChange ? "true" : "false"),
                "redis_runtime_governance_audit_timestamp": .string(timestamp.ISO8601Format())
            ]
        }
    }

    struct Snapshot: Sendable, Equatable {
        let domain: RedisLimiterDomain
        let totalEntries: Int
        let criticalEntries: Int
        let highEntries: Int
        let mediumEntries: Int
        let lowEntries: Int
        let lastEntry: Entry?

        var metadata: Logger.Metadata {
            [
                "redis_runtime_governance_audit_total_entries": .string(String(totalEntries)),
                "redis_runtime_governance_audit_critical_entries": .string(String(criticalEntries)),
                "redis_runtime_governance_audit_high_entries": .string(String(highEntries)),
                "redis_runtime_governance_audit_medium_entries": .string(String(mediumEntries)),
                "redis_runtime_governance_audit_low_entries": .string(String(lowEntries)),
                "redis_runtime_governance_audit_last_band": .string(lastEntry?.riskBand ?? "unknown"),
                "redis_runtime_governance_audit_last_score": .string(String(lastEntry?.riskScore ?? -1))
            ]
        }
    }

    static let shared = RedisRuntimeGovernanceDigestAuditTrail()

    private var policies: [RedisLimiterDomain: Policy] = [:]
    private var entriesByDomain: [RedisLimiterDomain: [Entry]] = [:]

    func configure(
        domain: RedisLimiterDomain,
        policy: Policy,
        logger: Logger
    ) {
        let normalized = policy.normalized
        policies[domain] = normalized

        if normalized.enabled == false {
            entriesByDomain[domain] = []
            logger.notice(
                "Redis governance digest audit trail disabled",
                metadata: [
                    "\(domain.metadataPrefix)_redis_runtime_governance_audit_enabled": .string("false")
                ]
            )
            return
        }

        let existing = entriesByDomain[domain] ?? []
        entriesByDomain[domain] = Array(existing.suffix(normalized.historyLimit))

        logger.notice(
            "Redis governance digest audit trail configured",
            metadata: [
                "\(domain.metadataPrefix)_redis_runtime_governance_audit_enabled": .string("true"),
                "\(domain.metadataPrefix)_redis_runtime_governance_audit_history_limit": .string(String(normalized.historyLimit)),
                "\(domain.metadataPrefix)_redis_runtime_governance_audit_critical_only": .string(normalized.criticalOnly ? "true" : "false"),
                "\(domain.metadataPrefix)_redis_runtime_governance_audit_snapshot_interval_events": .string(String(normalized.snapshotIntervalEvents))
            ]
        )
    }

    func record(
        digest: RedisRuntimeGovernanceDigest,
        significantChange: Bool,
        logger: Logger,
        metadataPrefix: String
    ) {
        let domain = digest.domain
        let policy = policies[domain] ?? .default
        guard policy.enabled else {
            return
        }

        if policy.criticalOnly, digest.riskBand != "critical" {
            return
        }

        let entry = Entry(
            domain: domain,
            monitorKey: digest.monitorKey,
            context: digest.context,
            riskBand: digest.riskBand,
            riskScore: digest.riskScore,
            significantChange: significantChange,
            timestamp: Date()
        )

        var entries = entriesByDomain[domain] ?? []
        entries.append(entry)
        if entries.count > policy.historyLimit {
            entries = Array(entries.suffix(policy.historyLimit))
        }
        entriesByDomain[domain] = entries


        if entries.count % policy.snapshotIntervalEvents == 0 {
            let snapshot = snapshot(domain: domain)
            var metadata = snapshot.metadata
            metadata["\(metadataPrefix)_redis_runtime_governance_audit_snapshot"] = .string(snapshot.compactDescription)
            logger.notice("Redis governance digest audit trail snapshot", metadata: metadata)
        }

        if significantChange || digest.riskBand == "critical" {
            var metadata = entry.metadata
            metadata["\(metadataPrefix)_redis_runtime_governance_audit_event_count"] = .string(String(entries.count))

            if digest.riskBand == "critical" {
                logger.error("Redis governance digest audit trail event", metadata: metadata)
            } else {
                logger.warning("Redis governance digest audit trail event", metadata: metadata)
            }
        }
    }

    func snapshot(domain: RedisLimiterDomain) -> Snapshot {
        let entries = entriesByDomain[domain] ?? []

        var critical = 0
        var high = 0
        var medium = 0
        var low = 0

        for entry in entries {
            switch entry.riskBand {
            case "critical":
                critical += 1
            case "high":
                high += 1
            case "medium":
                medium += 1
            default:
                low += 1
            }
        }

        return Snapshot(
            domain: domain,
            totalEntries: entries.count,
            criticalEntries: critical,
            highEntries: high,
            mediumEntries: medium,
            lowEntries: low,
            lastEntry: entries.last
        )
    }


    func domainRiskTrend(
        domain: RedisLimiterDomain,
        window: Int = 20
    ) -> [Int] {
        let entries = entriesByDomain[domain] ?? []
        let bounded = max(1, min(window, entries.count == 0 ? 1 : entries.count))
        return entries.suffix(bounded).map(\.riskScore)
    }

    func allSnapshots() -> [Snapshot] {
        [snapshot(domain: .auth), snapshot(domain: .global)]
    }

    func logDomainSnapshotIfNeeded(
        domain: RedisLimiterDomain,
        logger: Logger,
        metadataPrefix: String
    ) {
        let snapshot = snapshot(domain: domain)
        guard snapshot.totalEntries > 0 else {
            return
        }

        var metadata = snapshot.metadata
        metadata["\(metadataPrefix)_redis_runtime_governance_audit_snapshot"] = .string(snapshot.compactDescription)

        switch (snapshot.criticalEntries, snapshot.highEntries) {
        case let (critical, _) where critical > 0:
            logger.error("Redis governance audit snapshot", metadata: metadata)
        case let (_, high) where high > 0:
            logger.warning("Redis governance audit snapshot", metadata: metadata)
        default:
            logger.notice("Redis governance audit snapshot", metadata: metadata)
        }
    }


    func averageRiskScore(
        domain: RedisLimiterDomain
    ) -> Double {
        let entries = entriesByDomain[domain] ?? []
        guard entries.isEmpty == false else {
            return 0
        }

        let total = entries.reduce(0) { partial, entry in
            partial + entry.riskScore
        }
        return Double(total) / Double(entries.count)
    }

    func criticalRate(
        domain: RedisLimiterDomain
    ) -> Double {
        let entries = entriesByDomain[domain] ?? []
        guard entries.isEmpty == false else {
            return 0
        }

        let criticalCount = entries.reduce(0) { partial, entry in
            partial + (entry.riskBand == "critical" ? 1 : 0)
        }
        return Double(criticalCount) / Double(entries.count)
    }

    func recentEntries(
        domain: RedisLimiterDomain,
        limit: Int = 20
    ) -> [Entry] {
        let entries = entriesByDomain[domain] ?? []
        let bounded = max(1, min(limit, entries.count == 0 ? 1 : entries.count))
        return Array(entries.suffix(bounded))
    }
}
