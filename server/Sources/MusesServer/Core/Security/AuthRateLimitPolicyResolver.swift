import Foundation
import Vapor

/// Deterministic parser + matcher for auth rate-limit policy overrides.
///
/// Supported key formats:
/// - `/auth/login` (exact, any method)
/// - `/auth/*` (prefix, any method)
/// - `POST:/auth/login` (method-qualified exact)
/// - `POST:/auth/*` (method-qualified prefix)
///
/// Supported value format:
/// - `limit/windowSeconds` (e.g. `8/60`)
struct AuthRateLimitPolicyResolver: Sendable {
    struct Policy: Equatable, Sendable {
        let maxRequests: Int
        let windowSeconds: TimeInterval
    }

    struct Selection: Equatable, Sendable {
        let policy: Policy
        let source: String
        let matchPath: String
        let matchMethod: String
        let isMethodQualified: Bool
        let isPrefixRule: Bool
    }

    struct Diagnostics: Equatable, Sendable {
        struct Issue: Equatable, Sendable {
            enum Reason: String, Equatable, Sendable {
                case missingSeparator = "missing_separator"
                case missingPolicy = "missing_policy"
                case emptyKey = "empty_key"
                case invalidKey = "invalid_key"
                case invalidPolicyFormat = "invalid_policy_format"
                case nonNumericPolicy = "non_numeric_policy"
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

    enum RuleShape: String, Sendable {
        case exact = "exact"
        case prefix = "prefix"
        case methodExact = "method_exact"
        case methodPrefix = "method_prefix"
    }

    struct SnapshotEntry: Equatable, Sendable {
        let key: String
        let shape: RuleShape
        let method: String
        let pattern: String
        let maxRequests: Int
        let windowSeconds: TimeInterval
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

    private struct ParseOutput: Sendable {
        let entries: [ParsedEntry]
        let diagnostics: Diagnostics
    }

    private let entries: [ParsedEntry]
    let diagnostics: Diagnostics

    init(rawPolicies: String?) {
        let parsed = Self.parseEntries(rawPolicies: rawPolicies)
        self.entries = parsed.entries
        self.diagnostics = parsed.diagnostics
    }

    static func fromEnvironment() -> AuthRateLimitPolicyResolver {
        AuthRateLimitPolicyResolver(rawPolicies: Environment.get("AUTH_RATE_LIMIT_POLICIES"))
    }

    static func parsePolicies(_ raw: String?) -> [String: Policy] {
        let resolver = AuthRateLimitPolicyResolver(rawPolicies: raw)
        var output: [String: Policy] = [:]
        for entry in resolver.entries {
            output[entry.rawKey] = entry.policy
        }
        return output
    }

    func diagnosticsMetadata(
        metadataPrefix: String = "auth_rate_limit_policy",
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

    /// Emits accepted-rule shape counts for dashboard and startup logging.
    func policyShapeMetadata(
        metadataPrefix: String = "auth_rate_limit_policy"
    ) -> [String: String] {
        var exactCount = 0
        var prefixCount = 0
        var methodExactCount = 0
        var methodPrefixCount = 0

        for entry in entries {
            switch ruleShape(for: entry) {
            case .exact:
                exactCount += 1
            case .prefix:
                prefixCount += 1
            case .methodExact:
                methodExactCount += 1
            case .methodPrefix:
                methodPrefixCount += 1
            }
        }

        return [
            "\(metadataPrefix)_exact_rules": String(exactCount),
            "\(metadataPrefix)_prefix_rules": String(prefixCount),
            "\(metadataPrefix)_method_exact_rules": String(methodExactCount),
            "\(metadataPrefix)_method_prefix_rules": String(methodPrefixCount)
        ]
    }

    /// Emits a stable compact list of accepted policy keys for troubleshooting.
    func acceptedPolicySummaryMetadata(
        metadataPrefix: String = "auth_rate_limit_policy",
        limit: Int = 10
    ) -> [String: String] {
        var metadata: [String: String] = [
            "\(metadataPrefix)_accepted_total": String(entries.count)
        ]

        let boundedLimit = max(0, limit)
        for (index, entry) in entries.prefix(boundedLimit).enumerated() {
            metadata["\(metadataPrefix)_accepted_\(index)_key"] = entry.rawKey
            metadata["\(metadataPrefix)_accepted_\(index)_shape"] = ruleShape(for: entry).rawValue
            metadata["\(metadataPrefix)_accepted_\(index)_limit"] = String(entry.policy.maxRequests)
            metadata["\(metadataPrefix)_accepted_\(index)_window_seconds"] = normalizedWindow(entry.policy.windowSeconds)
        }

        if entries.count > boundedLimit {
            metadata["\(metadataPrefix)_accepted_truncated"] = "true"
        }

        return metadata
    }

    /// Returns a normalized snapshot of accepted policy entries.
    func snapshot(limit: Int = 100) -> [SnapshotEntry] {
        let boundedLimit = max(0, limit)
        return entries.prefix(boundedLimit).map { entry in
            SnapshotEntry(
                key: entry.rawKey,
                shape: ruleShape(for: entry),
                method: entry.parsedKey.method ?? "any",
                pattern: entry.parsedKey.pattern,
                maxRequests: entry.policy.maxRequests,
                windowSeconds: entry.policy.windowSeconds
            )
        }
    }

    /// Emits a flattened metadata representation of snapshot entries for logs.
    func snapshotMetadata(
        metadataPrefix: String = "auth_rate_limit_policy",
        limit: Int = 12
    ) -> [String: String] {
        let snapshotEntries = snapshot(limit: limit)
        var metadata: [String: String] = [
            "\(metadataPrefix)_snapshot_count": String(snapshotEntries.count),
            "\(metadataPrefix)_snapshot_total_available": String(entries.count)
        ]

        for (index, item) in snapshotEntries.enumerated() {
            metadata["\(metadataPrefix)_snapshot_\(index)_key"] = item.key
            metadata["\(metadataPrefix)_snapshot_\(index)_shape"] = item.shape.rawValue
            metadata["\(metadataPrefix)_snapshot_\(index)_method"] = item.method
            metadata["\(metadataPrefix)_snapshot_\(index)_pattern"] = item.pattern
            metadata["\(metadataPrefix)_snapshot_\(index)_limit"] = String(item.maxRequests)
            metadata["\(metadataPrefix)_snapshot_\(index)_window_seconds"] = normalizedWindow(item.windowSeconds)
        }

        if entries.count > snapshotEntries.count {
            metadata["\(metadataPrefix)_snapshot_truncated"] = "true"
        }

        return metadata
    }

    /// Converts a runtime selection into stable telemetry labels.
    func selectionMetadata(
        for selection: Selection,
        metadataPrefix: String = "auth_rate_limit_policy_selection"
    ) -> [String: String] {
        [
            "\(metadataPrefix)_source": selection.source,
            "\(metadataPrefix)_path": selection.matchPath,
            "\(metadataPrefix)_method": selection.matchMethod,
            "\(metadataPrefix)_method_qualified": selection.isMethodQualified ? "true" : "false",
            "\(metadataPrefix)_prefix_rule": selection.isPrefixRule ? "true" : "false",
            "\(metadataPrefix)_max_requests": String(selection.policy.maxRequests),
            "\(metadataPrefix)_window_seconds": normalizedWindow(selection.policy.windowSeconds)
        ]
    }

    /// Emits per-method rule counts (`any`, `GET`, `POST`, ...) for rollout debugging.
    func methodDistributionMetadata(
        metadataPrefix: String = "auth_rate_limit_policy"
    ) -> [String: String] {
        var buckets: [String: Int] = [:]
        for entry in entries {
            let key = entry.parsedKey.method ?? "any"
            buckets[key, default: 0] += 1
        }

        var metadata: [String: String] = [
            "\(metadataPrefix)_method_bucket_count": String(buckets.count)
        ]

        for key in buckets.keys.sorted() {
            metadata["\(metadataPrefix)_method_\(key.lowercased())_rules"] = String(buckets[key] ?? 0)
        }

        return metadata
    }

    func selection(
        path rawPath: String,
        method rawMethod: String,
        defaultPolicy: Policy
    ) -> Selection {
        let normalizedPath = Self.normalizeRuntimePath(rawPath)
        let method = rawMethod.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()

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
                matchMethod: "any",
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
                matchMethod: "any",
                isMethodQualified: false,
                isPrefixRule: true
            )
        }

        return Selection(
            policy: defaultPolicy,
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
        guard let rawPolicies, rawPolicies.isEmpty == false else {
            return ParseOutput(
                entries: [],
                diagnostics: Diagnostics(rawEntryCount: 0, acceptedEntryCount: 0, ignoredEntryCount: 0, issues: [])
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
            guard rawKey.isEmpty == false else {
                issues.append(.init(entry: entry, reason: .emptyKey))
                continue
            }

            guard let normalizedKey = normalizePolicyKey(rawKey) else {
                issues.append(.init(entry: entry, reason: .invalidKey))
                continue
            }

            let rawPolicy = String(components[1]).trimmingCharacters(in: .whitespacesAndNewlines)
            guard rawPolicy.isEmpty == false else {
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
                let window = Double(policyComponents[1])
            else {
                issues.append(.init(entry: entry, reason: .nonNumericPolicy))
                continue
            }

            guard limit > 0, window > 0 else {
                issues.append(.init(entry: entry, reason: .nonPositivePolicy))
                continue
            }

            let rendered = renderedPolicyKey(normalizedKey)
            if parsed[rendered] != nil {
                issues.append(.init(entry: entry, reason: .duplicateOverride))
            }

            parsed[rendered] = ParsedEntry(
                rawKey: rendered,
                parsedKey: normalizedKey,
                policy: Policy(maxRequests: limit, windowSeconds: window)
            )
        }

        let sorted = parsed.values.sorted { lhs, rhs in
            if lhs.parsedKey.pattern != rhs.parsedKey.pattern {
                return lhs.parsedKey.pattern < rhs.parsedKey.pattern
            }
            return lhs.rawKey < rhs.rawKey
        }

        return ParseOutput(
            entries: sorted,
            diagnostics: Diagnostics(
                rawEntryCount: rawEntries.count,
                acceptedEntryCount: sorted.count,
                ignoredEntryCount: max(0, rawEntries.count - sorted.count),
                issues: issues
            )
        )
    }

    private static func normalizePolicyKey(_ raw: String) -> ParsedKey? {
        let parsed = splitMethodAndPath(raw)
        guard let normalizedPath = normalizePolicyPath(parsed.path) else { return nil }
        return ParsedKey(method: parsed.method, pattern: normalizedPath)
    }

    private static func splitMethodAndPath(_ raw: String) -> (method: String?, path: String) {
        let split = raw.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
        guard split.count == 2 else {
            return (nil, raw)
        }
        let method = String(split[0]).trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let path = String(split[1]).trimmingCharacters(in: .whitespacesAndNewlines)
        guard method.isEmpty == false, method.allSatisfy(\.isLetter), path.isEmpty == false else {
            return (nil, raw)
        }
        return (method, path)
    }

    private static func renderedPolicyKey(_ key: ParsedKey) -> String {
        guard let method = key.method else { return key.pattern }
        return "\(method):\(key.pattern)"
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
        if value.isEmpty { return "/" }
        if value.hasPrefix("/") == false { value = "/\(value)" }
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
            if base == "/" { return true }
            if path == base { return true }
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

    private func ruleShape(for entry: ParsedEntry) -> RuleShape {
        let methodQualified = entry.parsedKey.method != nil
        let prefixRule = entry.parsedKey.pattern.hasSuffix("*")

        switch (methodQualified, prefixRule) {
        case (false, false):
            return .exact
        case (false, true):
            return .prefix
        case (true, false):
            return .methodExact
        case (true, true):
            return .methodPrefix
        }
    }

    private func normalizedWindow(_ windowSeconds: TimeInterval) -> String {
        let rounded = Int(windowSeconds.rounded())
        if abs(windowSeconds - TimeInterval(rounded)) <= 0.000_001 {
            return String(rounded)
        }
        return String(format: "%.3f", windowSeconds)
    }
}
