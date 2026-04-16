//
//  FeedRouter.swift
//  Muses3
//
//  VIPER Router for the Feed feature.
//  Navigation is handled via the shared Routing protocol (AppRouter).
//

import Foundation

protocol FeedRouting: AnyObject {
    func navigateToPostDetail(postID: String)
    func navigateToProfile(userID: UserID)
    func navigateToComments(postID: String)
}

final class FeedRouter: FeedRouting {

    private let router: any Routing

    init(router: any Routing) {
        self.router = router
    }

    func navigateToPostDetail(postID: String) {
        // Route to post detail when added to AppRoute
    }

    func navigateToProfile(userID: UserID) {
        router.push(.profile(userID: userID))
    }

    func navigateToComments(postID: String) {
        // Route to comments when added to AppRoute
    }
}
