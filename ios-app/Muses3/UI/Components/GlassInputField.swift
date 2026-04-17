import SwiftUI

struct GlassInputField: View {

    enum InputKind {
        case plain
        case secure
    }

    let placeholder: String
    @Binding var text: String
    let kind: InputKind
    @FocusState private var isFocused: Bool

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
        BorderlessInputChrome(
            placeholder: placeholder,
            textIsEmpty: text.isEmpty,
            isFocused: isFocused
        ) {
            SwiftUI.Group {
                switch kind {
                case .plain:
                    TextField("", text: $text)
                case .secure:
                    SecureField("", text: $text)
                }
            }
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .foregroundColor(.black)
            .focused($isFocused)
        }
    }
}
