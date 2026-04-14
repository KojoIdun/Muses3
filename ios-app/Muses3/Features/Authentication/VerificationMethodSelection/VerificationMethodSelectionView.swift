//
//  VerificationMethodSelectionView.swift
//  Muses3
//
//  Created by Kojo  on 3/7/26.
//

import SwiftUI

struct VerificationMethodSelectionView: View {

    @ObservedObject private var presenter: VerificationMethodSelectionPresenter
    @Environment(\.theme) private var theme

    init(presenter: VerificationMethodSelectionPresenter) {
        self.presenter = presenter
    }

    var body: some View {
        ScreenContainer {
        CenteredStack {
        VStack(spacing: 32) {

            Text("Verify Your Account")
                .font(theme.typography.title)
                .foregroundStyle(theme.colors.textPrimary)

            Text("Choose how you would like to receive your verification code.")
                .font(theme.typography.micro)
                .foregroundStyle(theme.colors.textSecondary)

            Button("Verify with Email") {
                presenter.selectEmail()
            }
            .foregroundStyle(theme.colors.textPrimary)
            .disabled(presenter.isLoading)

            Button("Verify with Phone") {
                presenter.selectPhone()
            }
            .foregroundStyle(theme.colors.textPrimary)
            .disabled(presenter.isLoading)

            if presenter.isLoading {
                ProgressView()
            }

            if let error = presenter.errorMessage {
                Text(error)
                    .font(theme.typography.micro)
                    .foregroundColor(theme.colors.destructive)
            }
        }
        .onAppear {
            presenter.onScreenEntered()
        }
        } // CenteredStack
        } // ScreenContainer
    }
}
