//
//  FeedEntity.swift
//  Muses3
//
//  VIPER Entity for the Feed feature.
//  Holds feed domain data and validation logic.
//

import Foundation

enum FeedEntity {

    struct FeedPost: Identifiable, Sendable {
        let id: String
        let authorID: UserID
        let authorUsername: String
        let authorDisplayName: String?
        let body: String
        let likeCount: Int
        let commentCount: Int
        let isLikedByCurrentUser: Bool
        let createdAt: Date
        let mediaURL: String?
    }

    struct FeedState: Sendable {
        let posts: [FeedPost]
        let isLoading: Bool
        let cursor: String?
        let hasMore: Bool

        static let empty = FeedState(posts: [], isLoading: false, cursor: nil, hasMore: false)
    }

    enum FeedError: Error, Sendable, Equatable {
        case loadFailed(String)
        case refreshFailed(String)
        case paginationFailed(String)
    }
}
