import Foundation
import Vapor

enum RateLimitMiddlewareDiagnosticsDeliveryTracker {
    enum SignalState: String, CaseIterable, Sendable {
        case unstarted
        case inProgress = "in_progress"
        case finished

        static func parse(_ raw: String?) -> SignalState? {
            guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() else {
                return nil
            }
            switch raw {
            case "unstarted":
                return .unstarted
            case "in_progress", "inprogress", "in-progress":
                return .inProgress
            case "finished", "done", "complete", "completed":
                return .finished
            default:
                return nil
            }
        }

        var completionWeight: Int {
            switch self {
            case .unstarted:
                return 0
            case .inProgress:
                return 50
            case .finished:
                return 100
            }
        }
    }

    enum Deliverable: String, CaseIterable, Sendable {
        case redisRuntimeClient = "redis_runtime_client"
        case scriptEngine = "script_engine"
        case authStoreWiring = "auth_store_wiring"
        case globalStoreWiring = "global_store_wiring"
        case diagnosticsCoordinator = "diagnostics_coordinator"
        case diagnosticsContract = "diagnostics_contract"
        case diagnosticsRunbook = "diagnostics_runbook"
        case governanceTracker = "governance_tracker"
        case healthMonitor = "health_monitor"
        case selfTestRunner = "self_test_runner"

        var defaultState: SignalState {
            switch self {
            case .redisRuntimeClient,
                 .scriptEngine,
                 .authStoreWiring,
                 .globalStoreWiring,
                 .diagnosticsCoordinator,
                 .diagnosticsContract,
                 .diagnosticsRunbook,
                 .governanceTracker,
                 .healthMonitor,
                 .selfTestRunner:
                return .inProgress
            }
        }

        var envKey: String {
            "RATE_LIMIT_D7_\(rawValue.uppercased())_STATE"
        }
    }

    struct Snapshot: Sendable, Equatable {
        let deliverable: String
        let states: [String: String]
        let unstartedCount: Int
        let inProgressCount: Int
        let finishedCount: Int
        let completionPercent: Int
        let generatedAt: String

        var metadata: Logger.Metadata {
            var metadata: Logger.Metadata = [
                "rate_limit_delivery_deliverable": .string(deliverable),
                "rate_limit_delivery_unstarted_count": .string(String(unstartedCount)),
                "rate_limit_delivery_in_progress_count": .string(String(inProgressCount)),
                "rate_limit_delivery_finished_count": .string(String(finishedCount)),
                "rate_limit_delivery_completion_percent": .string(String(completionPercent)),
                "rate_limit_delivery_generated_at": .string(generatedAt)
            ]

            for (key, value) in states.sorted(by: { $0.key < $1.key }) {
                metadata["rate_limit_delivery_state_\(key)"] = .string(value)
            }
            return metadata
        }

        var topLevel: Logger.Level {
            if unstartedCount > 0 {
                return .warning
            }
            if inProgressCount > 0 {
                return .notice
            }
            return .notice
        }
    }

    static func snapshotFromEnvironment() -> Snapshot {
        var states: [Deliverable: SignalState] = [:]

        for deliverable in Deliverable.allCases {
            let parsed = SignalState.parse(Environment.get(deliverable.envKey))
            states[deliverable] = parsed ?? deliverable.defaultState
        }

        return snapshot(from: states)
    }

    static func snapshot(from states: [Deliverable: SignalState]) -> Snapshot {
        var unstarted = 0
        var inProgress = 0
        var finished = 0
        var weightedTotal = 0
        var serialized: [String: String] = [:]

        for deliverable in Deliverable.allCases {
            let state = states[deliverable] ?? deliverable.defaultState
            serialized[deliverable.rawValue] = state.rawValue
            weightedTotal += state.completionWeight
            switch state {
            case .unstarted:
                unstarted += 1
            case .inProgress:
                inProgress += 1
            case .finished:
                finished += 1
            }
        }

        let denominator = Deliverable.allCases.count * 100
        let completion = denominator > 0 ? Int((Double(weightedTotal) / Double(denominator)) * 100.0) : 0

        return Snapshot(
            deliverable: "D7",
            states: serialized,
            unstartedCount: unstarted,
            inProgressCount: inProgress,
            finishedCount: finished,
            completionPercent: completion,
            generatedAt: Date().ISO8601Format()
        )
    }

    static func recommendations(snapshot: Snapshot) -> [String] {
        var recommendations: [String] = []

        if snapshot.unstartedCount > 0 {
            recommendations.append("At least one D7 sub-deliverable is still unstarted. Keep D7 marked in_progress and unblock missing slices first.")
        }

        if snapshot.inProgressCount > 0 {
            recommendations.append("D7 still has in_progress sub-deliverables. Continue hardening and rollout validation before marking finished.")
        }

        if snapshot.finishedCount == Deliverable.allCases.count {
            recommendations.append("All tracked D7 sub-deliverables report finished. Prepare final verification/readiness signoff.")
        }

        if recommendations.isEmpty {
            recommendations.append("D7 delivery tracker produced no recommendation.")
        }

        return recommendations
    }

    static func logSnapshot(
        logger: Logger,
        snapshot: Snapshot,
        includeRecommendations: Bool = true
    ) {
        var metadata = snapshot.metadata

        if includeRecommendations {
            let recs = recommendations(snapshot: snapshot)
            metadata["rate_limit_delivery_recommendation_count"] = .string(String(recs.count))
            for (index, recommendation) in recs.prefix(5).enumerated() {
                metadata["rate_limit_delivery_recommendation_\(index)"] = .string(recommendation)
            }
            if recs.count > 5 {
                metadata["rate_limit_delivery_recommendation_truncated"] = .string("true")
            }
        }

        switch snapshot.topLevel {
        case .warning:
            logger.warning("Rate-limit D7 delivery tracker snapshot", metadata: metadata)
        default:
            logger.notice("Rate-limit D7 delivery tracker snapshot", metadata: metadata)
        }
    }

    static func metadataSnapshot(
        snapshot: Snapshot
    ) -> Logger.Metadata {
        var metadata = snapshot.metadata
        let recs = recommendations(snapshot: snapshot)
        metadata["rate_limit_delivery_recommendation_count"] = .string(String(recs.count))
        return metadata
    }

    static func startupReport(logger: Logger) {
        let snapshot = snapshotFromEnvironment()
        logSnapshot(logger: logger, snapshot: snapshot, includeRecommendations: true)
    }

    static func completionSummaryString(snapshot: Snapshot) -> String {
        "D7 completion \(snapshot.completionPercent)% (unstarted=\(snapshot.unstartedCount), in_progress=\(snapshot.inProgressCount), finished=\(snapshot.finishedCount))"
    }

    static func unresolvedDeliverables(snapshot: Snapshot) -> [String] {
        Deliverable.allCases.compactMap { deliverable in
            guard let raw = snapshot.states[deliverable.rawValue],
                  let state = SignalState.parse(raw),
                  state != .finished
            else {
                return nil
            }
            return deliverable.rawValue
        }
    }

    static func unresolvedMetadata(snapshot: Snapshot) -> Logger.Metadata {
        let unresolved = unresolvedDeliverables(snapshot: snapshot)
        var metadata: Logger.Metadata = [
            "rate_limit_delivery_unresolved_count": .string(String(unresolved.count))
        ]
        for (index, item) in unresolved.prefix(8).enumerated() {
            metadata["rate_limit_delivery_unresolved_\(index)"] = .string(item)
        }
        if unresolved.count > 8 {
            metadata["rate_limit_delivery_unresolved_truncated"] = .string("true")
        }
        return metadata
    }

    static func logUnresolvedSummary(
        logger: Logger,
        snapshot: Snapshot
    ) {
        var metadata = unresolvedMetadata(snapshot: snapshot)
        metadata["rate_limit_delivery_completion"] = .string(completionSummaryString(snapshot: snapshot))

        if unresolvedDeliverables(snapshot: snapshot).isEmpty {
            logger.notice("Rate-limit D7 delivery tracker reports all tracked slices finished", metadata: metadata)
        } else {
            logger.notice("Rate-limit D7 delivery tracker unresolved slices", metadata: metadata)
        }
    }
}
