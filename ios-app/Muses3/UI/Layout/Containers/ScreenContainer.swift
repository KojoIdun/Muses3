import SwiftUI
import Combine

struct ScreenContainer<Content: View>: View {

    @Environment(\.theme) private var theme

    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    private var isBorderlessTheme: Bool {
        theme.id.hasPrefix("borderless")
    }

    var body: some View {
        ZStack {
            if isBorderlessTheme {
                BorderlessCanvas {
                    EmptyView()
                }
            } else {
                GlassBackground()
            }

            VStack(spacing: theme.spacing.sectionSpacing) {
                content
            }
            .padding(theme.spacing.screenPadding)
        }
    }
}
