import Foundation
import Vapor

actor RateLimitMiddlewareDiagnosticsCoordinator {
    enum Domain: String, Sendable, CaseIterable {
        case auth
        case global
    }

    struct DomainRecord: Sendable, Equatable {
        let domain: Domain
        let timestamp: Date
        let score: Int
        let severity: String
        let advisoryCount: Int
        let advisories: [String]
        let compactDescription: String
    }

    struct CrossDomainSnapshot: Sendable, Equatable {
        let timestamp: Date
        let auth: DomainRecord?
        let global: DomainRecord?

        var scoreDelta: Int {
            guard let auth, let global else { return 0 }
            return abs(auth.score - global.score)
        }

        var combinedAdvisoryCount: Int {
            (auth?.advisoryCount ?? 0) + (global?.advisoryCount ?? 0)
        }

        var metadata: Logger.Metadata {
            var metadata: Logger.Metadata = [
                "rate_limit_middleware_diag_cross_domain_timestamp": .string(timestamp.ISO8601Format()),
                "rate_limit_middleware_diag_cross_domain_score_delta": .string(String(scoreDelta)),
                "rate_limit_middleware_diag_cross_domain_combined_advisory_count": .string(String(combinedAdvisoryCount))
            ]
            metadata["rate_limit_middleware_diag_auth_score"] = .string(String(auth?.score ?? 0))
            metadata["rate_limit_middleware_diag_auth_severity"] = .string(auth?.severity ?? "unknown")
            metadata["rate_limit_middleware_diag_auth_advisory_count"] = .string(String(auth?.advisoryCount ?? 0))
            metadata["rate_limit_middleware_diag_global_score"] = .string(String(global?.score ?? 0))
            metadata["rate_limit_middleware_diag_global_severity"] = .string(global?.severity ?? "unknown")
            metadata["rate_limit_middleware_diag_global_advisory_count"] = .string(String(global?.advisoryCount ?? 0))
            return metadata
        }
    }

    struct Policy: Sendable, Equatable {
        let historyLimit: Int
        let scoreDeltaWarnThreshold: Int
        let combinedAdvisoryWarnThreshold: Int
        let logIntervalSeconds: TimeInterval
        let staleDomainSeconds: TimeInterval
        let summaryLogEveryRecords: Int

        static let `default` = Policy(
            historyLimit: 64,
            scoreDeltaWarnThreshold: 40,
            combinedAdvisoryWarnThreshold: 10,
            logIntervalSeconds: 30,
            staleDomainSeconds: 180,
            summaryLogEveryRecords: 5
        )

        var normalized: Policy {
            Policy(
                historyLimit: max(16, min(512, historyLimit)),
                scoreDeltaWarnThreshold: max(10, min(100, scoreDeltaWarnThreshold)),
                combinedAdvisoryWarnThreshold: max(2, min(100, combinedAdvisoryWarnThreshold)),
                logIntervalSeconds: max(0, min(300, logIntervalSeconds)),
                staleDomainSeconds: max(30, min(3_600, staleDomainSeconds)),
                summaryLogEveryRecords: max(1, min(100, summaryLogEveryRecords))
            )
        }

        static func fromEnvironment(
            historyLimit: String? = Environment.get("RATE_LIMIT_MIDDLEWARE_DIAGNOSTICS_HISTORY_LIMIT"),
            scoreDeltaWarnThreshold: String? = Environment.get("RATE_LIMIT_MIDDLEWARE_DIAGNOSTICS_SCORE_DELTA_WARN_THRESHOLD"),
            combinedAdvisoryWarnThreshold: String? = Environment.get("RATE_LIMIT_MIDDLEWARE_DIAGNOSTICS_COMBINED_ADVISORY_WARN_THRESHOLD"),
            logIntervalSeconds: String? = Environment.get("RATE_LIMIT_MIDDLEWARE_DIAGNOSTICS_LOG_INTERVAL_SECONDS"),
            staleDomainSeconds: String? = Environment.get("RATE_LIMIT_MIDDLEWARE_DIAGNOSTICS_STALE_DOMAIN_SECONDS"),
            summaryLogEveryRecords: String? = Environment.get("RATE_LIMIT_MIDDLEWARE_DIAGNOSTICS_SUMMARY_LOG_EVERY_RECORDS")
        ) -> Policy {
            Policy(
                historyLimit: normalizedInt(historyLimit, fallback: Policy.default.historyLimit),
                scoreDeltaWarnThreshold: normalizedInt(scoreDeltaWarnThreshold, fallback: Policy.default.scoreDeltaWarnThreshold),
                combinedAdvisoryWarnThreshold: normalizedInt(combinedAdvisoryWarnThreshold, fallback: Policy.default.combinedAdvisoryWarnThreshold),
                logIntervalSeconds: normalizedTime(logIntervalSeconds, fallback: Policy.default.logIntervalSeconds),
                staleDomainSeconds: normalizedTime(staleDomainSeconds, fallback: Policy.default.staleDomainSeconds),
                summaryLogEveryRecords: normalizedInt(summaryLogEveryRecords, fallback: Policy.default.summaryLogEveryRecords)
            ).normalized
        }

        private static func normalizedInt(_ raw: String?, fallback: Int) -> Int {
            guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
                  let parsed = Int(raw),
                  parsed > 0
            else {
                return fallback
            }
            return parsed
        }

        private static func normalizedTime(_ raw: String?, fallback: TimeInterval) -> TimeInterval {
            guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
                  let parsed = TimeInterval(raw),
                  parsed >= 0
            else {
                return fallback
            }
            return parsed
        }
    }

    static let shared = RateLimitMiddlewareDiagnosticsCoordinator()

    private var recordsByDomain: [Domain: DomainRecord] = [:]
    private var history: [CrossDomainSnapshot] = []
    private var policy: Policy = .default
    private var isConfigured = false
    private var lastCrossDomainLogAt: Date?
    private var recordCount = 0

    func configureIfNeeded(logger: Logger) {
        guard isConfigured == false else {
            return
        }
        isConfigured = true
        let resolved = Policy.fromEnvironment()
        applyPolicy(resolved, logger: logger, reason: "initial_load")
    }

    func configure(
        policy: Policy,
        logger: Logger
    ) {
        applyPolicy(policy.normalized, logger: logger, reason: "explicit_update")
    }

    func recordAuth(
        score: Int,
        severity: String,
        advisories: [String],
        compactDescription: String,
        logger: Logger
    ) {
        configureIfNeeded(logger: logger)
        record(
            domain: .auth,
            score: score,
            severity: severity,
            advisories: advisories,
            compactDescription: compactDescription,
            logger: logger
        )
    }

    func recordGlobal(
        score: Int,
        severity: String,
        advisories: [String],
        compactDescription: String,
        logger: Logger
    ) {
        configureIfNeeded(logger: logger)
        record(
            domain: .global,
            score: score,
            severity: severity,
            advisories: advisories,
            compactDescription: compactDescription,
            logger: logger
        )
    }

    func latestRecord(domain: Domain) -> DomainRecord? {
        recordsByDomain[domain]
    }

    func latestCrossDomainSnapshot() -> CrossDomainSnapshot? {
        history.last
    }

    func recentCrossDomainSnapshots(limit: Int = 20) -> [CrossDomainSnapshot] {
        guard history.isEmpty == false else {
            return []
        }
        let bounded = max(1, min(limit, history.count))
        return Array(history.suffix(bounded))
    }

    func crossDomainSummary() -> [String: String] {
        let latest = history.last
        return [
            "rate_limit_middleware_diag_summary_auth_score": String(recordsByDomain[.auth]?.score ?? 0),
            "rate_limit_middleware_diag_summary_global_score": String(recordsByDomain[.global]?.score ?? 0),
            "rate_limit_middleware_diag_summary_score_delta": String(latest?.scoreDelta ?? 0),
            "rate_limit_middleware_diag_summary_combined_advisories": String(latest?.combinedAdvisoryCount ?? 0),
            "rate_limit_middleware_diag_summary_history_count": String(history.count)
        ]
    }

    private func record(
        domain: Domain,
        score: Int,
        severity: String,
        advisories: [String],
        compactDescription: String,
        logger: Logger
    ) {
        let now = Date()
        let record = DomainRecord(
            domain: domain,
            timestamp: now,
            score: score,
            severity: severity,
            advisoryCount: advisories.count,
            advisories: advisories,
            compactDescription: compactDescription
        )
        recordsByDomain[domain] = record
        recordCount += 1

        let snapshot = CrossDomainSnapshot(
            timestamp: now,
            auth: recordsByDomain[.auth],
            global: recordsByDomain[.global]
        )
        appendHistory(snapshot)
        logCrossDomainSnapshotIfNeeded(snapshot, logger: logger)
        logCoordinatorSummaryIfNeeded(snapshot: snapshot, logger: logger)
    }

    private func appendHistory(_ snapshot: CrossDomainSnapshot) {
        history.append(snapshot)
        if history.count > policy.historyLimit {
            history = Array(history.suffix(policy.historyLimit))
        }
    }

    private func logCrossDomainSnapshotIfNeeded(
        _ snapshot: CrossDomainSnapshot,
        logger: Logger
    ) {
        guard snapshot.auth != nil || snapshot.global != nil else {
            return
        }
        guard shouldEmitCrossDomainLog(now: snapshot.timestamp) else {
            return
        }
        lastCrossDomainLogAt = snapshot.timestamp

        var metadata = snapshot.metadata
        metadata["rate_limit_middleware_diag_cross_domain_auth_description"] = .string(snapshot.auth?.compactDescription ?? "n/a")
        metadata["rate_limit_middleware_diag_cross_domain_global_description"] = .string(snapshot.global?.compactDescription ?? "n/a")
        metadata["rate_limit_middleware_diag_policy_history_limit"] = .string(String(policy.historyLimit))
        metadata["rate_limit_middleware_diag_policy_score_delta_warn_threshold"] = .string(String(policy.scoreDeltaWarnThreshold))
        metadata["rate_limit_middleware_diag_policy_combined_advisory_warn_threshold"] = .string(String(policy.combinedAdvisoryWarnThreshold))
        metadata["rate_limit_middleware_diag_policy_log_interval_seconds"] = .string(String(Int(policy.logIntervalSeconds)))
        metadata["rate_limit_middleware_diag_policy_stale_domain_seconds"] = .string(String(Int(policy.staleDomainSeconds)))
        metadata["rate_limit_middleware_diag_policy_summary_log_every_records"] = .string(String(policy.summaryLogEveryRecords))
        metadata["rate_limit_middleware_diag_stale_domains"] = .string(staleDomainLabels(now: snapshot.timestamp).joined(separator: ","))

        let level = crossDomainSeverity(snapshot)
        switch level {
        case .error:
            logger.error("Rate-limit middleware cross-domain diagnostics", metadata: metadata)
        case .warning:
            logger.warning("Rate-limit middleware cross-domain diagnostics", metadata: metadata)
        default:
            logger.notice("Rate-limit middleware cross-domain diagnostics", metadata: metadata)
        }
    }

    private func shouldEmitCrossDomainLog(now: Date) -> Bool {
        guard policy.logIntervalSeconds > 0 else {
            return true
        }
        guard let lastCrossDomainLogAt else {
            return true
        }
        return now.timeIntervalSince(lastCrossDomainLogAt) >= policy.logIntervalSeconds
    }

    private func crossDomainSeverity(_ snapshot: CrossDomainSnapshot) -> Logger.Level {
        if staleDomainLabels(now: snapshot.timestamp).isEmpty == false {
            return .warning
        }

        if snapshot.scoreDelta >= policy.scoreDeltaWarnThreshold {
            return .warning
        }

        if snapshot.combinedAdvisoryCount >= policy.combinedAdvisoryWarnThreshold {
            return .warning
        }

        let hasErrorSeverity = [snapshot.auth?.severity, snapshot.global?.severity]
            .compactMap { $0 }
            .contains("error")
        if hasErrorSeverity {
            return .error
        }

        let hasWarningSeverity = [snapshot.auth?.severity, snapshot.global?.severity]
            .compactMap { $0 }
            .contains("warning")
        if hasWarningSeverity {
            return .warning
        }

        return .notice
    }

    private func applyPolicy(
        _ policy: Policy,
        logger: Logger,
        reason: String
    ) {
        self.policy = policy
        if history.count > policy.historyLimit {
            history = Array(history.suffix(policy.historyLimit))
        }

        logger.notice(
            "Rate-limit middleware diagnostics coordinator policy configured",
            metadata: [
                "rate_limit_middleware_diag_policy_reason": .string(reason),
                "rate_limit_middleware_diag_policy_history_limit": .string(String(policy.historyLimit)),
                "rate_limit_middleware_diag_policy_score_delta_warn_threshold": .string(String(policy.scoreDeltaWarnThreshold)),
                "rate_limit_middleware_diag_policy_combined_advisory_warn_threshold": .string(String(policy.combinedAdvisoryWarnThreshold)),
                "rate_limit_middleware_diag_policy_log_interval_seconds": .string(String(Int(policy.logIntervalSeconds))),
                "rate_limit_middleware_diag_policy_stale_domain_seconds": .string(String(Int(policy.staleDomainSeconds))),
                "rate_limit_middleware_diag_policy_summary_log_every_records": .string(String(policy.summaryLogEveryRecords))
            ]
        )
    }

    private func staleDomainLabels(now: Date) -> [String] {
        Domain.allCases.compactMap { domain in
            guard let record = recordsByDomain[domain] else {
                return domain.rawValue
            }
            let age = now.timeIntervalSince(record.timestamp)
            return age >= policy.staleDomainSeconds ? domain.rawValue : nil
        }
    }

    private func logCoordinatorSummaryIfNeeded(
        snapshot: CrossDomainSnapshot,
        logger: Logger
    ) {
        guard recordCount % policy.summaryLogEveryRecords == 0 else {
            return
        }

        var metadata = snapshot.metadata
        let summary = crossDomainSummary()
        for (key, value) in summary {
            metadata[key] = .string(value)
        }
        metadata["rate_limit_middleware_diag_summary_record_count"] = .string(String(recordCount))
        metadata["rate_limit_middleware_diag_summary_stale_domains"] = .string(staleDomainLabels(now: snapshot.timestamp).joined(separator: ","))

        logger.notice(
            "Rate-limit middleware diagnostics coordinator summary",
            metadata: metadata
        )
    }
}
