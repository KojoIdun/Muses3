//
//  VerificationMethodSelectionView.swift
//  Muses3
//
//  Created by Kojo  on 3/7/26.
//

import SwiftUI

struct VerificationMethodSelectionView: View {

    let presenter: VerificationMethodSelectionPresenting

    @State private var errorMessage: String?

    var body: some View {

        VStack(spacing: 32) {

            Text("Verify Your Account")
                .font(.title)

            Text("Choose how you would like to receive your verification code.")

            Button("Verify with Email") {
                presenter.selectEmail()
            }

            Button("Verify with Phone") {
                presenter.selectPhone()
            }

            if let error = errorMessage {
                Text(error)
                    .foregroundColor(.red)
            }

        }
        .padding()

    }

}

extension VerificationMethodSelectionView: VerificationMethodSelectionViewInterface {

    func showError(_ message: String) {
        errorMessage = message
    }

}
