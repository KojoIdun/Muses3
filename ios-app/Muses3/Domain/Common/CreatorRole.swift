//
//  CreatorRole.swift
//  Muses3
//
//  The six official creator account types on Muses.
//
//  NOTE: These are stored as "account_type" in the database — not "role" —
//  because "role" is reserved for the permissions/auth scope system.
//

import Foundation

/// The six official account types on Muses.
///
/// Displayed on profile headers as the user's identity category.
/// Stored in the database under `account_type` to keep the `role` column
/// available exclusively for the permissions system.
public enum CreatorRole: String, CaseIterable, Codable, Sendable {
    case creator      = "creator"
    case curator      = "curator"
    case collector    = "collector"
    case brand        = "brand"
    case photographer = "photographer"
    case stylist      = "stylist"

    /// Human-readable display string for profile headers and UI labels.
    public var displayName: String {
        switch self {
        case .creator:      return "Creator"
        case .curator:      return "Curator"
        case .collector:    return "Collector"
        case .brand:        return "Brand"
        case .photographer: return "Photographer"
        case .stylist:      return "Stylist"
        }
    }

    /// Parses a raw server string into a known role.
    /// Returns nil for unrecognized values rather than crashing.
    public static func from(rawAccountType: String) -> CreatorRole? {
        CreatorRole(rawValue: rawAccountType.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())
    }
}
