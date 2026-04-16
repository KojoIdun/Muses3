//
//  Post.swift
//  Muses3
//
//  Created by Kojo  on 3/1/26.
//

import Foundation

struct Post: Identifiable, Hashable, Sendable, Codable {
    let id: PostID
    let authorID: UserID
    let caption: String?
    let mediaItems: [PostMediaItem]
    let likeCount: Int
    let commentCount: Int
    let isLikedByCurrentUser: Bool
    let isBookmarked: Bool
    let createdAt: Date
    let updatedAt: Date?
}

struct PostMediaItem: Hashable, Sendable, Codable {
    let url: URL
    let kind: PostMediaKind
    let width: Int?
    let height: Int?
    let durationSeconds: Double?
}

enum PostMediaKind: String, Hashable, Sendable, Codable {
    case image, video, audio
}
