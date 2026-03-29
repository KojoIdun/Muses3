//  SignupDisplayNameView.swift
//  Muses3
//
//  Created by Kojo on 3/10/26.
//
//  Display-name step for signup.
//

import SwiftUI

struct SignupDisplayNameView: View {

    @EnvironmentObject private var presenter: SignupPresenter
    @Environment(\.theme) private var theme

    var body: some View {
        ScreenContainer {
            CenteredStack(spacing: 24) {
                VerticalSection(alignment: .leading, spacing: 14) {
                    Text("Choose a display name")
                        .font(theme.typography.title)

                    Text("This is the name shown on your profile. It does not need to be unique.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    GlassPanel {
                        TextField("Display name", text: Binding(
                            get: { presenter.displayNameInput },
                            set: { presenter.updateDisplayNameInput($0) }
                        ))
                        .privacySensitive() // Avoid exposing profile-name entry in system snapshots where supported.
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled(true) // Keep typed value deterministic and reduce accidental unwanted substitutions.
                    }

                    Text("\(presenter.displayNameInput.count)/\(SignupInputPolicy.maximumDisplayNameLength)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .trailing)

                    if let message = presenter.displayNameMessage {
                        Text(message)
                            .font(.footnote)
                            .foregroundStyle(theme.colors.error)
                    }

                    if let boundaryMessage = presenter.displayNameBoundaryMessage {
                        Text(boundaryMessage)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }

                    if let errorMessage = presenter.errorMessage {
                        Text(errorMessage)
                            .font(.footnote)
                            .foregroundStyle(theme.colors.error)
                    }
                }

                GlassButton(
                    title: "Continue",
                    role: .primary,
                    isLoading: presenter.isLoading,
                    isEnabled: presenter.canContinueFromDisplayName
                ) {
                    Task {
                        await presenter.submitDisplayName()
                    }
                }
            }
        }
    }
}
