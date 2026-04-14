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

    static let shared = RateLimitMiddlewareDiagnosticsCoordinator()

    private var recordsByDomain: [Domain: DomainRecord] = [:]
    private var history: [CrossDomainSnapshot] = []
    private let historyLimit = 64

    func recordAuth(
        score: Int,
        severity: String,
        advisories: [String],
        compactDescription: String,
        logger: Logger
    ) {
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

        let snapshot = CrossDomainSnapshot(
            timestamp: now,
            auth: recordsByDomain[.auth],
            global: recordsByDomain[.global]
        )
        appendHistory(snapshot)
        logCrossDomainSnapshotIfNeeded(snapshot, logger: logger)
    }

    private func appendHistory(_ snapshot: CrossDomainSnapshot) {
        history.append(snapshot)
        if history.count > historyLimit {
            history = Array(history.suffix(historyLimit))
        }
    }

    private func logCrossDomainSnapshotIfNeeded(
        _ snapshot: CrossDomainSnapshot,
        logger: Logger
    ) {
        guard snapshot.auth != nil || snapshot.global != nil else {
            return
        }

        var metadata = snapshot.metadata
        metadata["rate_limit_middleware_diag_cross_domain_auth_description"] = .string(snapshot.auth?.compactDescription ?? "n/a")
        metadata["rate_limit_middleware_diag_cross_domain_global_description"] = .string(snapshot.global?.compactDescription ?? "n/a")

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

    private func crossDomainSeverity(_ snapshot: CrossDomainSnapshot) -> Logger.Level {
        if snapshot.scoreDelta >= 40 {
            return .warning
        }

        if snapshot.combinedAdvisoryCount >= 10 {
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
}

