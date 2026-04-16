//
//  LandingPresenter.swift
//  Muses3
//

import Foundation

protocol LandingPresenting: AnyObject {
    func onViewReady()
    func onTapGetStarted()
    func onTapSignIn()
}

@MainActor
final class LandingPresenter: BasePresenter, LandingPresenting {
    private let interactor: LandingInteracting
    private let router: any Routing

    init(interactor: LandingInteracting, router: any Routing) {
        self.interactor = interactor
        self.router = router
        super.init()
    }

    func onViewReady() {
        interactor.onViewReady()
    }

    func onTapGetStarted() {
        router.push(.signupBirthday)
    }

    func onTapSignIn() {
        router.push(.login)
    }
}
