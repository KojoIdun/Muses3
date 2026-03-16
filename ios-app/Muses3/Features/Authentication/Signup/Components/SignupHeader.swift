//
//  SignupHeader.swift
//  Muses3
//
//  Created by Kojo  on 3/9/26.
//

import SwiftUI

struct SignupHeader: View {

    @EnvironmentObject var flow: SignupFlowState
    @EnvironmentObject var presenter: SignupPresenter
    @Environment(\.theme) private var theme

    var body: some View {
        let backStyle = RoleStyleResolver.resolve(
            theme: theme,
            role: .navigation,
            state: RoleState()
        )

        HStack {
            Button {
                Task {
                    await presenter.onTapSignupBack()
                }
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(backStyle.foregroundColor)
                    .frame(width: 40, height: 40)
                    .background(
                        Circle().fill(backStyle.backgroundColor)
                    )
                    .overlay(
                        Circle().stroke(backStyle.borderColor, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)

            Spacer()

            GlassStepIndicator(currentStep: flow.stepIndex, totalSteps: flow.totalSteps)
        }
        .padding(.horizontal)
        .padding(.top, 8)
    }
}
