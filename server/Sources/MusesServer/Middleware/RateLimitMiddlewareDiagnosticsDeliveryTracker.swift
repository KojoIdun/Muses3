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
            .inProgress
        }

        var envKey: String {
            "RATE_LIMIT_D7_\(rawValue.uppercased())_STATE"
        }
    }

    enum RolloutStage: String, CaseIterable, Sendable {
        case discovery
        case canary
        case regional
        case broad
        case completed

        static func parse(_ raw: String?) -> RolloutStage? {
            guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() else {
                return nil
            }
            switch raw {
            case "discovery": return .discovery
            case "canary": return .canary
            case "regional": return .regional
            case "broad": return .broad
            case "completed", "complete", "done": return .completed
            default: return nil
            }
        }

        var rank: Int {
            switch self {
            case .discovery: return 0
            case .canary: return 1
            case .regional: return 2
            case .broad: return 3
            case .completed: return 4
            }
        }

        var next: RolloutStage {
            switch self {
            case .discovery: return .canary
            case .canary: return .regional
            case .regional: return .broad
            case .broad: return .completed
            case .completed: return .completed
            }
        }
    }

    struct RolloutPolicy: Sendable, Equatable {
        let stage: RolloutStage
        let minCompletionForCanary: Int
        let minCompletionForRegional: Int
        let minCompletionForBroad: Int
        let minCompletionForCompleted: Int
        let maxAllowedUnresolvedForRegional: Int
        let maxAllowedUnresolvedForBroad: Int
        let maxCombinedAdvisoriesForProgression: Int
        let maxScoreDeltaForProgression: Int

        static let `default` = RolloutPolicy(
            stage: .discovery,
            minCompletionForCanary: 40,
            minCompletionForRegional: 60,
            minCompletionForBroad: 80,
            minCompletionForCompleted: 95,
            maxAllowedUnresolvedForRegional: 6,
            maxAllowedUnresolvedForBroad: 3,
            maxCombinedAdvisoriesForProgression: 10,
            maxScoreDeltaForProgression: 40
        )

        var normalized: RolloutPolicy {
            RolloutPolicy(
                stage: stage,
                minCompletionForCanary: clamp(minCompletionForCanary, 0, 100),
                minCompletionForRegional: clamp(max(minCompletionForRegional, minCompletionForCanary), 0, 100),
                minCompletionForBroad: clamp(max(minCompletionForBroad, minCompletionForRegional), 0, 100),
                minCompletionForCompleted: clamp(max(minCompletionForCompleted, minCompletionForBroad), 0, 100),
                maxAllowedUnresolvedForRegional: clamp(maxAllowedUnresolvedForRegional, 0, Deliverable.allCases.count),
                maxAllowedUnresolvedForBroad: clamp(maxAllowedUnresolvedForBroad, 0, Deliverable.allCases.count),
                maxCombinedAdvisoriesForProgression: max(0, maxCombinedAdvisoriesForProgression),
                maxScoreDeltaForProgression: max(0, maxScoreDeltaForProgression)
            )
        }

        static func fromEnvironment(
            stage: String? = Environment.get("RATE_LIMIT_D7_ROLLOUT_STAGE"),
            minCompletionForCanary: String? = Environment.get("RATE_LIMIT_D7_MIN_COMPLETION_CANARY"),
            minCompletionForRegional: String? = Environment.get("RATE_LIMIT_D7_MIN_COMPLETION_REGIONAL"),
            minCompletionForBroad: String? = Environment.get("RATE_LIMIT_D7_MIN_COMPLETION_BROAD"),
            minCompletionForCompleted: String? = Environment.get("RATE_LIMIT_D7_MIN_COMPLETION_COMPLETED"),
            maxAllowedUnresolvedForRegional: String? = Environment.get("RATE_LIMIT_D7_MAX_UNRESOLVED_REGIONAL"),
            maxAllowedUnresolvedForBroad: String? = Environment.get("RATE_LIMIT_D7_MAX_UNRESOLVED_BROAD"),
            maxCombinedAdvisoriesForProgression: String? = Environment.get("RATE_LIMIT_D7_MAX_COMBINED_ADVISORIES"),
            maxScoreDeltaForProgression: String? = Environment.get("RATE_LIMIT_D7_MAX_SCORE_DELTA")
        ) -> RolloutPolicy {
            RolloutPolicy(
                stage: RolloutStage.parse(stage) ?? .default.stage,
                minCompletionForCanary: parseInt(minCompletionForCanary, fallback: .default.minCompletionForCanary),
                minCompletionForRegional: parseInt(minCompletionForRegional, fallback: .default.minCompletionForRegional),
                minCompletionForBroad: parseInt(minCompletionForBroad, fallback: .default.minCompletionForBroad),
                minCompletionForCompleted: parseInt(minCompletionForCompleted, fallback: .default.minCompletionForCompleted),
                maxAllowedUnresolvedForRegional: parseInt(maxAllowedUnresolvedForRegional, fallback: .default.maxAllowedUnresolvedForRegional),
                maxAllowedUnresolvedForBroad: parseInt(maxAllowedUnresolvedForBroad, fallback: .default.maxAllowedUnresolvedForBroad),
                maxCombinedAdvisoriesForProgression: parseInt(maxCombinedAdvisoriesForProgression, fallback: .default.maxCombinedAdvisoriesForProgression),
                maxScoreDeltaForProgression: parseInt(maxScoreDeltaForProgression, fallback: .default.maxScoreDeltaForProgression)
            ).normalized
        }

        private static func parseInt(_ raw: String?, fallback: Int) -> Int {
            guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
                  let value = Int(raw)
            else {
                return fallback
            }
            return value
        }

        private func clamp(_ value: Int, _ minValue: Int, _ maxValue: Int) -> Int {
            max(minValue, min(maxValue, value))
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
            if unstartedCount > 0 { return .warning }
            return .notice
        }
    }

    struct RolloutAssessment: Sendable, Equatable {
        let currentStage: RolloutStage
        let suggestedStage: RolloutStage
        let canProgress: Bool
        let reasons: [String]
        let completionPercent: Int
        let unresolvedCount: Int
        let scoreDelta: Int
        let combinedAdvisories: Int

        var metadata: Logger.Metadata {
            var metadata: Logger.Metadata = [
                "rate_limit_delivery_rollout_current_stage": .string(currentStage.rawValue),
                "rate_limit_delivery_rollout_suggested_stage": .string(suggestedStage.rawValue),
                "rate_limit_delivery_rollout_can_progress": .string(canProgress ? "true" : "false"),
                "rate_limit_delivery_rollout_completion_percent": .string(String(completionPercent)),
                "rate_limit_delivery_rollout_unresolved_count": .string(String(unresolvedCount)),
                "rate_limit_delivery_rollout_score_delta": .string(String(scoreDelta)),
                "rate_limit_delivery_rollout_combined_advisories": .string(String(combinedAdvisories)),
                "rate_limit_delivery_rollout_reason_count": .string(String(reasons.count))
            ]
            for (index, reason) in reasons.prefix(6).enumerated() {
                metadata["rate_limit_delivery_rollout_reason_\(index)"] = .string(reason)
            }
            if reasons.count > 6 {
                metadata["rate_limit_delivery_rollout_reason_truncated"] = .string("true")
            }
            return metadata
        }

        var level: Logger.Level {
            canProgress ? .notice : .warning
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
            case .unstarted: unstarted += 1
            case .inProgress: inProgress += 1
            case .finished: finished += 1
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

    static func assessRolloutProgress(
        snapshot: Snapshot,
        crossDomainSummary: [String: String],
        policy: RolloutPolicy
    ) -> RolloutAssessment {
        let unresolvedCount = unresolvedDeliverables(snapshot: snapshot).count
        let scoreDelta = int(crossDomainSummary, key: "rate_limit_middleware_diag_summary_score_delta")
        let combinedAdvisories = int(crossDomainSummary, key: "rate_limit_middleware_diag_summary_combined_advisories")

        var reasons: [String] = []
        var canProgress = true
        let nextStage = policy.stage.next

        switch nextStage {
        case .canary:
            if snapshot.completionPercent < policy.minCompletionForCanary {
                canProgress = false
                reasons.append("Completion below canary threshold (\(snapshot.completionPercent)% < \(policy.minCompletionForCanary)%).")
            }
        case .regional:
            if snapshot.completionPercent < policy.minCompletionForRegional {
                canProgress = false
                reasons.append("Completion below regional threshold (\(snapshot.completionPercent)% < \(policy.minCompletionForRegional)%).")
            }
            if unresolvedCount > policy.maxAllowedUnresolvedForRegional {
                canProgress = false
                reasons.append("Too many unresolved slices for regional rollout (\(unresolvedCount) > \(policy.maxAllowedUnresolvedForRegional)).")
            }
        case .broad:
            if snapshot.completionPercent < policy.minCompletionForBroad {
                canProgress = false
                reasons.append("Completion below broad threshold (\(snapshot.completionPercent)% < \(policy.minCompletionForBroad)%).")
            }
            if unresolvedCount > policy.maxAllowedUnresolvedForBroad {
                canProgress = false
                reasons.append("Too many unresolved slices for broad rollout (\(unresolvedCount) > \(policy.maxAllowedUnresolvedForBroad)).")
            }
        case .completed:
            if snapshot.completionPercent < policy.minCompletionForCompleted {
                canProgress = false
                reasons.append("Completion below completed threshold (\(snapshot.completionPercent)% < \(policy.minCompletionForCompleted)%).")
            }
            if unresolvedCount > 0 {
                canProgress = false
                reasons.append("Cannot mark completed with unresolved slices (\(unresolvedCount) remaining).")
            }
        case .discovery:
            break
        }

        if scoreDelta > policy.maxScoreDeltaForProgression {
            canProgress = false
            reasons.append("Cross-domain score delta is above policy threshold (\(scoreDelta) > \(policy.maxScoreDeltaForProgression)).")
        }

        if combinedAdvisories > policy.maxCombinedAdvisoriesForProgression {
            canProgress = false
            reasons.append("Combined advisories above progression threshold (\(combinedAdvisories) > \(policy.maxCombinedAdvisoriesForProgression)).")
        }

        if reasons.isEmpty {
            reasons.append("Rollout progression criteria satisfied for next stage \(nextStage.rawValue).")
        }

        return RolloutAssessment(
            currentStage: policy.stage,
            suggestedStage: canProgress ? nextStage : policy.stage,
            canProgress: canProgress,
            reasons: reasons,
            completionPercent: snapshot.completionPercent,
            unresolvedCount: unresolvedCount,
            scoreDelta: scoreDelta,
            combinedAdvisories: combinedAdvisories
        )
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

    static func logRolloutAssessment(
        logger: Logger,
        snapshot: Snapshot,
        crossDomainSummary: [String: String]
    ) {
        let policy = RolloutPolicy.fromEnvironment()
        let assessment = assessRolloutProgress(snapshot: snapshot, crossDomainSummary: crossDomainSummary, policy: policy)

        var metadata = assessment.metadata
        metadata["rate_limit_delivery_rollout_policy_stage"] = .string(policy.stage.rawValue)
        metadata["rate_limit_delivery_rollout_policy_max_score_delta"] = .string(String(policy.maxScoreDeltaForProgression))
        metadata["rate_limit_delivery_rollout_policy_max_combined_advisories"] = .string(String(policy.maxCombinedAdvisoriesForProgression))
        metadata["rate_limit_delivery_rollout_policy_min_completion_canary"] = .string(String(policy.minCompletionForCanary))
        metadata["rate_limit_delivery_rollout_policy_min_completion_regional"] = .string(String(policy.minCompletionForRegional))
        metadata["rate_limit_delivery_rollout_policy_min_completion_broad"] = .string(String(policy.minCompletionForBroad))
        metadata["rate_limit_delivery_rollout_policy_min_completion_completed"] = .string(String(policy.minCompletionForCompleted))

        switch assessment.level {
        case .warning:
            logger.warning("Rate-limit D7 rollout progression assessment", metadata: metadata)
        default:
            logger.notice("Rate-limit D7 rollout progression assessment", metadata: metadata)
        }
    }

    static func metadataSnapshot(snapshot: Snapshot) -> Logger.Metadata {
        var metadata = snapshot.metadata
        let recs = recommendations(snapshot: snapshot)
        metadata["rate_limit_delivery_recommendation_count"] = .string(String(recs.count))
        return metadata
    }

    static func startupReport(logger: Logger, crossDomainSummary: [String: String] = [:]) {
        let snapshot = snapshotFromEnvironment()
        logSnapshot(logger: logger, snapshot: snapshot, includeRecommendations: true)
        if crossDomainSummary.isEmpty == false {
            logRolloutAssessment(logger: logger, snapshot: snapshot, crossDomainSummary: crossDomainSummary)
        }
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

    private static func int(_ dictionary: [String: String], key: String) -> Int {
        guard let raw = dictionary[key], let value = Int(raw) else {
            return 0
        }
        return value
    }
}
