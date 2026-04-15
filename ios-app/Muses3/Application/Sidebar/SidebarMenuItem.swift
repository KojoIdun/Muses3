//
//  SidebarMenuItem.swift
//  Muses3
//

import Foundation

enum SidebarMenuItem: CaseIterable, Identifiable {
    case profile
    case bookmarks
    case globalShop
    case leaderboards
    case groups
    case nearYou
    case analytics
    case settings
    case accountCenter
    case helpAndLearn

    var id: Self { self }

    var title: String {
        switch self {
        case .profile:       return "Profile"
        case .bookmarks:     return "Bookmarks"
        case .globalShop:    return "Global Shop"
        case .leaderboards:  return "Leaderboards"
        case .groups:        return "Groups"
        case .nearYou:       return "Near You"
        case .analytics:     return "Analytics"
        case .settings:      return "Settings"
        case .accountCenter: return "Account Center"
        case .helpAndLearn:  return "Help and Learn"
        }
    }

    var trackingName: String {
        switch self {
        case .profile:       return "sidebar_profile"
        case .bookmarks:     return "sidebar_bookmarks"
        case .globalShop:    return "sidebar_global_shop"
        case .leaderboards:  return "sidebar_leaderboards"
        case .groups:        return "sidebar_groups"
        case .nearYou:       return "sidebar_near_you"
        case .analytics:     return "sidebar_analytics"
        case .settings:      return "sidebar_settings"
        case .accountCenter: return "sidebar_account_center"
        case .helpAndLearn:  return "sidebar_help_and_learn"
        }
    }
}
