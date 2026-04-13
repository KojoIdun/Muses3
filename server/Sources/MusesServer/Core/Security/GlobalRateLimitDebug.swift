import Foundation

/// Global limiter debug descriptor that avoids leaking raw subject keys.
enum GlobalRateLimitDebug {
    enum SubjectKind: String {
        case actor = "actor"
        case network = "network"
        case anonymous = "anonymous"
    }

    struct BucketDescriptor {
        let subject: String
        let path: String
        let method: String

        var subjectKind: SubjectKind {
            if subject.hasPrefix("user:") {
                return .actor
            }
            if subject.hasPrefix("ip:") {
                return .network
            }
            return .anonymous
        }

        /// Global limiter currently uses subject-only bucket keys.
        var storageKey: String {
            subject
        }

        /// Deterministic fingerprint for optional observability headers.
        var fingerprint: String {
            fnv1a64Hex(storageKey)
        }

        /// Compact debug line for request logging.
        var redactedDescription: String {
            "kind=\(subjectKind.rawValue) method=\(method) path=\(path) key_fp=\(fingerprint)"
        }
    }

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
