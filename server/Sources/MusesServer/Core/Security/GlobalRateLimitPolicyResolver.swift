import Foundation

/// Deterministic parser + matcher for global rate-limit policy overrides.
///
/// Supported key forms:
/// - `/path` (exact, any method)
/// - `/path/*` (prefix with path-segment boundary handling)
/// - `METHOD:/path` (method-qualified exact)
/// - `METHOD:/path/*` (method-qualified prefix)
///
/// Value form:
/// - `limit/windowSeconds` (e.g. `120/60`)
struct GlobalRateLimitPolicyResolver: Sendable {
    struct Policy: Equatable, Sendable {
        let limit: Int
        let windowSeconds: Int
    }

    struct Selection: Equatable, Sendable {
        let policy: Policy
        let source: String
        let matchPath: String
        let matchMethod: String
        let isMethodQualified: Bool
        let isPrefixRule: Bool

        var metadata: [String: String] {
            [
                "global_rate_limit_policy_source": source,
                "global_rate_limit_policy_path": matchPath,
                "global_rate_limit_policy_method": matchMethod,
                "global_rate_limit_policy_method_qualified": isMethodQualified ? "true" : "false",
                "global_rate_limit_policy_is_prefix": isPrefixRule ? "true" : "false"
            ]
        }
    }

    private struct ParsedKey: Equatable, Sendable {
        let method: String?
        let pattern: String
    }

    private struct ParsedEntry: Equatable, Sendable {
        let rawKey: String
        let parsedKey: ParsedKey
        let policy: Policy
    }

    struct Diagnostics: Equatable, Sendable {
        struct Issue: Equatable, Sendable {
            enum Reason: String, Equatable, Sendable {
                case missingSeparator = "missing_separator"
                case missingPolicy = "missing_policy"
                case emptyKey = "empty_key"
                case invalidKey = "invalid_key"
                case invalidPolicyFormat = "invalid_policy_format"
                case nonIntegerPolicy = "non_integer_policy"
                case nonPositivePolicy = "non_positive_policy"
                case duplicateOverride = "duplicate_override"
            }

            let entry: String
            let reason: Reason
        }

        let rawEntryCount: Int
        let acceptedEntryCount: Int
        let ignoredEntryCount: Int
        let issues: [Issue]

        var hasIssues: Bool {
            ignoredEntryCount > 0 || issues.isEmpty == false
        }
    }

    private struct ParseOutput: Sendable {
        let entries: [ParsedEntry]
        let diagnostics: Diagnostics
    }

    private let entries: [ParsedEntry]
    private let diagnostics: Diagnostics

    init(rawPolicies: String?) {
        let parsed = Self.parseEntries(rawPolicies: rawPolicies)
        self.entries = parsed.entries
        self.diagnostics = parsed.diagnostics
    }

    static func fromEnvironment() -> GlobalRateLimitPolicyResolver {
        GlobalRateLimitPolicyResolver(rawPolicies: AppConfig.RateLimit.policiesRaw)
    }

    /// Stable metadata snapshot for startup/request logs.
    func diagnosticsMetadata(
        metadataPrefix: String = "global_rate_limit_policy",
        issueLimit: Int = 8
    ) -> [String: String] {
        var metadata: [String: String] = [
            "\(metadataPrefix)_raw_count": String(diagnostics.rawEntryCount),
            "\(metadataPrefix)_accepted_count": String(diagnostics.acceptedEntryCount),
            "\(metadataPrefix)_ignored_count": String(diagnostics.ignoredEntryCount)
        ]

        guard diagnostics.hasIssues else {
            metadata["\(metadataPrefix)_status"] = "ok"
            return metadata
        }

        metadata["\(metadataPrefix)_status"] = "has_issues"
        metadata["\(metadataPrefix)_issue_count"] = String(diagnostics.issues.count)

        let limitedIssues = diagnostics.issues.prefix(max(0, issueLimit))
        for (index, issue) in limitedIssues.enumerated() {
            metadata["\(metadataPrefix)_issue_\(index)_reason"] = issue.reason.rawValue
            metadata["\(metadataPrefix)_issue_\(index)_entry"] = issue.entry
        }

        if diagnostics.issues.count > limitedIssues.count {
            metadata["\(metadataPrefix)_issue_truncated"] = "true"
        }

        return metadata
    }

    /// Emits shape/count metadata for accepted rules to help rollout tuning dashboards.
    func policyShapeMetadata(
        metadataPrefix: String = "global_rate_limit_policy"
    ) -> [String: String] {
        let exactRules = entries.filter { $0.parsedKey.pattern.hasSuffix("*") == false }
        let prefixRules = entries.filter { $0.parsedKey.pattern.hasSuffix("*") }
        let methodQualified = entries.filter { $0.parsedKey.method != nil }
        let anyMethod = entries.filter { $0.parsedKey.method == nil }

        return [
            "\(metadataPrefix)_exact_rules": String(exactRules.count),
            "\(metadataPrefix)_prefix_rules": String(prefixRules.count),
            "\(metadataPrefix)_method_qualified_rules": String(methodQualified.count),
            "\(metadataPrefix)_any_method_rules": String(anyMethod.count)
        ]
    }

    func selection(
        path rawPath: String,
        method rawMethod: String,
        defaultLimit: Int,
        defaultWindowSeconds: Int
    ) -> Selection {
        let normalizedPath = Self.normalizeRuntimePath(rawPath)
        let method = rawMethod.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let fallbackPolicy = Policy(
            limit: max(1, defaultLimit),
            windowSeconds: max(1, defaultWindowSeconds)
        )

        if let exactMethod = matchingExact(path: normalizedPath, method: method) {
            return Selection(
                policy: exactMethod.policy,
                source: "exact",
                matchPath: exactMethod.rawKey,
                matchMethod: exactMethod.parsedKey.method ?? "any",
                isMethodQualified: exactMethod.parsedKey.method != nil,
                isPrefixRule: false
            )
        }

        if let exactAnyMethod = matchingExact(path: normalizedPath, method: nil) {
            return Selection(
                policy: exactAnyMethod.policy,
                source: "exact",
                matchPath: exactAnyMethod.rawKey,
                matchMethod: exactAnyMethod.parsedKey.method ?? "any",
                isMethodQualified: false,
                isPrefixRule: false
            )
        }

        if let prefixMethod = matchingPrefix(path: normalizedPath, method: method) {
            return Selection(
                policy: prefixMethod.policy,
                source: "prefix",
                matchPath: prefixMethod.rawKey,
                matchMethod: prefixMethod.parsedKey.method ?? "any",
                isMethodQualified: prefixMethod.parsedKey.method != nil,
                isPrefixRule: true
            )
        }

        if let prefixAnyMethod = matchingPrefix(path: normalizedPath, method: nil) {
            return Selection(
                policy: prefixAnyMethod.policy,
                source: "prefix",
                matchPath: prefixAnyMethod.rawKey,
                matchMethod: prefixAnyMethod.parsedKey.method ?? "any",
                isMethodQualified: false,
                isPrefixRule: true
            )
        }

        return Selection(
            policy: fallbackPolicy,
            source: "default",
            matchPath: "default",
            matchMethod: "any",
            isMethodQualified: false,
            isPrefixRule: false
        )
    }

    private func matchingExact(path: String, method: String?) -> ParsedEntry? {
        for entry in entries {
            guard entry.parsedKey.pattern.hasSuffix("*") == false else {
                continue
            }
            guard entry.parsedKey.pattern == path else {
                continue
            }
            if entry.parsedKey.method == method {
                return entry
            }
        }
        return nil
    }

    private func matchingPrefix(path: String, method: String?) -> ParsedEntry? {
        let candidates = entries
            .filter { $0.parsedKey.pattern.hasSuffix("*") && $0.parsedKey.method == method }
            .sorted { lhs, rhs in
                let leftRank = Self.prefixRank(for: lhs.parsedKey.pattern)
                let rightRank = Self.prefixRank(for: rhs.parsedKey.pattern)
                if leftRank != rightRank {
                    return leftRank > rightRank
                }
                return lhs.rawKey < rhs.rawKey
            }

        for candidate in candidates where Self.prefixPatternMatches(path: path, pattern: candidate.parsedKey.pattern) {
            return candidate
        }
        return nil
    }

    private static func parseEntries(rawPolicies: String?) -> ParseOutput {
        guard let rawPolicies,
              rawPolicies.isEmpty == false
        else {
            return ParseOutput(
                entries: [],
                diagnostics: Diagnostics(
                    rawEntryCount: 0,
                    acceptedEntryCount: 0,
                    ignoredEntryCount: 0,
                    issues: []
                )
            )
        }

        let rawEntries = rawPolicies
            .split(separator: ",", omittingEmptySubsequences: true)
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { $0.isEmpty == false }

        var parsed: [String: ParsedEntry] = [:]
        var issues: [Diagnostics.Issue] = []

        for entry in rawEntries {
            let components = entry.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            guard components.count == 2 else {
                issues.append(.init(entry: entry, reason: .missingSeparator))
                continue
            }

            let rawKey = String(components[0]).trimmingCharacters(in: .whitespacesAndNewlines)
            if rawKey.isEmpty {
                issues.append(.init(entry: entry, reason: .emptyKey))
                continue
            }

            guard let parsedKey = normalizePolicyKey(rawKey) else {
                issues.append(.init(entry: entry, reason: .invalidKey))
                continue
            }

            let rawPolicy = String(components[1]).trimmingCharacters(in: .whitespacesAndNewlines)
            if rawPolicy.isEmpty {
                issues.append(.init(entry: entry, reason: .missingPolicy))
                continue
            }

            let policyComponents = rawPolicy.split(separator: "/", maxSplits: 1, omittingEmptySubsequences: false)
            guard policyComponents.count == 2 else {
                issues.append(.init(entry: entry, reason: .invalidPolicyFormat))
                continue
            }

            guard
                let limit = Int(policyComponents[0]),
                let window = Int(policyComponents[1])
            else {
                issues.append(.init(entry: entry, reason: .nonIntegerPolicy))
                continue
            }

            guard limit > 0, window > 0 else {
                issues.append(.init(entry: entry, reason: .nonPositivePolicy))
                continue
            }

            let normalizedKey = renderedPolicyKey(parsedKey)
            if parsed[normalizedKey] != nil {
                issues.append(.init(entry: entry, reason: .duplicateOverride))
            }

            parsed[normalizedKey] = ParsedEntry(
                rawKey: normalizedKey,
                parsedKey: parsedKey,
                policy: Policy(limit: limit, windowSeconds: window)
            )
        }

        let sortedEntries = parsed.values.sorted { lhs, rhs in
            if lhs.parsedKey.pattern != rhs.parsedKey.pattern {
                return lhs.parsedKey.pattern < rhs.parsedKey.pattern
            }
            return lhs.rawKey < rhs.rawKey
        }

        let ignoredCount = max(0, rawEntries.count - sortedEntries.count)
        return ParseOutput(
            entries: sortedEntries,
            diagnostics: Diagnostics(
                rawEntryCount: rawEntries.count,
                acceptedEntryCount: sortedEntries.count,
                ignoredEntryCount: ignoredCount,
                issues: issues
            )
        )
    }

    private static func normalizePolicyKey(_ raw: String) -> ParsedKey? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty == false else {
            return nil
        }

        let split = splitMethodAndPath(trimmed)
        guard let normalizedPath = normalizePolicyPath(split.path) else {
            return nil
        }
        return ParsedKey(method: split.method, pattern: normalizedPath)
    }

    private static func renderedPolicyKey(_ key: ParsedKey) -> String {
        guard let method = key.method else {
            return key.pattern
        }
        return "\(method):\(key.pattern)"
    }

    private static func splitMethodAndPath(_ raw: String) -> (method: String?, path: String) {
        let split = raw.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
        guard split.count == 2 else {
            return (nil, raw)
        }

        let method = String(split[0]).trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let path = String(split[1]).trimmingCharacters(in: .whitespacesAndNewlines)
        guard isValidMethodToken(method), path.isEmpty == false else {
            return (nil, raw)
        }
        return (method, path)
    }

    private static func isValidMethodToken(_ method: String) -> Bool {
        guard method.isEmpty == false else { return false }
        return method.allSatisfy(\.isLetter)
    }

    private static func normalizePolicyPath(_ raw: String) -> String? {
        var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard value.isEmpty == false else { return nil }

        let isPrefix = value.hasSuffix("*")
        let hadSlashBeforeWildcard = value.dropLast().hasSuffix("/")
        if isPrefix {
            value = String(value.dropLast()).trimmingCharacters(in: .whitespacesAndNewlines)
            guard value.isEmpty == false else { return nil }
        }

        if value.hasPrefix("/") == false {
            value = "/\(value)"
        }

        if value.count > 1 {
            while value.hasSuffix("/") {
                value.removeLast()
            }
        }

        if isPrefix {
            if hadSlashBeforeWildcard {
                return value == "/" ? "/*" : "\(value)/*"
            }
            return "\(value)*"
        }

        return value
    }

    private static func normalizeRuntimePath(_ raw: String) -> String {
        var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.isEmpty {
            return "/"
        }
        if value.hasPrefix("/") == false {
            value = "/\(value)"
        }
        if value.count > 1 {
            while value.hasSuffix("/") {
                value.removeLast()
            }
        }
        return value
    }

    private static func prefixPatternMatches(path: String, pattern: String) -> Bool {
        guard pattern.hasSuffix("*") else { return false }

        if pattern.hasSuffix("/*") {
            let trimmed = String(pattern.dropLast(2))
            let base = trimmed.isEmpty ? "/" : trimmed
            if base == "/" {
                return true
            }
            if path == base {
                return true
            }
            return path.hasPrefix("\(base)/")
        }

        let base = String(pattern.dropLast())
        return path.hasPrefix(base)
    }

    private static func prefixRank(for pattern: String) -> Int {
        if pattern.hasSuffix("/*") {
            return pattern.count + 10_000
        }
        return pattern.count
    }
}
