//
//  LandingRouter.swift
//  Muses3
//

import Foundation

protocol LandingRouting: AnyObject {
    func navigateToSignup()
    func navigateToLogin()
}

final class LandingRouter: LandingRouting {
    private let router: any Routing

    init(router: any Routing) {
        self.router = router
    }

    func navigateToSignup() {
        router.push(.signupBirthday)
    }

    func navigateToLogin() {
        router.push(.login)
    }
}
