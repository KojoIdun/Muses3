//
//  LoginBorderlessTextField.swift
//  Muses3
//
//  Created by Codex on 4/8/26.
//
//  Borderless text input used by LoginView.
//  Keeps the exact visual/focus behavior from the provided mockup
//  while remaining reusable and scoped to login components.
//

import SwiftUI

struct LoginBorderlessTextField: View {
    let placeholder: String
    @Binding var text: String
    var isSecure: Bool = false
    var isFocused: Bool = false
    var isDisabled: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .leading) {
                if text.isEmpty {
                    Text(placeholder)
                        .foregroundColor(isFocused ? Color(white: 0.6) : Color(white: 0.75))
                        .font(.system(size: isFocused ? 17 : 16))
                        .animation(.easeInOut(duration: 0.2), value: isFocused)
                }

                if isSecure {
                    SecureField("", text: $text)
                        .font(.system(size: isFocused ? 17 : 16))
                        .foregroundColor(.black)
                        .tint(.black)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                        .disabled(isDisabled)
                        .animation(.easeInOut(duration: 0.2), value: isFocused)
                } else {
                    TextField("", text: $text)
                        .font(.system(size: isFocused ? 17 : 16))
                        .foregroundColor(.black)
                        .tint(.black)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                        .keyboardType(.asciiCapable)
                        .disabled(isDisabled)
                        .animation(.easeInOut(duration: 0.2), value: isFocused)
                }
            }
            .padding(.bottom, 10)

            Rectangle()
                .fill(isFocused ? Color.black : Color(white: 0.82))
                .frame(height: isFocused ? 2 : 1)
                .animation(.easeInOut(duration: 0.25), value: isFocused)
        }
    }
}
