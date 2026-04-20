//
//  ProfileTab.swift
//  Muses3
//
//  Canonical ordered set of profile content tabs.
//  Order is fixed server-side via ProfileTabPreference; this enum
//  defines the seven tabs in their default display order.
//

import Foundation

/// The seven profile content tabs in canonical display order.
enum ProfileTab: String, CaseIterable, Identifiable, Hashable {
    case showcase    = "showcase"
    case collections = "collections"
    case creatorShop = "creator_shop"
    case moodboard   = "moodboard"
    case posts       = "posts"
    case reposts     = "reposts"
    case likes       = "likes"

    var id: String { rawValue }

    /// User-facing title for the tab bar label.
    var title: String {
        switch self {
        case .showcase:    return "Showcase"
        case .collections: return "Collections"
        case .creatorShop: return "Creator Shop"
        case .moodboard:   return "Moodboard"
        case .posts:       return "Posts"
        case .reposts:     return "Reposts"
        case .likes:       return "Likes"
        }
    }

    /// Tracking name emitted with tab-view telemetry events.
    var trackingName: String {
        "profile_tab_\(rawValue)"
    }

    /// Returns the ordered set of tabs to show for a given account type.
    /// Users without a role only see the four universal content tabs.
    static func tabs(for role: CreatorRole?) -> [ProfileTab] {
        guard role != nil else {
            return [.posts, .reposts, .moodboard, .likes]
        }
        return allCases
    }
}
