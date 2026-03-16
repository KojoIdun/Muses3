import SwiftUI

/// Standard root container used by most screens.
/// Applies a safe-area-aware frame and consistent outer padding.
struct ScreenContainer<Content: View>: View {
    private let horizontalPadding: CGFloat
    private let verticalPadding: CGFloat
    private let spacing: CGFloat
    private let content: Content

    init(
        horizontalPadding: CGFloat = 20,
        verticalPadding: CGFloat = 20,
        spacing: CGFloat = 16,
        @ViewBuilder content: () -> Content
    ) {
        self.horizontalPadding = horizontalPadding
        self.verticalPadding = verticalPadding
        self.spacing = spacing
        self.content = content()
    }

    var body: some View {
        VStack(spacing: spacing) {
            content
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.horizontal, horizontalPadding)
        .padding(.vertical, verticalPadding)
    }
}
