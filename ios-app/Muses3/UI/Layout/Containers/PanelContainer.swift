import SwiftUI
import Combine

/// Reusable panel wrapper for grouped content.
/// Provides panel background, border, and internal spacing defaults.
struct PanelContainer<Content: View>: View {
    private let spacing: CGFloat
    private let padding: CGFloat
    private let cornerRadius: CGFloat
    private let content: Content

    init(
        spacing: CGFloat = 12,
        padding: CGFloat = 16,
        cornerRadius: CGFloat = 16,
        @ViewBuilder content: () -> Content
    ) {
        self.spacing = spacing
        self.padding = padding
        self.cornerRadius = cornerRadius
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            content
        }
        .padding(padding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(Color(.secondarySystemBackground))
        )
    }
}
