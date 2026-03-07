//
//  UserID.swift
//  Muses3
//
//  Created by Kojo on 3/1/26.
//

import Foundation

/// Domain identifier for a User.
/// Strongly-typed IDs prevent mixing different aggregate IDs by accident.
public struct UserID: Hashable, Codable, Sendable, Comparable, CustomStringConvertible {

    // MARK: - Internal Storage (kept private to avoid "primitive leaking")

    private let uuid: UUID

    // MARK: - Init

    /// Creates a brand-new UserID (for newly created users).
    public init() {
        self.uuid = UUID()
    }

    /// Reconstructs an existing UserID (e.g., from persistence).
    public init(_ uuid: UUID) {
        self.uuid = uuid
    }

    /// Attempts to parse a UUID from a canonical string representation.
    /// Returns nil if the string is not a valid UUID.
    public init?(_ string: String) {
        guard let parsed = UUID(uuidString: string) else { return nil }
        self.uuid = parsed
    }

    // MARK: - Public API

    /// Canonical string representation (useful for logs, URLs, and DTO mapping boundaries).
    public var stringValue: String {
        uuid.uuidString.lowercased()
    }

    public var description: String {
        "UserID(\(stringValue))"
    }
    
    public var rawUUID:UUID {
        uuid
    }

    // MARK: - Comparable

    /// Comparable is handy for deterministic ordering in tests and stable UI lists.
    public static func < (lhs: UserID, rhs: UserID) -> Bool {
        lhs.stringValue < rhs.stringValue
    }
}
