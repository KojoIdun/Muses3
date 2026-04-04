import SwiftUI

struct ContentRail: ViewModifier {
    @Environment(\.theme) private var theme

    let maxWidth: CGFloat?

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, railPadding)
            .frame(maxWidth: maxWidth ?? .infinity, alignment: .leading)
    }

    private var railPadding: CGFloat {
        if theme.id.lowercased().contains("dark") {
            return max(theme.spacing.screenPadding, SpacingTokens.bRail)
        }

        return SpacingTokens.bRail
    }
}

extension View {
    func contentRail(maxWidth: CGFloat? = nil) -> some View {
        modifier(ContentRail(maxWidth: maxWidth))
    }
}

#Preview {
    VStack(alignment: .leading, spacing: 8) {
        Text("Title")
        Text("Body")
    }
    .contentRail()
}
