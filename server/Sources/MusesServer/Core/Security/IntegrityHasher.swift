import Crypto
import Foundation

enum IntegrityHasher {
    static func sha256Hex(_ value: String) -> String {
        let digest = SHA256.hash(data: Data(value.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    static func incidentHash(
        title: String,
        severity: String,
        status: String,
        ownerUserID: UUID?,
        details: String?,
        acknowledgedAt: Date?,
        resolvedAt: Date?
    ) -> String {
        let canonical = [
            title.trimmingCharacters(in: .whitespacesAndNewlines),
            severity.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
            status.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
            ownerUserID?.uuidString ?? "",
            details?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "",
            acknowledgedAt.map(iso8601) ?? "",
            resolvedAt.map(iso8601) ?? ""
        ].joined(separator: "|")

        return sha256Hex(canonical)
    }

    static func deploymentHash(
        version: String,
        environment: String,
        actorUserID: UUID?,
        notes: String?,
        deployedAt: Date
    ) -> String {
        let canonical = [
            version.trimmingCharacters(in: .whitespacesAndNewlines),
            environment.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
            actorUserID?.uuidString ?? "",
            notes?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "",
            iso8601(deployedAt)
        ].joined(separator: "|")

        return sha256Hex(canonical)
    }

    private static func iso8601(_ date: Date) -> String {
        ISO8601DateFormatter().string(from: date)
    }
}
