import Foundation

/// Helper utilities for auth limiter observability that avoid exposing raw subject keys.
///
/// This file intentionally keeps formatting and hashing logic isolated from middleware
/// request flow so auth limiter behavior stays readable while rollout diagnostics evolve.
enum AuthRateLimitDebug {
    enum KeyModeLabel: String {
        case subjectOnly = "subject_only"
        case pathOnly = "path_only"
        case methodAndPath = "method_and_path"
    }

    struct BucketDescriptor {
        let subject: String
        let method: String
        let path: String
        let keyMode: AppConfig.Auth.RateLimit.KeyMode

        var modeLabel: KeyModeLabel {
            switch keyMode {
            case .subjectOnly:
                return .subjectOnly
            case .pathOnly:
                return .pathOnly
            case .methodAndPath:
                return .methodAndPath
            }
        }

        /// Canonical bucket key used by rate limiter storage.
        var storageKey: String {
            switch keyMode {
            case .subjectOnly:
                return subject
            case .pathOnly:
                return "\(subject)|\(path)"
            case .methodAndPath:
                return "\(subject)|\(method)|\(path)"
            }
        }

        /// Lightweight deterministic fingerprint suitable for diagnostics headers.
        ///
        /// We intentionally avoid exposing the raw key in headers because subject values may
        /// contain IP addresses or other environment-specific identifiers. This fingerprint
        /// allows rollout debugging without leaking sensitive data directly to clients.
        var fingerprint: String {
            AuthRateLimitDebug.fnv1a64Hex(storageKey)
        }

        /// Human-friendly descriptor for debugging and request logs.
        var redactedDescription: String {
            "mode=\(modeLabel.rawValue) method=\(method) path=\(path) key_fp=\(fingerprint)"
        }
    }

    /// 64-bit FNV-1a hash represented as lowercase hexadecimal.
    ///
    /// Security note:
    /// - This is not a cryptographic hash and is used only for non-sensitive diagnostics.
    /// - It keeps header payload small and deterministic for debugging.
    static func fnv1a64Hex(_ value: String) -> String {
        let prime: UInt64 = 1_099_511_628_211
        var hash: UInt64 = 14_695_981_039_346_656_037

        for byte in value.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* prime
        }

        return String(hash, radix: 16)
    }
}
