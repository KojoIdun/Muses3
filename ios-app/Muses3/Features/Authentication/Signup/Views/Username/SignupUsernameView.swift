//
//  SignupUsernameView.swift
//  Muses3
//
//  Created by Kojo  on 3/9/26.
//

import SwiftUI

struct SignupUsernameView: View {

    @EnvironmentObject private var presenter: SignupPresenter
    @Environment(\.theme) private var theme
    @FocusState private var isUsernameFieldFocused: Bool

    var body: some View {
        ScreenContainer {
            CenteredStack(spacing: 24) {
                VerticalSection(alignment: .leading, spacing: 14) {
                    Text("Choose a username")
                        .font(theme.typography.title)
                        .foregroundStyle(theme.colors.textPrimary)

                    Text("This will be part of how people find you.")
                        .font(theme.typography.micro)
                        .foregroundStyle(theme.colors.textSecondary)

                    GlassPanel {
                        usernameField
                    }

                    if let usernameMessage = presenter.usernameMessage {
                        Text(usernameMessage)
                            .font(theme.typography.micro)
                            .foregroundStyle(messageColor)
                            .animation(.easeInOut(duration: 0.18), value: usernameStatusKey)
                    }
                }

                GlassButton(
                    title: "Continue",
                    role: .primary,
                    isLoading: presenter.isLoading,
                    isEnabled: presenter.canContinueFromUsername
                ) {
                    Task {
                        await presenter.submitUsername()
                    }
                }
            }
        }
        .onAppear {
            isUsernameFieldFocused = true
        }
    }

    private var usernameField: some View {
        HStack(spacing: 12) {
            TextField(
                "",
                text: usernameBinding,
                prompt: Text("Username").foregroundColor(.black)
            )
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
                .keyboardType(.asciiCapable)
                .submitLabel(.done)
                .foregroundColor(.black)
                .focused($isUsernameFieldFocused)
                .onSubmit {
                    Task {
                        await presenter.submitUsername()
                    }
                }

            trailingIndicatorView
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 14)
        .background(fieldBackground)
        .overlay(fieldBorder)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var usernameBinding: Binding<String> {
        Binding(
            get: { presenter.usernameInput },
            set: { presenter.updateUsernameInput($0) }
        )
    }

    private var trailingIndicatorView: some View {
        Group {
            switch presenter.usernameStatus {
            case .idle:
                Color.clear.frame(width: 20, height: 20)
            case .checking:
                ProgressView().controlSize(.small).frame(width: 20, height: 20)
            case .available:
                Circle().fill(theme.colors.success).frame(width: 12, height: 12).frame(width: 20, height: 20)
            case .invalid, .unavailable:
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(theme.colors.destructive)
                    .frame(width: 20, height: 20)
            }
        }
    }

    private var fieldBackground: some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .fill(theme.colors.inputFill)
    }

    private var fieldBorder: some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .stroke(borderColor, lineWidth: 1)
    }

    private var borderColor: Color {
        switch presenter.usernameStatus {
        case .idle, .checking: return theme.colors.dividerSubtle
        case .available: return theme.colors.success
        case .invalid, .unavailable: return theme.colors.destructive
        }
    }

    private var messageColor: Color {
        switch presenter.usernameStatus {
        case .invalid, .unavailable: return theme.colors.destructive
        case .idle, .checking, .available: return theme.colors.textSecondary
        }
    }

    private var usernameStatusKey: String {
        switch presenter.usernameStatus {
        case .idle: return "idle"
        case .checking: return "checking"
        case .available: return "available"
        case .invalid: return "invalid"
        case .unavailable: return "unavailable"
        }
    }
}
