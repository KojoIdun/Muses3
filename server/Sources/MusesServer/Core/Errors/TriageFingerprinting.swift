import Foundation

struct TriageOwnership: Sendable {
    let owningTeam: String
    let runbookOwner: String
    let runbookURL: String
}

enum TriageFingerprinting {
    static func fingerprint(
        runtime: String,
        family: String,
        components: [String?]
    ) -> String {
        let normalized = ([runtime, family] + components)
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            .map { $0.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression) }
            .filter { $0.isEmpty == false }
            .joined(separator: "|")

        return "fp_\(fnv1a64Hex(normalized))"
    }

    static func apiErrorFingerprint(for error: AppError) -> String {
        fingerprint(
            runtime: "api",
            family: "api_error",
            components: [
                error.classification.rawValue,
                error.category.rawValue,
                error.code.rawValue,
                String(error.status.code),
                error.metadata["route"],
                normalizeMessage(error.reason)
            ]
        )
    }

    static func workerFailureFingerprint(name: String?, errorCode: String?, operation: String?, message: String?) -> String {
        fingerprint(runtime: "worker", family: "worker_failure", components: [name, errorCode, operation, normalizeMessage(message)])
    }

    static func dependencyFailureFingerprint(dependency: String?, operation: String?, errorCode: String?, status: String?, message: String?) -> String {
        fingerprint(runtime: "dependency", family: "dependency_failure", components: [dependency, operation, errorCode, status, normalizeMessage(message)])
    }

    static func crashReportFingerprint(exceptionType: String?, signalName: String?, appVersion: String?, topFrame: String?) -> String {
        fingerprint(runtime: "ios", family: "crash_report", components: [exceptionType, signalName, appVersion, normalizeStackFrame(topFrame)])
    }

    static func ownership(for errorCode: String, runtime: String, featureArea: String?) -> TriageOwnership {
        let normalizedCode = errorCode.uppercased()
        if normalizedCode.hasPrefix("AUTH_") {
            return .init(owningTeam: "identity", runbookOwner: "identity-oncall", runbookURL: "/runbooks/identity/auth-failures")
        }
        if normalizedCode.contains("MESSAGE") || normalizedCode.hasPrefix("MSG_") {
            return .init(owningTeam: "messaging", runbookOwner: "messaging-oncall", runbookURL: "/runbooks/messaging/retry-exhaustion")
        }
        if normalizedCode.contains("PAYMENT") || normalizedCode.hasPrefix("COMMERCE_") {
            return .init(owningTeam: "commerce", runbookOwner: "commerce-oncall", runbookURL: "/runbooks/commerce/payment-failures")
        }
        if featureArea == "recommendation_search_indexing" || normalizedCode.contains("SEARCH") {
            return .init(owningTeam: "search", runbookOwner: "search-oncall", runbookURL: "/runbooks/search/freshness-lag")
        }
        if runtime == "worker" {
            return .init(owningTeam: "platform", runbookOwner: "platform-oncall", runbookURL: "/runbooks/platform/worker-failures")
        }
        if runtime == "dependency" {
            return .init(owningTeam: "platform", runbookOwner: "platform-oncall", runbookURL: "/runbooks/platform/dependency-health")
        }
        if runtime == "ios" {
            return .init(owningTeam: "mobile", runbookOwner: "mobile-oncall", runbookURL: "/runbooks/mobile/release-health")
        }

        return .init(owningTeam: "platform", runbookOwner: "platform-oncall", runbookURL: "/runbooks/platform/api-errors")
    }

    static func normalizeMessage(_ message: String?) -> String? {
        guard let message else { return nil }
        let collapsed = message
            .replacingOccurrences(of: #"[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}"#, with: "<uuid>", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: #"\b\d+\b"#, with: "<n>", options: .regularExpression)
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        return collapsed.isEmpty ? nil : collapsed
    }

    private static func normalizeStackFrame(_ frame: String?) -> String? {
        guard let frame else { return nil }
        let sanitized = frame
            .components(separatedBy: CharacterSet(charactersIn: "+ "))
            .filter { $0.isEmpty == false }
            .prefix(3)
            .joined(separator: ".")
            .lowercased()
        return sanitized.isEmpty ? nil : sanitized
    }

    private static func fnv1a64Hex(_ value: String) -> String {
        // Fowler–Noll–Vo hash function
        let offset: UInt64 = 14_695_981_039_346_656_037
        let prime: UInt64 = 1_099_511_628_211
        var hash = offset
        for byte in value.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* prime
        }
        return String(format: "%016llx", hash)
    }
}
