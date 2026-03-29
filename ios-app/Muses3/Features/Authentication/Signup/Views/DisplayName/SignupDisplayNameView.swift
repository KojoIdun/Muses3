//  SignupDisplayNameView.swift
//  Muses3
//
//  Created by Kojo on 3/10/26.
//
//  Display-name step for signup.
//

import SwiftUI
import UIKit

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
                        SignupDisplayNameInputField(
                            text: Binding(
                                get: { presenter.displayNameInput },
                                set: { presenter.updateDisplayNameInput($0) }
                            ),
                            placeholder: "Display name",
                            maximumLength: SignupInputPolicy.maximumDisplayNameLength,
                            onLimitExceeded: {
                                presenter.displayNameBoundaryMessage = "Display name is limited to \(SignupInputPolicy.maximumDisplayNameLength) characters."
                            },
                            onWhitespaceRejected: {
                                presenter.displayNameBoundaryMessage = "Display name cannot contain spaces."
                            }
                        )
                        .frame(height: 22) // Keep field height consistent with other signup text fields so this step does not visually stretch.
                        .padding(.horizontal, 14)
                        .padding(.vertical, 14)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Color(.secondarySystemBackground))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(Color(.separator), lineWidth: 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .privacySensitive() // Avoid exposing profile-name entry in system snapshots where supported.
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

private struct SignupDisplayNameInputField: UIViewRepresentable {
    @Binding var text: String
    let placeholder: String
    let maximumLength: Int
    let onLimitExceeded: () -> Void
    let onWhitespaceRejected: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(
            text: $text,
            maximumLength: maximumLength,
            onLimitExceeded: onLimitExceeded,
            onWhitespaceRejected: onWhitespaceRejected
        )
    }

    func makeUIView(context: Context) -> UITextField {
        let textField = UITextField(frame: .zero)
        textField.delegate = context.coordinator
        textField.placeholder = placeholder
        textField.text = text
        textField.autocorrectionType = .no
        textField.autocapitalizationType = .words
        textField.spellCheckingType = .no
        textField.clearButtonMode = .whileEditing
        textField.borderStyle = .none
        textField.addTarget(context.coordinator, action: #selector(Coordinator.editingChanged(_:)), for: .editingChanged)
        return textField
    }

    func updateUIView(_ uiView: UITextField, context: Context) {
        if uiView.text != text {
            context.coordinator.beginProgrammaticSync()
            uiView.text = text
            context.coordinator.endProgrammaticSync()
        }
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        @Binding private var text: String
        private let maximumLength: Int
        private let onLimitExceeded: () -> Void
        private let onWhitespaceRejected: () -> Void
        private var isProgrammaticSyncInFlight = false

        init(
            text: Binding<String>,
            maximumLength: Int,
            onLimitExceeded: @escaping () -> Void,
            onWhitespaceRejected: @escaping () -> Void
        ) {
            _text = text
            self.maximumLength = maximumLength
            self.onLimitExceeded = onLimitExceeded
            self.onWhitespaceRejected = onWhitespaceRejected
        }

        func beginProgrammaticSync() { isProgrammaticSyncInFlight = true }
        func endProgrammaticSync() { isProgrammaticSyncInFlight = false }

        func textField(
            _ textField: UITextField,
            shouldChangeCharactersIn range: NSRange,
            replacementString string: String
        ) -> Bool {
            let currentText = textField.text ?? ""
            guard let swiftRange = Range(range, in: currentText) else { return false }
            if string.unicodeScalars.contains(where: { CharacterSet.whitespacesAndNewlines.contains($0) }) {
                onWhitespaceRejected() // Reject whitespace at the UIKit boundary to prevent cursor jumps and keyboard flicker from reactive sanitization rewrites.
                return false
            }

            let proposed = currentText.replacingCharacters(in: swiftRange, with: string)
            guard proposed.count <= maximumLength else {
                onLimitExceeded()
                return false
            }
            return true
        }

        @objc
        func editingChanged(_ textField: UITextField) {
            guard isProgrammaticSyncInFlight == false else { return }
            let next = textField.text ?? ""
            if text != next {
                text = next
            }
        }
    }
}
