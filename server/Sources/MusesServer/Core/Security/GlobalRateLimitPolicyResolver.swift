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

    private let entries: [ParsedEntry]

    init(rawPolicies: String?) {
        self.entries = Self.parseEntries(rawPolicies: rawPolicies)
    }

    static func fromEnvironment() -> GlobalRateLimitPolicyResolver {
        GlobalRateLimitPolicyResolver(rawPolicies: AppConfig.RateLimit.policiesRaw)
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
            return Selection(policy: exactMethod.policy, source: "exact", matchPath: exactMethod.rawKey)
        }

        if let exactAnyMethod = matchingExact(path: normalizedPath, method: nil) {
            return Selection(policy: exactAnyMethod.policy, source: "exact", matchPath: exactAnyMethod.rawKey)
        }

        if let prefixMethod = matchingPrefix(path: normalizedPath, method: method) {
            return Selection(policy: prefixMethod.policy, source: "prefix", matchPath: prefixMethod.rawKey)
        }

        if let prefixAnyMethod = matchingPrefix(path: normalizedPath, method: nil) {
            return Selection(policy: prefixAnyMethod.policy, source: "prefix", matchPath: prefixAnyMethod.rawKey)
        }

        return Selection(policy: fallbackPolicy, source: "default", matchPath: "default")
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

    private static func parseEntries(rawPolicies: String?) -> [ParsedEntry] {
        guard let rawPolicies,
              rawPolicies.isEmpty == false
        else {
            return []
        }

        var parsed: [String: ParsedEntry] = [:]
        for entry in rawPolicies.split(separator: ",", omittingEmptySubsequences: true) {
            let components = entry.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: true)
            guard components.count == 2 else { continue }

            let rawKey = String(components[0]).trimmingCharacters(in: .whitespacesAndNewlines)
            guard let parsedKey = normalizePolicyKey(rawKey) else { continue }

            let policyComponents = components[1].split(separator: "/", maxSplits: 1, omittingEmptySubsequences: true)
            guard policyComponents.count == 2 else { continue }
            guard
                let limit = Int(policyComponents[0]),
                let window = Int(policyComponents[1]),
                limit > 0,
                window > 0
            else {
                continue
            }

            let normalizedKey = renderedPolicyKey(parsedKey)
            parsed[normalizedKey] = ParsedEntry(
                rawKey: normalizedKey,
                parsedKey: parsedKey,
                policy: Policy(limit: limit, windowSeconds: window)
            )
        }

        return parsed.values.sorted { lhs, rhs in
            if lhs.parsedKey.pattern != rhs.parsedKey.pattern {
                return lhs.parsedKey.pattern < rhs.parsedKey.pattern
            }
            return lhs.rawKey < rhs.rawKey
        }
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
