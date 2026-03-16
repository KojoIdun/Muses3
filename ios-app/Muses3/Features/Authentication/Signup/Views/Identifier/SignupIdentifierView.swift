//
//  SignupIdentifierView.swift
//  Muses3
//
//  Created by Kojo  on 3/9/26.
//

import SwiftUI

struct SignupIdentifierView: View {

    @EnvironmentObject private var flow: SignupFlowState
    @EnvironmentObject private var presenter: SignupPresenter

    var body: some View {
        ScreenContainer {
            CenteredStack(spacing: 24) {
                VerticalSection(alignment: .center, spacing: 18) {
                    Text(titleText)
                        .font(.title2)
                        .fontWeight(.semibold)
                        .multilineTextAlignment(.center)

                    GlassPanel {
                        identifierField
                    }

                    if let errorMessage = presenter.errorMessage {
                        Text(errorMessage)
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                    }
                }

                GlassButton(
                    title: presenter.isLoading ? "Continuing..." : "Continue",
                    role: .primary,
                    isLoading: presenter.isLoading,
                    isEnabled: presenter.canContinueFromIdentifier && !presenter.isLoading
                ) {
                    Task {
                        await presenter.submitIdentifier()
                    }
                }
            }
        }
        .onAppear {
            if flow.method == "email" {
                presenter.updateIdentifierInput(flow.email ?? "")
            } else if flow.method == "phone" {
                presenter.updateIdentifierInput(flow.phone ?? "")
            } else {
                presenter.updateIdentifierInput("")
            }
        }
    }

    @ViewBuilder
    private var identifierField: some View {
        if flow.method == "phone" {
            MaskedPhoneTextField(
                text: Binding(
                    get: { presenter.identifierInput },
                    set: { presenter.updateIdentifierInput($0) }
                ),
                placeholder: "123-456-7890",
                isEnabled: !presenter.isLoading
            )
            .frame(height: 22)
            .padding(12)
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(lineWidth: 1))
        } else {
            GlassInputField(
                "Email",
                text: Binding(
                    get: { presenter.identifierInput },
                    set: { presenter.updateIdentifierInput($0) }
                )
            )
            .keyboardType(.emailAddress)
            .disabled(presenter.isLoading)
        }
    }

    private var titleText: String {
        flow.method == "phone" ? "What’s your phone number?" : "What’s your email?"
    }
}
