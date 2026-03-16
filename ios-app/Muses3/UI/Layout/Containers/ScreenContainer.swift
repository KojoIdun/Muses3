import SwiftUI
import Combine

struct ScreenContainer<Content: View>: View {

    @Environment(\.theme) private var theme

    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        ZStack {
            GlassBackground()

            VStack(spacing: theme.spacing.sectionSpacing) {
                content
            }
            .padding(theme.spacing.screenPadding)
        }
    }
}
