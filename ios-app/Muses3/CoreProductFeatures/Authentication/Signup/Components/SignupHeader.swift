//
//  SignupHeader.swift
//  Muses3
//
//  Created by Kojo  on 3/9/26.
//

import SwiftUI

struct SignupHeader: View {

    @EnvironmentObject var flow: SignupFlowState

    var body: some View {

        HStack {

            Button {
                flow.back()
            } label: {
                Image(systemName: "chevron.left")
            }

            Spacer()

            Text("\(flow.stepIndex) / \(flow.totalSteps)")
                .font(.subheadline)

        }
        .padding()

    }

}
