import Foundation

/// Shared Redis-key scoping helper used by deferred auth/global limiter stores.
///
/// Even before concrete Redis adapters are introduced, applying the same key
/// shaping in deferred stores preserves backend-selection semantics and prevents
/// collisions between differently-prefixed limiter namespaces.
enum RateLimitRedisKeyScoping {
    /// Builds a deterministic namespaced key with explicit component boundaries.
    ///
    /// Format: `<normalizedPrefix>|<base64url(rawKey)>`
    /// - Prefix is normalized to remove redundant separators and whitespace.
    /// - Raw key is base64url-encoded to avoid delimiter collisions and keep
    ///   parity with future Redis adapter key-shaping behavior.
    static func scopedKey(prefix rawPrefix: String, rawKey: String) -> String {
        let prefix = normalizedPrefix(rawPrefix)
        let encodedKey = base64URLEncode(rawKey)
        return "\(prefix)|\(encodedKey)"
    }

    static func normalizedPrefix(_ rawPrefix: String) -> String {
        var prefix = rawPrefix.trimmingCharacters(in: .whitespacesAndNewlines)
        if prefix.isEmpty {
            return "ratelimit"
        }

        while prefix.hasSuffix(":") || prefix.hasSuffix("|") {
            prefix.removeLast()
        }

        return prefix.isEmpty ? "ratelimit" : prefix
    }

    private static func base64URLEncode(_ raw: String) -> String {
        let data = Data(raw.utf8)
        return data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
