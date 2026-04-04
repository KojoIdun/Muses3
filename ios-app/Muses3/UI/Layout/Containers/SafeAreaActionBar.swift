import SwiftUI

struct SafeAreaActionBar<Content: View>: View {
    @Environment(\.theme) private var theme

    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 0) {
            QuietDivider()
            content
                .contentRail()
                .padding(.vertical, theme.spacing.sm)
                .background(theme.colors.background)
        }
        .frame(maxWidth: .infinity)
        .background(theme.colors.background)
    }
}
