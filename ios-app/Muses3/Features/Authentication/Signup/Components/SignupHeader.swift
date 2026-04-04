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

        HStack(spacing: theme.spacing.md) {
            Button {
                Task {
                    await presenter.onTapSignupBack()
                }
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(theme.colors.textPrimary)
                    .frame(width: 40, height: 40)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .opacity(backStyle.opacity)

            BorderlessStepIndicator(current: flow.stepIndex, total: flow.totalSteps)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.horizontal)
        .padding(.top, theme.spacing.sm)
    }
}
