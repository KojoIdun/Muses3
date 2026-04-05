import SwiftUI

struct BorderlessCanvas<Content: View>: View {
    @Environment(\.theme) private var theme

    @ViewBuilder private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        theme.colors.background
            .ignoresSafeArea()
            .overlay {
                content
            }
    }
}

#Preview {
    BorderlessCanvas {
        Text("Borderless Canvas")
            .foregroundStyle(BorderlessLightTheme().colors.textPrimary)
    }
}
