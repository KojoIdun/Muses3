import SwiftUI

struct GlassInputField: View {

    enum InputKind {
        case plain
        case secure
    }

    let placeholder: String
    @Binding var text: String
    let kind: InputKind

    init(
        _ placeholder: String,
        text: Binding<String>,
        kind: InputKind = .plain
    ) {
        self.placeholder = placeholder
        self._text = text
        self.kind = kind
    }

    var body: some View {
        Group {
            switch kind {
            case .plain:
                TextField(placeholder, text: $text)
            case .secure:
                SecureField(placeholder, text: $text)
            }
        }
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .foregroundColor(.white)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.white.opacity(0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.white.opacity(0.2), lineWidth: 1)
        )
    }
}
