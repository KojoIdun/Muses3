//
//  RelationshipsTab.swift
//  Muses3
//
//  Tab selection for the UserRelationshipsView (followers / following / friends).
//

import Foundation

/// The three tabs inside the user relationships view.
enum RelationshipsTab: String, CaseIterable, Identifiable, Hashable {
    case followers  = "followers"
    case following  = "following"
    case friends    = "friends"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .followers: return "Followers"
        case .following: return "Following"
        case .friends:   return "Friends"
        }
    }
}
