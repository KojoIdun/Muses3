//
//  VerificationMethodSelectionPresenter.swift
//  Muses3
//
//  Created by Kojo  on 3/7/26.
//

import Foundation
import Combine

protocol VerificationMethodSelectionPresenting {
    func selectEmail()
    func selectPhone()
}

@MainActor
final class VerificationMethodSelectionPresenter: BasePresenter, VerificationMethodSelectionPresenting {

    @Published var errorMessage: String?

    private let interactor: VerificationMethodSelectionInteracting
    private let router: any Routing
    private let userID: UserID
    private let telemetry: AuthenticationFeatureTelemetry

    init(
        interactor: VerificationMethodSelectionInteracting,
        router: any Routing,
        userID: UserID,
        telemetry: AuthenticationFeatureTelemetry
    ) {
        self.interactor = interactor
        self.router = router
        self.userID = userID
        self.telemetry = telemetry
        self.errorMessage = nil
        super.init()
    }

    func onScreenEntered() {
        telemetry.presenterScreenEntered(flow: "verification_method_selection", screen: "verification_method_selection", metadata: ["user_id": userID.stringValue])
    }

    func selectEmail() {
        telemetry.presenterCTATapped(flow: "verification_method_selection", screen: "verification_method_selection", cta: "verify_with_email", metadata: ["user_id": userID.stringValue, "verification_type": "email"])
        errorMessage = nil
        setLoading(true)

        Task {
            await interactor.startVerification(method: "email")
        }
    }

    func selectPhone() {
        telemetry.presenterCTATapped(flow: "verification_method_selection", screen: "verification_method_selection", cta: "verify_with_phone", metadata: ["user_id": userID.stringValue, "verification_type": "phone"])
        errorMessage = nil
        setLoading(true)

        Task {
            await interactor.startVerification(method: "phone")
        }
    }
}

extension VerificationMethodSelectionPresenter: VerificationMethodSelectionInteractorOutput {

    func verificationStarted(method: String, challenge: VerificationChallengeState) async {
        await MainActor.run {
            setLoading(false)

            telemetry.presenterStateTransitionChanged(flow: "verification_method_selection", screen: "verification_method_selection", from: "selecting", to: method, metadata: ["user_id": userID.stringValue, "verification_type": method])

            if method == "phone" {
                router.push(.phoneVerification(userID: userID, challenge: challenge))
            } else {
                router.push(.emailVerification(userID: userID, challenge: challenge))
            }
        }
    }

    func verificationFailed(message: String) async {
        await MainActor.run {
            setLoading(false)
            errorMessage = message
            telemetry.presenterUserVisibleErrorShown(flow: "verification_method_selection", screen: "verification_method_selection", reason: "verification_start_failed", metadata: ["user_id": userID.stringValue])
        }
    }
}
