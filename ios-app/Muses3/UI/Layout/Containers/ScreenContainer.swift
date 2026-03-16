import SwiftUI

struct GlassBackground: View {

    var body: some View {
        LinearGradient(
            colors: [Color.black, Color(red: 0.08, green: 0.08, blue: 0.12), Color.black],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
    }
}

struct ScreenContainer<Content: View>: View {

    enum Theme {
        static let verticalStackSpacing: CGFloat = 22
        static let outerPadding: CGFloat = 24
    }

    private let spacing: CGFloat
    private let outerPadding: CGFloat
    private let content: Content

    init(
        spacing: CGFloat = Theme.verticalStackSpacing,
        outerPadding: CGFloat = Theme.outerPadding,
        @ViewBuilder content: () -> Content
    ) {
        self.spacing = spacing
        self.outerPadding = outerPadding
        self.content = content()
    }

    var body: some View {
        ZStack {
            GlassBackground()

            VStack(spacing: spacing) {
                content
            }
            .padding(outerPadding)
        }
    }
}
