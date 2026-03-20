//
//  VerificationMethodSelectionView.swift
//  Muses3
//
//  Created by Kojo  on 3/7/26.
//

import SwiftUI

struct VerificationMethodSelectionView: View {

    @ObservedObject private var presenter: VerificationMethodSelectionPresenter

    init(presenter: VerificationMethodSelectionPresenter) {
        self.presenter = presenter
    }

    var body: some View {
        VStack(spacing: 32) {

            Text("Verify Your Account")
                .font(.title)

            Text("Choose how you would like to receive your verification code.")

            Button("Verify with Email") {
                presenter.selectEmail()
            }
            .disabled(presenter.isLoading)

            Button("Verify with Phone") {
                presenter.selectPhone()
            }
            .disabled(presenter.isLoading)

            if presenter.isLoading {
                ProgressView()
            }

            if let error = presenter.errorMessage {
                Text(error)
                    .foregroundColor(.red)
            }
        }
        .padding()
        .onAppear {
            presenter.onScreenEntered()
        }
    }
}
