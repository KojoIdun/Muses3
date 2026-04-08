import SwiftUI

/// Shared borderless input chrome that mirrors the login field visual language.
struct BorderlessInputChrome<Content: View>: View {

    let placeholder: String
    let textIsEmpty: Bool
    let isFocused: Bool
    let activeUnderlineColor: Color
    let inactiveUnderlineColor: Color
    @ViewBuilder let content: () -> Content

    init(
        placeholder: String,
        textIsEmpty: Bool,
        isFocused: Bool,
        activeUnderlineColor: Color = .black,
        inactiveUnderlineColor: Color = Color(white: 0.82),
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.placeholder = placeholder
        self.textIsEmpty = textIsEmpty
        self.isFocused = isFocused
        self.activeUnderlineColor = activeUnderlineColor
        self.inactiveUnderlineColor = inactiveUnderlineColor
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .leading) {
                if textIsEmpty {
                    Text(placeholder)
                        .foregroundColor(isFocused ? Color(white: 0.6) : Color(white: 0.75))
                        .font(.system(size: isFocused ? 17 : 16))
                        .animation(.easeInOut(duration: 0.2), value: isFocused)
                }

                content()
                    .frame(height: 24)
                    .tint(.black)
            }
            .padding(.bottom, 10)

            Rectangle()
                .fill(isFocused ? activeUnderlineColor : inactiveUnderlineColor)
                .frame(height: isFocused ? 2 : 1)
                .animation(.easeInOut(duration: 0.25), value: isFocused)
        }
    }
}
