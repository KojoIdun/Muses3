import Foundation

/// Shared exact/prefix path matching utility for auth/global limiter middleware.
///
/// Goals:
/// - remove duplicated path normalization logic in middleware,
/// - keep wildcard-prefix semantics deterministic,
/// - provide startup-friendly summaries for exempt path lists.
enum RateLimitPathMatcher {
    struct Pattern: Sendable, Equatable {
        let raw: String
        let normalized: String
        let kind: Kind

        enum Kind: String, Sendable {
            case exact
            case prefix
        }
    }

    struct ParseSummary: Sendable, Equatable {
        let total: Int
        let accepted: Int
        let duplicates: Int
        let exact: Int
        let prefix: Int
        let ignored: Int
    }

    static func normalizePath(_ raw: String) -> String {
        var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.isEmpty { return "/" }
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

    static func parsePatterns(_ rawPatterns: [String]) -> [Pattern] {
        var output: [Pattern] = []
        var seen: Set<String> = []

        for raw in rawPatterns {
            guard let parsed = parsePattern(raw) else {
                continue
            }

            guard seen.contains(parsed.normalized) == false else {
                continue
            }

            seen.insert(parsed.normalized)
            output.append(parsed)
        }

        return output
    }

    static func parseSummary(_ rawPatterns: [String]) -> ParseSummary {
        var total = 0
        var accepted = 0
        var duplicates = 0
        var exact = 0
        var prefix = 0
        var ignored = 0
        var seen: Set<String> = []

        for raw in rawPatterns {
            total += 1
            guard let parsed = parsePattern(raw) else {
                ignored += 1
                continue
            }

            if seen.contains(parsed.normalized) {
                duplicates += 1
                continue
            }

            seen.insert(parsed.normalized)
            accepted += 1
            switch parsed.kind {
            case .exact:
                exact += 1
            case .prefix:
                prefix += 1
            }
        }

        return ParseSummary(
            total: total,
            accepted: accepted,
            duplicates: duplicates,
            exact: exact,
            prefix: prefix,
            ignored: ignored
        )
    }

    static func isExempt(path: String, patterns: [Pattern]) -> Bool {
        let normalizedPath = normalizePath(path)
        for pattern in patterns {
            if matches(normalizedPath, pattern: pattern) {
                return true
            }
        }
        return false
    }

    static func matches(_ normalizedPath: String, pattern: Pattern) -> Bool {
        switch pattern.kind {
        case .exact:
            return normalizedPath == pattern.normalized
        case .prefix:
            let base = pattern.normalized.dropLast()
            let prefix = String(base)
            if prefix == "/" {
                return true
            }
            if normalizedPath == prefix {
                return true
            }
            return normalizedPath.hasPrefix("\(prefix)/")
        }
    }

    static func metadata(namespace: String, summary: ParseSummary) -> [String: String] {
        [
            "\(namespace)_rate_limit_exempt_total_count": String(summary.total),
            "\(namespace)_rate_limit_exempt_accepted_count": String(summary.accepted),
            "\(namespace)_rate_limit_exempt_duplicate_count": String(summary.duplicates),
            "\(namespace)_rate_limit_exempt_exact_count": String(summary.exact),
            "\(namespace)_rate_limit_exempt_prefix_count": String(summary.prefix),
            "\(namespace)_rate_limit_exempt_ignored_count": String(summary.ignored)
        ]
    }

    private static func parsePattern(_ raw: String) -> Pattern? {
        var candidate = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard candidate.isEmpty == false else {
            return nil
        }

        let isPrefix = candidate.hasSuffix("*")
        if isPrefix {
            candidate = String(candidate.dropLast()).trimmingCharacters(in: .whitespacesAndNewlines)
            guard candidate.isEmpty == false else {
                return nil
            }
        }

        let normalizedBase = normalizePath(candidate)
        if isPrefix {
            let normalized = normalizedBase == "/" ? "/*" : "\(normalizedBase)*"
            return Pattern(
                raw: raw,
                normalized: normalized,
                kind: .prefix
            )
        }

        return Pattern(
            raw: raw,
            normalized: normalizedBase,
            kind: .exact
        )
    }
}
