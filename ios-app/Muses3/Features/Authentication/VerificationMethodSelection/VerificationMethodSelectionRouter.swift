//
//  VerificationMethodSelectionRouter.swift
//  Muses3
//
//  VIPER Router for VerificationMethodSelection.
//  Navigation is handled via the shared Routing protocol (AppRouter).
//  This router is intentionally minimal — session and route changes
//  drive navigation through AppCoordinator.
//

import Foundation

protocol VerificationMethodSelectionRouting: AnyObject {
    func navigateToEmailVerification(userID: UserID, challenge: VerificationChallengeState?)
    func navigateToPhoneVerification(userID: UserID, challenge: VerificationChallengeState?)
    func navigateBack()
}

final class VerificationMethodSelectionRouter: VerificationMethodSelectionRouting {

    private let router: any Routing

    init(router: any Routing) {
        self.router = router
    }

    func navigateToEmailVerification(userID: UserID, challenge: VerificationChallengeState?) {
        router.push(.emailVerification(userID: userID, challenge: challenge))
    }

    func navigateToPhoneVerification(userID: UserID, challenge: VerificationChallengeState?) {
        router.push(.phoneVerification(userID: userID, challenge: challenge))
    }

    func navigateBack() {
        router.pop()
    }
}
