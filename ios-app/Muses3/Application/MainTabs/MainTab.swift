//
//  MainTab.swift
//  Muses3
//

import Foundation

// MARK: - Tab bar destinations

enum TabRoute: Equatable {
    case homeFeed
    case explore
    case notifications
    case messages

    var trackingName: String {
        switch self {
        case .homeFeed:       return "tab_home_feed"
        case .explore:        return "tab_explore"
        case .notifications:  return "tab_notifications"
        case .messages:       return "tab_messages"
        }
    }
}

// MARK: - All destinations the shell can display

/// Covers both tab-bar destinations and sidebar menu destinations.
/// Kept separate from AppRoute deliberately — intra-shell navigation
/// keeps the nav bar and sidebar visible. AppRoute is for full-screen
/// routes that live outside the shell.
enum ShellContentRoute: Equatable {
    case tab(TabRoute)
    /// Own profile, always the authenticated user's ID.
    case profile(userID: UserID)
    case bookmarks
    case globalShop
    case leaderboards
    case groups
    case nearYou
    case analytics
    case settings
    case accountCenter
    case helpAndLearn
}
