import Foundation

/// Shared method-aware path pattern matching for rate-limit policy keys.
///
/// Supported key shapes:
/// - `/path`
/// - `/prefix*`
/// - `METHOD:/path`
/// - `METHOD:/prefix*`
enum RateLimitMethodPatternMatcher {
    struct Pattern: Sendable, Equatable {
        let originalKey: String
        let method: String?
        let normalizedPathPattern: String
        let isPrefix: Bool
    }

    struct Selection: Sendable, Equatable {
        enum Source: String, Sendable {
            case methodExact
            case anyExact
            case methodPrefix
            case anyPrefix
        }

        let source: Source
        let pattern: Pattern
    }

    static func parse(_ key: String) -> Pattern? {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty == false else {
            return nil
        }

        let parsed = parseMethodPrefix(trimmed)
        let normalizedPath = normalizePolicyPath(parsed.path)
        guard normalizedPath.isEmpty == false else {
            return nil
        }

        return Pattern(
            originalKey: key,
            method: parsed.method,
            normalizedPathPattern: normalizedPath,
            isPrefix: normalizedPath.hasSuffix("*")
        )
    }

    static func selectBest(
        patterns: [Pattern],
        path: String,
        method: String
    ) -> Selection? {
        let normalizedPath = RateLimitPathMatcher.normalizePath(path)
        let normalizedMethod = method.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()

        if let methodExact = findExact(patterns: patterns, path: normalizedPath, method: normalizedMethod) {
            return Selection(source: .methodExact, pattern: methodExact)
        }

        if let anyExact = findExact(patterns: patterns, path: normalizedPath, method: nil) {
            return Selection(source: .anyExact, pattern: anyExact)
        }

        if let methodPrefix = findPrefix(patterns: patterns, path: normalizedPath, method: normalizedMethod) {
            return Selection(source: .methodPrefix, pattern: methodPrefix)
        }

        if let anyPrefix = findPrefix(patterns: patterns, path: normalizedPath, method: nil) {
            return Selection(source: .anyPrefix, pattern: anyPrefix)
        }

        return nil
    }

    static func parseSummary(_ rawKeys: [String]) -> [String: String] {
        var total = 0
        var accepted = 0
        var invalid = 0
        var duplicates = 0
        var methodQualified = 0
        var exact = 0
        var prefix = 0
        var seen: Set<String> = []

        for raw in rawKeys {
            total += 1
            guard let parsed = parse(raw) else {
                invalid += 1
                continue
            }

            let signature = "\(parsed.method ?? "ANY"):\(parsed.normalizedPathPattern)"
            if seen.contains(signature) {
                duplicates += 1
                continue
            }
            seen.insert(signature)
            accepted += 1

            if parsed.method != nil {
                methodQualified += 1
            }
            if parsed.isPrefix {
                prefix += 1
            } else {
                exact += 1
            }
        }

        return [
            "rate_limit_policy_pattern_total_count": String(total),
            "rate_limit_policy_pattern_accepted_count": String(accepted),
            "rate_limit_policy_pattern_invalid_count": String(invalid),
            "rate_limit_policy_pattern_duplicate_count": String(duplicates),
            "rate_limit_policy_pattern_method_qualified_count": String(methodQualified),
            "rate_limit_policy_pattern_exact_count": String(exact),
            "rate_limit_policy_pattern_prefix_count": String(prefix)
        ]
    }

    private static func findExact(
        patterns: [Pattern],
        path: String,
        method: String?
    ) -> Pattern? {
        for pattern in patterns {
            guard pattern.isPrefix == false else { continue }
            guard pattern.method == method else { continue }
            if path == pattern.normalizedPathPattern {
                return pattern
            }
        }
        return nil
    }

    private static func findPrefix(
        patterns: [Pattern],
        path: String,
        method: String?
    ) -> Pattern? {
        let candidates = patterns
            .filter { $0.isPrefix && $0.method == method }
            .sorted { lhs, rhs in
                let lhsRank = prefixRank(lhs.normalizedPathPattern)
                let rhsRank = prefixRank(rhs.normalizedPathPattern)
                if lhsRank != rhsRank {
                    return lhsRank > rhsRank
                }
                return lhs.originalKey < rhs.originalKey
            }

        for candidate in candidates {
            if prefixMatches(path: path, pattern: candidate.normalizedPathPattern) {
                return candidate
            }
        }
        return nil
    }

    private static func parseMethodPrefix(_ raw: String) -> (method: String?, path: String) {
        let split = raw.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
        guard split.count == 2 else {
            return (nil, raw)
        }

        let methodCandidate = String(split[0]).trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let pathCandidate = String(split[1]).trimmingCharacters(in: .whitespacesAndNewlines)
        guard isValidMethodToken(methodCandidate), pathCandidate.isEmpty == false else {
            return (nil, raw)
        }

        return (methodCandidate, pathCandidate)
    }

    private static func isValidMethodToken(_ raw: String) -> Bool {
        guard raw.isEmpty == false else { return false }
        return raw.allSatisfy { $0.isLetter }
    }

    private static func normalizePolicyPath(_ raw: String) -> String {
        var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard value.isEmpty == false else { return "" }

        let isPrefix = value.hasSuffix("*")
        let hadSlashBeforeWildcard = value.dropLast().hasSuffix("/")
        if isPrefix {
            value = String(value.dropLast()).trimmingCharacters(in: .whitespacesAndNewlines)
            guard value.isEmpty == false else { return "" }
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

    private static func prefixMatches(path: String, pattern: String) -> Bool {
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

    private static func prefixRank(_ pattern: String) -> Int {
        if pattern.hasSuffix("/*") {
            return pattern.count + 10_000
        }
        return pattern.count
    }
}
