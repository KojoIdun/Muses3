//
//  Group.swift
//  Muses3
//
//  Created by Kojo  on 3/8/26.
//

import Foundation

struct Group: Identifiable, Hashable, Sendable, Codable {
    let id: GroupID
    let name: String
    let description: String?
    let avatarURL: URL?
    let memberCount: Int
    let isPrivate: Bool
    let currentUserRole: GroupMemberRole?
    let createdAt: Date
}

enum GroupMemberRole: String, Hashable, Sendable, Codable {
    case owner, admin, moderator, member
}
