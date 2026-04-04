import SwiftUI

struct BorderlessCanvas<Content: View>: View {
    @Environment(\.theme) private var theme

    @ViewBuilder private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    private var backgroundColor: Color {
        theme.id.lowercased().contains("dark") ? Color.black : ColorTokens.borderlessBackground
    }

    var body: some View {
        backgroundColor
            .ignoresSafeArea()
            .overlay {
                content
            }
    }
}

#Preview {
    BorderlessCanvas {
        Text("Borderless Canvas")
            .foregroundStyle(ColorTokens.borderlessTextPrimary)
    }
}
