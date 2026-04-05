import SwiftUI

struct GlassListContainer<Content: View>: View {

    let width: CGFloat?
    let showsIndicators: Bool
    let indicatorColorScheme: ColorScheme?
    let content: Content

    init(
        width: CGFloat? = nil,
        showsIndicators: Bool = true,
        indicatorColorScheme: ColorScheme? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.width = width
        self.showsIndicators = showsIndicators
        self.indicatorColorScheme = indicatorColorScheme
        self.content = content()
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: showsIndicators) {
            content
                .padding(.vertical, 20)
                .padding(.horizontal, 16)
        }
        .modifier(OptionalColorSchemeOverride(colorScheme: indicatorColorScheme))
        .frame(width: width)
        .modifier(GlassListContainerBackground())
    }
}

private struct OptionalColorSchemeOverride: ViewModifier {
    let colorScheme: ColorScheme?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let colorScheme {
            content.environment(\.colorScheme, colorScheme)
        } else {
            content
        }
    }
}

private struct GlassListContainerBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color.white.opacity(0.08))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(Color.white.opacity(0.18), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.35), radius: 18, y: 10)
    }
}
