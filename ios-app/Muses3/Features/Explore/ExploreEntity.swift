//
//  ExploreEntity.swift
//  Muses3
//
//  VIPER Entity for the Explore feature.
//

import Foundation

enum ExploreEntity {

    struct SearchQuery: Sendable {
        let text: String
        let isValid: Bool

        init(text: String) {
            self.text = text.trimmingCharacters(in: .whitespacesAndNewlines)
            self.isValid = self.text.count >= 2
        }
    }

    struct ExploreCreator: Identifiable, Sendable {
        let id: UserID
        let username: String
        let displayName: String?
        let followerCount: Int
        let isFollowing: Bool
        let avatarURL: String?
    }

    struct ExploreState: Sendable {
        let query: String
        let creators: [ExploreCreator]
        let isSearching: Bool
        let hasResults: Bool
        let errorMessage: String?

        static let empty = ExploreState(
            query: "",
            creators: [],
            isSearching: false,
            hasResults: false,
            errorMessage: nil
        )
    }

    enum ExploreError: Error, Sendable, Equatable {
        case searchFailed(String)
        case invalidQuery
    }
}
