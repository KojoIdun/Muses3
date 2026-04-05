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
                TextField(
                    "",
                    text: $text,
                    prompt: Text(placeholder).foregroundColor(.black)
                )
            case .secure:
                SecureField(
                    "",
                    text: $text,
                    prompt: Text(placeholder).foregroundColor(.black)
                )
            }
        }
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .foregroundColor(.black)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.black.opacity(0.08))
        )
    }
}
