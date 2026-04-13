import Foundation

/// Canonicalizes auth/global policy metadata into shared key-space used by
/// startup diagnostics dashboards.
enum RateLimitPolicyMetadataCanonicalizer {
    struct CanonicalizationResult: Sendable, Equatable {
        let namespace: String
        let canonical: [String: String]
        let passthrough: [String: String]
        let droppedKeys: [String]

        var metadataCount: Int {
            canonical.count + passthrough.count
        }
    }

    static func canonicalizeAuth(_ input: [String: String]) -> [String: String] {
        canonicalize(input, namespace: "auth")
    }

    static func canonicalizeGlobal(_ input: [String: String]) -> [String: String] {
        canonicalize(input, namespace: "global")
    }

    static func canonicalizeAuthResult(_ input: [String: String]) -> CanonicalizationResult {
        canonicalizeWithResult(input, namespace: "auth")
    }

    static func canonicalizeGlobalResult(_ input: [String: String]) -> CanonicalizationResult {
        canonicalizeWithResult(input, namespace: "global")
    }

    private static func canonicalize(
        _ input: [String: String],
        namespace: String
    ) -> [String: String] {
        let result = canonicalizeWithResult(input, namespace: namespace)
        return result.canonical.merging(result.passthrough) { _, newValue in newValue }
    }

    private static func canonicalizeWithResult(
        _ input: [String: String],
        namespace: String
    ) -> CanonicalizationResult {
        var canonical: [String: String] = [:]
        var passthrough: [String: String] = [:]
        var dropped: [String] = []

        for (key, value) in input {
            if let canonicalKey = mappedKey(for: key, namespace: namespace) {
                canonical[canonicalKey] = value
                continue
            }

            if let methodSuffix = methodSuffix(for: key, namespace: namespace) {
                canonical["rate_limit_policy_method_distribution_\(methodSuffix)"] = value
                continue
            }

            if key.hasPrefix("\(namespace)_rate_limit_") {
                passthrough[key] = value
                continue
            }

            dropped.append(key)
        }

        canonical["rate_limit_policy_namespace"] = namespace
        canonical["rate_limit_policy_metadata_total_count"] = String(canonical.count + passthrough.count)
        canonical["rate_limit_policy_metadata_dropped_count"] = String(dropped.count)

        return CanonicalizationResult(
            namespace: namespace,
            canonical: canonical,
            passthrough: passthrough,
            droppedKeys: dropped.sorted()
        )
    }

    static func diagnosticsSummary(
        _ result: CanonicalizationResult
    ) -> [String: String] {
        [
            "rate_limit_policy_namespace": result.namespace,
            "rate_limit_policy_metadata_canonical_count": String(result.canonical.count),
            "rate_limit_policy_metadata_passthrough_count": String(result.passthrough.count),
            "rate_limit_policy_metadata_dropped_count": String(result.droppedKeys.count),
            "rate_limit_policy_metadata_total_count": String(result.metadataCount)
        ]
    }

    private static func mappedKey(for rawKey: String, namespace: String) -> String? {
        let mappings: [String: String] = [
            "\(namespace)_rate_limit_policy_rule_count": "rate_limit_policy_rule_count",
            "\(namespace)_rate_limit_policy_exact_rule_count": "rate_limit_policy_exact_rule_count",
            "\(namespace)_rate_limit_policy_prefix_rule_count": "rate_limit_policy_prefix_rule_count",
            "\(namespace)_rate_limit_policy_method_qualified_rule_count": "rate_limit_policy_method_qualified_rule_count",
            "\(namespace)_rate_limit_policy_invalid_rule_count": "rate_limit_policy_invalid_rule_count",
            "\(namespace)_rate_limit_policy_duplicate_rule_count": "rate_limit_policy_duplicate_rule_count",
            "\(namespace)_rate_limit_policy_valid_budget_count": "rate_limit_policy_valid_budget_count",
            "\(namespace)_rate_limit_policy_invalid_budget_count": "rate_limit_policy_invalid_budget_count",
            "\(namespace)_rate_limit_policy_fingerprint": "rate_limit_policy_fingerprint",
            "\(namespace)_rate_limit_has_policy_overrides": "rate_limit_policy_has_overrides",
            "\(namespace)_rate_limit_has_custom_policies": "rate_limit_policy_has_custom",
            "\(namespace)_rate_limit_has_effective_policies": "rate_limit_policy_has_effective"
        ]

        return mappings[rawKey]
    }

    private static func methodSuffix(for rawKey: String, namespace: String) -> String? {
        let prefix = "\(namespace)_rate_limit_policy_method_count_"
        guard rawKey.hasPrefix(prefix) else {
            return nil
        }
        let method = String(rawKey.dropFirst(prefix.count))
        return normalizedMethodIdentifier(method)
    }

    private static func normalizedMethodIdentifier(_ raw: String) -> String {
        let uppercased = raw.uppercased()
        let filtered = uppercased.filter { character in
            character.isLetter || character.isNumber
        }
        if filtered.isEmpty {
            return "unknown"
        }
        return filtered.lowercased()
    }
}
