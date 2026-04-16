//
//  User.swift
//  Muses3
//
//  Created by Kojo  on 3/1/26.
//

import Foundation

struct User: Identifiable, Hashable, Sendable, Codable {
    let id: UserID
    let username: String
    let displayName: String?
    let bio: String?
    let avatarURL: URL?
    let followerCount: Int
    let followingCount: Int
    let isVerified: Bool
    let isPrivate: Bool
    let createdAt: Date

    var displayHandle: String {
        displayName ?? username
    }
}
