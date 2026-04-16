//
//  ExploreRouter.swift
//  Muses3
//
//  VIPER Router for the Explore feature.
//

import Foundation

protocol ExploreRouting: AnyObject {
    func navigateToProfile(userID: UserID)
    func navigateToSearch(initialQuery: String?)
}

final class ExploreRouter: ExploreRouting {

    private let router: any Routing

    init(router: any Routing) {
        self.router = router
    }

    func navigateToProfile(userID: UserID) {
        router.push(.profile(userID: userID))
    }

    func navigateToSearch(initialQuery: String?) {
        // Route to dedicated search when added to AppRoute
    }
}
