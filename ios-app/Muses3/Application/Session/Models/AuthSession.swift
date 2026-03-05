//
//  AuthSession.swift
//  Muses3
//
//  Created by Kojo  on 3/1/26.
//
import Foundation
// import Muses3 // if using modules; otherwise remove

/// Represents an authenticated runtime session.
/// Lives in the Application layer.
public struct AuthSession: Sendable, Equatable {

    // MARK: - Properties
    
    public let sessionID: SessionID
    public let userID: UserID
    public let issuedAt: Date
    public let expiresAt: Date
    
    // MARK: - Computed
    
    /// Returns true if the session has expired.
    public var isExpired: Bool {
        Date() >= expiresAt
    }
}
