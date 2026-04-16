import Foundation
import Vapor

enum AppConfig {
    // Namespaces defined in extension files:
    // - AppConfig+Auth.swift
    // - AppConfig+RateLimit.swift
    // - AppConfig+Storage.swift
    // - AppConfig+System.swift
}

extension AppConfig {
    static func parseBool(_ raw: String?, defaultValue: Bool) -> Bool {
        guard let normalized = raw?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
            normalized.isEmpty == false
        else {
            return defaultValue
        }

        if ["1", "true", "yes", "on"].contains(normalized) {
            return true
        }
        if ["0", "false", "no", "off"].contains(normalized) {
            return false
        }

        return defaultValue
    }

    static func normalizedString(_ raw: String?) -> String? {
        guard let normalized = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
            normalized.isEmpty == false
        else {
            return nil
        }
        return normalized
    }

    /// Parses comma-separated `kid:secret` pairs.
    /// Invalid, blank, or duplicate-kid entries are ignored.
    static func parseKeySecretMap(_ raw: String?) -> [String: String] {
        guard let raw, raw.isEmpty == false else {
            return [:]
        }

        var parsed: [String: String] = [:]

        for entry in raw.split(separator: ",") {
            let parts = entry.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
            guard parts.count == 2 else { continue }

            let kid = String(parts[0]).trimmingCharacters(in: .whitespacesAndNewlines)
            let secret = String(parts[1]).trimmingCharacters(in: .whitespacesAndNewlines)
            guard kid.isEmpty == false, secret.isEmpty == false else { continue }
            guard parsed[kid] == nil else { continue }

            parsed[kid] = secret
        }

        return parsed
    }
}
