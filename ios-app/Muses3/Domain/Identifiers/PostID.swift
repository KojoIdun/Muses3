//
//  PostID.swift
//  Muses3
//
//  Created by Kojo  on 3/1/26.
//

import Foundation

/// Domain identifier for a Post.
/// Strongly-typed IDs prevent mixing different aggregate IDs by accident.
public struct PostID: Hashable, Codable, Sendable, Comparable, CustomStringConvertible {

    // MARK: - Internal Storage

    private let uuid: UUID

    // MARK: - Init

    public init() {
        self.uuid = UUID()
    }

    public init(_ uuid: UUID) {
        self.uuid = uuid
    }

    public init?(_ string: String) {
        guard let parsed = UUID(uuidString: string) else { return nil }
        self.uuid = parsed
    }

    // MARK: - Public API

    public var stringValue: String {
        uuid.uuidString.lowercased()
    }

    public var description: String {
        "PostID(\(stringValue))"
    }

    public var rawUUID: UUID {
        uuid
    }

    // MARK: - Comparable

    public static func < (lhs: PostID, rhs: PostID) -> Bool {
        lhs.stringValue < rhs.stringValue
    }
}
