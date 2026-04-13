import Foundation

/// Immutable rollout summary for a raw rate-limit policy map string.
///
/// This is intentionally parser-light and diagnostics-focused so startup
/// metadata can remain deterministic even if runtime resolvers evolve.
struct RateLimitPolicyRolloutSnapshot: Sendable, Equatable {
    struct RuleBudget: Sendable, Equatable {
        let limit: Int
        let windowSeconds: Int
    }

    struct Rule: Sendable, Equatable {
        let key: String
        let rawValue: String
        let method: String?
        let isPrefix: Bool
        let budget: RuleBudget?
        let isValid: Bool
    }

    let ruleCount: Int
    let exactRuleCount: Int
    let prefixRuleCount: Int
    let methodQualifiedRuleCount: Int
    let invalidRuleCount: Int
    let duplicateRuleCount: Int
    let validBudgetCount: Int
    let invalidBudgetCount: Int
    let methodDistribution: [String: Int]
    let policyFingerprint: String
    let normalizedRuleSignatures: [String]

    static func from(rawPolicies: String?) -> RateLimitPolicyRolloutSnapshot {
        guard let rawPolicies else {
            return RateLimitPolicyRolloutSnapshot(
                ruleCount: 0,
                exactRuleCount: 0,
                prefixRuleCount: 0,
                methodQualifiedRuleCount: 0,
                invalidRuleCount: 0,
                duplicateRuleCount: 0,
                validBudgetCount: 0,
                invalidBudgetCount: 0,
                methodDistribution: [:],
                policyFingerprint: "none",
                normalizedRuleSignatures: []
            )
        }

        let parsedRules = parseRules(rawPolicies)
        let exact = parsedRules.filter { $0.isValid && $0.isPrefix == false }.count
        let prefix = parsedRules.filter { $0.isValid && $0.isPrefix }.count
        let methodQualified = parsedRules.filter { $0.isValid && $0.method != nil }.count
        let invalid = parsedRules.filter { $0.isValid == false }.count
        let validBudget = parsedRules.filter { $0.isValid && $0.budget != nil }.count
        let invalidBudget = parsedRules.filter { $0.isValid && $0.budget == nil }.count

        let signatures = parsedRules
            .filter(\.isValid)
            .map { normalizedSignature(for: $0) }
            .sorted()

        let duplicate = duplicateCount(signatures)
        let methodDistribution = summarizeMethodDistribution(parsedRules)
        let fingerprint = fingerprint(for: signatures.joined(separator: "|"))

        return RateLimitPolicyRolloutSnapshot(
            ruleCount: parsedRules.count,
            exactRuleCount: exact,
            prefixRuleCount: prefix,
            methodQualifiedRuleCount: methodQualified,
            invalidRuleCount: invalid,
            duplicateRuleCount: duplicate,
            validBudgetCount: validBudget,
            invalidBudgetCount: invalidBudget,
            methodDistribution: methodDistribution,
            policyFingerprint: fingerprint,
            normalizedRuleSignatures: signatures
        )
    }

    func metadata(namespace: String) -> [String: String] {
        var output: [String: String] = [
            "\(namespace)_rate_limit_policy_rule_count": String(ruleCount),
            "\(namespace)_rate_limit_policy_exact_rule_count": String(exactRuleCount),
            "\(namespace)_rate_limit_policy_prefix_rule_count": String(prefixRuleCount),
            "\(namespace)_rate_limit_policy_method_qualified_rule_count": String(methodQualifiedRuleCount),
            "\(namespace)_rate_limit_policy_invalid_rule_count": String(invalidRuleCount),
            "\(namespace)_rate_limit_policy_duplicate_rule_count": String(duplicateRuleCount),
            "\(namespace)_rate_limit_policy_valid_budget_count": String(validBudgetCount),
            "\(namespace)_rate_limit_policy_invalid_budget_count": String(invalidBudgetCount),
            "\(namespace)_rate_limit_policy_fingerprint": policyFingerprint
        ]

        for (method, count) in methodDistribution.sorted(by: { $0.key < $1.key }) {
            output["\(namespace)_rate_limit_policy_method_count_\(method.lowercased())"] = String(count)
        }

        return output
    }

    private static func parseRules(_ rawPolicies: String) -> [Rule] {
        var rules: [Rule] = []
        for token in rawPolicies.split(separator: ",", omittingEmptySubsequences: true) {
            let entry = String(token).trimmingCharacters(in: .whitespacesAndNewlines)
            guard entry.isEmpty == false else { continue }

            let pair = entry.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            guard pair.count == 2 else {
                rules.append(
                    Rule(
                        key: entry,
                        rawValue: "",
                        method: nil,
                        isPrefix: false,
                        budget: nil,
                        isValid: false
                    )
                )
                continue
            }

            let rawKey = String(pair[0]).trimmingCharacters(in: .whitespacesAndNewlines)
            let rawValue = String(pair[1]).trimmingCharacters(in: .whitespacesAndNewlines)
            guard rawKey.isEmpty == false, rawValue.isEmpty == false else {
                rules.append(
                    Rule(
                        key: rawKey,
                        rawValue: rawValue,
                        method: nil,
                        isPrefix: false,
                        budget: nil,
                        isValid: false
                    )
                )
                continue
            }

            let ruleKey = parsedRuleKey(rawKey)
            rules.append(
                Rule(
                    key: ruleKey.path,
                    rawValue: rawValue,
                    method: ruleKey.method,
                    isPrefix: ruleKey.isPrefix,
                    budget: parsedBudget(rawValue),
                    isValid: true
                )
            )
        }
        return rules
    }

    private static func parsedRuleKey(_ rawKey: String) -> (method: String?, path: String, isPrefix: Bool) {
        let methodSplit = rawKey.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
        if methodSplit.count == 2 {
            let methodCandidate = String(methodSplit[0]).trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            let pathCandidate = String(methodSplit[1]).trimmingCharacters(in: .whitespacesAndNewlines)
            if isValidMethodToken(methodCandidate), pathCandidate.isEmpty == false {
                let normalizedPath = normalizePath(pathCandidate)
                return (
                    method: methodCandidate,
                    path: normalizedPath,
                    isPrefix: normalizedPath.hasSuffix("*")
                )
            }
        }

        let normalizedPath = normalizePath(rawKey)
        return (
            method: nil,
            path: normalizedPath,
            isPrefix: normalizedPath.hasSuffix("*")
        )
    }

    private static func normalizePath(_ raw: String) -> String {
        var path = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if path.isEmpty {
            return "/"
        }

        let isPrefix = path.hasSuffix("*")
        if isPrefix {
            path = String(path.dropLast()).trimmingCharacters(in: .whitespacesAndNewlines)
        }

        if path.hasPrefix("/") == false {
            path = "/\(path)"
        }

        if path.count > 1 {
            while path.hasSuffix("/") {
                path.removeLast()
            }
        }

        return isPrefix ? "\(path)*" : path
    }

    private static func isValidMethodToken(_ raw: String) -> Bool {
        guard raw.isEmpty == false else { return false }
        return raw.allSatisfy { $0.isLetter }
    }

    private static func parsedBudget(_ raw: String) -> RuleBudget? {
        let parts = raw.split(separator: "/", maxSplits: 1, omittingEmptySubsequences: false)
        guard parts.count == 2 else { return nil }
        guard
            let limit = Int(parts[0].trimmingCharacters(in: .whitespacesAndNewlines)),
            let window = Int(parts[1].trimmingCharacters(in: .whitespacesAndNewlines)),
            limit > 0,
            window > 0
        else {
            return nil
        }
        return RuleBudget(limit: limit, windowSeconds: window)
    }

    private static func normalizedSignature(for rule: Rule) -> String {
        let method = rule.method ?? "ANY"
        let budgetPart: String
        if let budget = rule.budget {
            budgetPart = "\(budget.limit)/\(budget.windowSeconds)"
        } else {
            budgetPart = "invalid_budget"
        }
        return "\(method):\(rule.key)=\(budgetPart)"
    }

    private static func summarizeMethodDistribution(_ rules: [Rule]) -> [String: Int] {
        var distribution: [String: Int] = [:]
        for rule in rules where rule.isValid {
            let key = rule.method ?? "ANY"
            distribution[key, default: 0] += 1
        }
        return distribution
    }

    private static func duplicateCount(_ sortedSignatures: [String]) -> Int {
        var duplicates = 0
        var previous: String?
        for signature in sortedSignatures {
            if previous == signature {
                duplicates += 1
            }
            previous = signature
        }
        return duplicates
    }

    private static func fingerprint(for value: String) -> String {
        guard value.isEmpty == false else {
            return "none"
        }

        let basis: UInt64 = 14_695_981_039_346_656_037
        let prime: UInt64 = 1_099_511_628_211
        var hash = basis
        for byte in value.utf8 {
            hash ^= UInt64(byte)
            hash &*= prime
        }
        return String(format: "%016llx", hash)
    }
}
