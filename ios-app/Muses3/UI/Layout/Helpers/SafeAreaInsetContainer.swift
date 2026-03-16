import SwiftUI
import Combine

/// Wraps content and applies a consistent safe-area inset payload.
struct SafeAreaInsetContainer<Content: View, Inset: View>: View {
    private let edge: VerticalEdge
    private let alignment: HorizontalAlignment
    private let spacing: CGFloat?
    private let content: Content
    private let inset: Inset

    init(
        edge: VerticalEdge = .bottom,
        alignment: HorizontalAlignment = .center,
        spacing: CGFloat? = nil,
        @ViewBuilder content: () -> Content,
        @ViewBuilder inset: () -> Inset
    ) {
        self.edge = edge
        self.alignment = alignment
        self.spacing = spacing
        self.content = content()
        self.inset = inset()
    }

    var body: some View {
        content
            .safeAreaInset(edge: edge, alignment: alignment, spacing: spacing) {
                inset
            }
    }
}
