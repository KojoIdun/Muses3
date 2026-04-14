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
    @State private var isDisplayNameFocused = false

    private var uiTextColor: UIColor { UIColor(theme.colors.textPrimary) }

    var body: some View {
        ScreenContainer {
            CenteredStack(spacing: 24) {
                VerticalSection(alignment: .leading, spacing: 14) {
                    Text("Choose a display name")
                        .font(theme.typography.title)
                        .foregroundStyle(theme.colors.textPrimary)

                    Text("This is the name shown on your profile. It does not need to be unique.")
                        .font(theme.typography.micro)
                        .foregroundStyle(theme.colors.textSecondary)

                    GlassPanel {
                        BorderlessInputChrome(
                            placeholder: "Display name",
                            textIsEmpty: presenter.displayNameInput.isEmpty,
                            isFocused: isDisplayNameFocused
                        ) {
                            SignupDisplayNameInputField(
                                text: Binding(
                                    get: { presenter.displayNameInput },
                                    set: { presenter.updateDisplayNameInput($0) }
                                ),
                                placeholder: "",
                                textColor: uiTextColor,
                                maximumLength: SignupInputPolicy.maximumDisplayNameLength,
                                onFocusChanged: { isFocused in
                                    isDisplayNameFocused = isFocused
                                },
                                onLimitExceeded: {
                                    presenter.displayNameBoundaryMessage = "Display name is limited to \(SignupInputPolicy.maximumDisplayNameLength) characters."
                                }
                            )
                            .privacySensitive() // Avoid exposing profile-name entry in system snapshots where supported.
                        }
                    }

                    Text("\(presenter.displayNameInput.count)/\(SignupInputPolicy.maximumDisplayNameLength)")
                        .font(theme.typography.micro)
                        .foregroundStyle(theme.colors.textMuted)
                        .frame(maxWidth: .infinity, alignment: .trailing)

                    if let message = presenter.displayNameMessage {
                        Text(message)
                            .font(theme.typography.micro)
                            .foregroundStyle(theme.colors.destructive)
                    }

                    if let boundaryMessage = presenter.displayNameBoundaryMessage {
                        Text(boundaryMessage)
                            .font(theme.typography.micro)
                            .foregroundStyle(theme.colors.textSecondary)
                    }

                    if let errorMessage = presenter.errorMessage {
                        Text(errorMessage)
                            .font(theme.typography.micro)
                            .foregroundStyle(theme.colors.destructive)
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
    let textColor: UIColor
    let maximumLength: Int
    let onFocusChanged: ((Bool) -> Void)?
    let onLimitExceeded: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(
            text: $text,
            maximumLength: maximumLength,
            onFocusChanged: onFocusChanged,
            onLimitExceeded: onLimitExceeded
        )
    }

    func makeUIView(context: Context) -> UITextField {
        let textField = UITextField(frame: .zero)
        textField.delegate = context.coordinator
        textField.placeholder = placeholder
        textField.attributedPlaceholder = NSAttributedString(
            string: placeholder,
            attributes: [.foregroundColor: textColor.withAlphaComponent(0.4)]
        )
        textField.text = text
        textField.textColor = textColor
        textField.tintColor = textColor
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
        uiView.textColor = textColor
        uiView.tintColor = textColor
        uiView.attributedPlaceholder = NSAttributedString(
            string: placeholder,
            attributes: [.foregroundColor: textColor.withAlphaComponent(0.4)]
        )
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        @Binding private var text: String
        private let maximumLength: Int
        private let onFocusChanged: ((Bool) -> Void)?
        private let onLimitExceeded: () -> Void
        private var isProgrammaticSyncInFlight = false

        init(
            text: Binding<String>,
            maximumLength: Int,
            onFocusChanged: ((Bool) -> Void)?,
            onLimitExceeded: @escaping () -> Void
        ) {
            _text = text
            self.maximumLength = maximumLength
            self.onFocusChanged = onFocusChanged
            self.onLimitExceeded = onLimitExceeded
        }

        func beginProgrammaticSync() { isProgrammaticSyncInFlight = true }
        func endProgrammaticSync() { isProgrammaticSyncInFlight = false }

        func textFieldDidBeginEditing(_: UITextField) {
            onFocusChanged?(true)
        }

        func textFieldDidEndEditing(_: UITextField) {
            onFocusChanged?(false)
        }

        func textField(
            _ textField: UITextField,
            shouldChangeCharactersIn range: NSRange,
            replacementString string: String
        ) -> Bool {
            let currentText = textField.text ?? ""
            guard let swiftRange = Range(range, in: currentText) else { return false }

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
