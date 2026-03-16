import SwiftUI
import Combine

/// Scroll wrapper tuned for forms where keyboard interaction is common.
struct KeyboardAwareScroll<Content: View>: View {
    private let showsIndicators: Bool
    private let spacing: CGFloat
    private let content: Content

    init(
        showsIndicators: Bool = false,
        spacing: CGFloat = 16,
        @ViewBuilder content: () -> Content
    ) {
        self.showsIndicators = showsIndicators
        self.spacing = spacing
        self.content = content()
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: showsIndicators) {
            LazyVStack(alignment: .leading, spacing: spacing) {
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, 12)
        }
        .scrollDismissesKeyboard(.interactively)
    }
}
