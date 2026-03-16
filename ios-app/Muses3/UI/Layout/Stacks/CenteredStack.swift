import SwiftUI
import Combine

/// Centers content on screen while preserving predictable vertical rhythm.
struct CenteredStack<Content: View>: View {
    private let spacing: CGFloat
    private let content: Content

    init(
        spacing: CGFloat = 16,
        @ViewBuilder content: () -> Content
    ) {
        self.spacing = spacing
        self.content = content()
    }

    var body: some View {
        VStack(spacing: spacing) {
            Spacer(minLength: 0)
            VStack(spacing: spacing) {
                content
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
    }
}
