//
//  SessonID.swift
//  Muses3
//
//  Created by Kojo  on 3/1/26.
//

import Foundation

/// Domain identifier representing a specific authenticated session.
/// A session is distinct from a user. A user may have multiple sessions.
public struct SessionID: Hashable, Codable, Sendable, Comparable, CustomStringConvertible {

    // MARK: - Internal Storage
    
    private let uuid: UUID
    
    // MARK: - Initializers
    
    /// Creates a new SessionID (used when a session is created locally).
    public init() {
        self.uuid = UUID()
    }
    
    /// Reconstructs an existing SessionID (used when restoring from persistence).
    public init(_ uuid: UUID) {
        self.uuid = uuid
    }
    
    /// Attempts to create a SessionID from a string.
    /// Returns nil if the string is not a valid UUID.
    public init?(_ string: String) {
        guard let parsed = UUID(uuidString: string) else { return nil }
        self.uuid = parsed
    }
    
    // MARK: - Public API
    
    /// Canonical lowercase string representation.
    public var stringValue: String {
        uuid.uuidString.lowercased()
    }
    
    public var description: String {
        "SessionID(\(stringValue))"
    }
    
    // MARK: - Comparable
    
    public static func < (lhs: SessionID, rhs: SessionID) -> Bool {
        lhs.stringValue < rhs.stringValue
    }
}
