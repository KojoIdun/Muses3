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

    var body: some View {

        HStack {

            Button {
                Task {
                    await presenter.onTapSignupBack()
                }
            } label: {
                Image(systemName: "chevron.left")
            }

            Spacer()

            Text("Step \(flow.stepIndex) / \(flow.totalSteps)")
                .font(.subheadline)

        }
        .padding()

    }

}
