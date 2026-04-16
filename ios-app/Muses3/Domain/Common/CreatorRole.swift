//
//  CreatorRole.swift
//  Muses3
//
//  The six official creator account types on Muses.
//
//  NOTE: These are stored as "account_type" in the database — not "role" —
//  because "role" is reserved for the permissions/auth scope system.
//
//  Raw values match SignupRoleOption.backendValue exactly so that the same
//  string the user picks during signup is the string stored and returned
//  by the server on profile fetch.
//

import Foundation

/// The six official account types on Muses.
///
/// Displayed on profile headers as the user's identity category.
/// Stored in the database under `account_type` — not `role` — to keep
/// the `role` column available exclusively for the permissions system.
///
/// Raw values match the backend's canonical strings and `SignupRoleOption.backendValue`.
public enum CreatorRole: String, CaseIterable, Codable, Sendable {
    case brand       = "brand"
    case designer    = "designer"
    case stylist     = "stylist"
    case model       = "model"
    case illustrator = "illustrator"
    case writer      = "writer"

    /// Human-readable display string for profile headers and UI labels.
    public var displayName: String {
        switch self {
        case .brand:       return "Brand"
        case .designer:    return "Designer"
        case .stylist:     return "Stylist"
        case .model:       return "Model"
        case .illustrator: return "Illustrator"
        case .writer:      return "Writer"
        }
    }

    /// Parses a raw server string into a known role.
    /// Returns nil for unrecognised values (e.g. "no_role") rather than crashing.
    public static func from(rawAccountType: String) -> CreatorRole? {
        CreatorRole(rawValue: rawAccountType.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())
    }
}
