import Foundation

/// Normalizes limiter subject identifiers so storage keys remain bounded and
/// predictable across auth/global middleware.
enum RateLimitSubjectNormalizer {
    enum Domain: String, Sendable {
        case auth
        case global
    }

    struct Result: Sendable, Equatable {
        let normalized: String
        let wasTruncated: Bool
        let wasSanitized: Bool
        let subjectClass: SubjectClass
    }

    enum SubjectClass: String, Sendable {
        case user
        case ip
        case anonymous
        case opaque
    }

    static func normalizeAuthSubject(_ raw: String) -> Result {
        normalize(raw, domain: .auth)
    }

    static func normalizeGlobalSubject(_ raw: String) -> Result {
        normalize(raw, domain: .global)
    }

    static func metadata(namespace: String, result: Result) -> [String: String] {
        [
            "\(namespace)_rate_limit_subject_was_sanitized": result.wasSanitized ? "true" : "false",
            "\(namespace)_rate_limit_subject_was_truncated": result.wasTruncated ? "true" : "false",
            "\(namespace)_rate_limit_subject_length": String(result.normalized.count),
            "\(namespace)_rate_limit_subject_class": result.subjectClass.rawValue
        ]
    }

    private static func normalize(_ raw: String, domain: Domain) -> Result {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let collapsedWhitespace = collapseWhitespace(trimmed)
        let cleaned = stripControlCharacters(collapsedWhitespace)
        let compacted = cleaned.isEmpty ? defaultSubject(for: domain) : cleaned
        let normalizedIP = normalizePotentialIP(compacted)
        let truncated = truncate(normalizedIP, maxLength: 128)
        let wasTruncated = truncated != normalizedIP
        let wasSanitized = truncated != raw

        return Result(
            normalized: truncated,
            wasTruncated: wasTruncated,
            wasSanitized: wasSanitized,
            subjectClass: classify(truncated)
        )
    }

    private static func defaultSubject(for domain: Domain) -> String {
        switch domain {
        case .auth:
            return "unknown"
        case .global:
            return "anon:unknown"
        }
    }

    private static func collapseWhitespace(_ raw: String) -> String {
        var output: [Character] = []
        output.reserveCapacity(raw.count)

        var previousWasWhitespace = false
        for character in raw {
            if character.isWhitespace {
                if previousWasWhitespace {
                    continue
                }
                output.append(" ")
                previousWasWhitespace = true
            } else {
                output.append(character)
                previousWasWhitespace = false
            }
        }

        return String(output)
    }

    private static func stripControlCharacters(_ raw: String) -> String {
        let filtered = raw.filter { character in
            character.isNewline == false && character.isASCIIControl == false
        }
        return filtered
    }

    private static func normalizePotentialIP(_ raw: String) -> String {
        if isLikelyIPv4(raw) {
            return raw
                .split(separator: ".", omittingEmptySubsequences: false)
                .map { segment -> String in
                    let trimmed = segment.trimmingCharacters(in: .whitespacesAndNewlines)
                    if let value = Int(trimmed), value >= 0, value <= 255 {
                        return String(value)
                    }
                    return trimmed
                }
                .joined(separator: ".")
        }

        if isLikelyIPv6(raw) {
            return raw.lowercased()
        }

        return raw
    }

    private static func isLikelyIPv4(_ raw: String) -> Bool {
        let parts = raw.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 4 else {
            return false
        }
        for segment in parts {
            let trimmed = segment.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let value = Int(trimmed), value >= 0, value <= 255 else {
                return false
            }
        }
        return true
    }

    private static func isLikelyIPv6(_ raw: String) -> Bool {
        guard raw.contains(":") else {
            return false
        }
        let allowed = CharacterSet(charactersIn: "0123456789abcdefABCDEF:")
        return raw.unicodeScalars.allSatisfy { allowed.contains($0) }
    }

    private static func truncate(_ raw: String, maxLength: Int) -> String {
        guard raw.count > maxLength else {
            return raw
        }
        let end = raw.index(raw.startIndex, offsetBy: maxLength)
        return String(raw[..<end])
    }

    private static func classify(_ subject: String) -> SubjectClass {
        if subject.hasPrefix("user:") {
            return .user
        }
        if subject.hasPrefix("ip:") || isLikelyIPv4(subject) || isLikelyIPv6(subject) {
            return .ip
        }
        if subject.hasPrefix("anon:") || subject == "unknown" {
            return .anonymous
        }
        return .opaque
    }
}

private extension Character {
    var isASCIIControl: Bool {
        unicodeScalars.allSatisfy { scalar in
            scalar.value < 32 || scalar.value == 127
        }
    }
}
