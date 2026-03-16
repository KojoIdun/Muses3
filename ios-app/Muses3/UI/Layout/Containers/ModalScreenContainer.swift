import SwiftUI

/// Container for sheet and modal flows.
/// Uses slightly tighter spacing and padding than full-screen layouts.
struct ModalScreenContainer<Content: View>: View {
    private let horizontalPadding: CGFloat
    private let verticalPadding: CGFloat
    private let spacing: CGFloat
    private let content: Content

    init(
        horizontalPadding: CGFloat = 16,
        verticalPadding: CGFloat = 16,
        spacing: CGFloat = 12,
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
