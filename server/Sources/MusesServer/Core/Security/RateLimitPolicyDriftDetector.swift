import Foundation

/// Compares rollout-snapshot metadata and resolver diagnostics metadata to
/// surface potential startup drift in a deterministic, parser-friendly format.
enum RateLimitPolicyDriftDetector {
    struct DriftReport: Sendable, Equatable {
        let namespace: String
        let hasDrift: Bool
        let mismatches: [String: String]

        func metadata() -> [String: String] {
            var output: [String: String] = [
                "\(namespace)_rate_limit_policy_drift_detected": hasDrift ? "true" : "false",
                "\(namespace)_rate_limit_policy_drift_mismatch_count": String(mismatches.count)
            ]

            for (key, value) in mismatches {
                output["\(namespace)_rate_limit_policy_drift_\(key)"] = value
            }

            return output
        }
    }

    static func detectAuthDrift(
        resolverMetadata: [String: String],
        snapshotMetadata: [String: String]
    ) -> DriftReport {
        detectDrift(
            namespace: "auth",
            resolverMetadata: resolverMetadata,
            snapshotMetadata: snapshotMetadata
        )
    }

    static func detectGlobalDrift(
        resolverMetadata: [String: String],
        snapshotMetadata: [String: String]
    ) -> DriftReport {
        detectDrift(
            namespace: "global",
            resolverMetadata: resolverMetadata,
            snapshotMetadata: snapshotMetadata
        )
    }

    private static func detectDrift(
        namespace: String,
        resolverMetadata: [String: String],
        snapshotMetadata: [String: String]
    ) -> DriftReport {
        var mismatches: [String: String] = [:]

        compareInt(
            namespace: namespace,
            mismatchKey: "raw_vs_rule_count",
            resolverKey: "\(namespace)_rate_limit_policy_raw_count",
            snapshotKey: "\(namespace)_rate_limit_policy_rule_count",
            resolverMetadata: resolverMetadata,
            snapshotMetadata: snapshotMetadata,
            mismatches: &mismatches
        )

        compareInt(
            namespace: namespace,
            mismatchKey: "accepted_vs_exact_plus_prefix",
            resolverKey: "\(namespace)_rate_limit_policy_accepted_count",
            snapshotDerivedValue: derivedExactPlusPrefix(namespace: namespace, metadata: snapshotMetadata),
            resolverMetadata: resolverMetadata,
            snapshotMetadata: snapshotMetadata,
            mismatches: &mismatches
        )

        compareInt(
            namespace: namespace,
            mismatchKey: "invalid_count",
            resolverKey: "\(namespace)_rate_limit_policy_ignored_count",
            snapshotKey: "\(namespace)_rate_limit_policy_invalid_rule_count",
            resolverMetadata: resolverMetadata,
            snapshotMetadata: snapshotMetadata,
            mismatches: &mismatches
        )

        compareInt(
            namespace: namespace,
            mismatchKey: "method_qualified_count",
            resolverKey: "\(namespace)_rate_limit_policy_method_qualified_count",
            snapshotKey: "\(namespace)_rate_limit_policy_method_qualified_rule_count",
            resolverMetadata: resolverMetadata,
            snapshotMetadata: snapshotMetadata,
            mismatches: &mismatches
        )

        compareInt(
            namespace: namespace,
            mismatchKey: "prefix_count",
            resolverKey: "\(namespace)_rate_limit_policy_prefix_count",
            snapshotKey: "\(namespace)_rate_limit_policy_prefix_rule_count",
            resolverMetadata: resolverMetadata,
            snapshotMetadata: snapshotMetadata,
            mismatches: &mismatches
        )

        compareInt(
            namespace: namespace,
            mismatchKey: "exact_count",
            resolverKey: "\(namespace)_rate_limit_policy_exact_count",
            snapshotKey: "\(namespace)_rate_limit_policy_exact_rule_count",
            resolverMetadata: resolverMetadata,
            snapshotMetadata: snapshotMetadata,
            mismatches: &mismatches
        )

        return DriftReport(
            namespace: namespace,
            hasDrift: mismatches.isEmpty == false,
            mismatches: mismatches
        )
    }

    private static func compareInt(
        namespace: String,
        mismatchKey: String,
        resolverKey: String,
        snapshotKey: String,
        resolverMetadata: [String: String],
        snapshotMetadata: [String: String],
        mismatches: inout [String: String]
    ) {
        guard
            let resolverValue = intValue(for: resolverKey, metadata: resolverMetadata),
            let snapshotValue = intValue(for: snapshotKey, metadata: snapshotMetadata)
        else {
            return
        }

        guard resolverValue != snapshotValue else {
            return
        }

        mismatches[mismatchKey] = "\(resolverValue)|\(snapshotValue)"
        _ = namespace
    }

    private static func compareInt(
        namespace: String,
        mismatchKey: String,
        resolverKey: String,
        snapshotDerivedValue: Int?,
        resolverMetadata: [String: String],
        snapshotMetadata: [String: String],
        mismatches: inout [String: String]
    ) {
        guard
            let resolverValue = intValue(for: resolverKey, metadata: resolverMetadata),
            let snapshotDerivedValue
        else {
            return
        }

        guard resolverValue != snapshotDerivedValue else {
            return
        }

        mismatches[mismatchKey] = "\(resolverValue)|\(snapshotDerivedValue)"
        _ = namespace
        _ = snapshotMetadata
    }

    private static func derivedExactPlusPrefix(
        namespace: String,
        metadata: [String: String]
    ) -> Int? {
        guard
            let exact = intValue(for: "\(namespace)_rate_limit_policy_exact_rule_count", metadata: metadata),
            let prefix = intValue(for: "\(namespace)_rate_limit_policy_prefix_rule_count", metadata: metadata)
        else {
            return nil
        }

        return exact + prefix
    }

    private static func intValue(
        for key: String,
        metadata: [String: String]
    ) -> Int? {
        guard let raw = metadata[key] else {
            return nil
        }
        return Int(raw)
    }
}
