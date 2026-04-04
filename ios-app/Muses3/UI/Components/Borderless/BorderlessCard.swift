import SwiftUI

struct BorderlessCard<Content: View>: View {
    @Environment(\.theme) private var theme

    var useSurface: Bool = true
    private let content: Content

    init(useSurface: Bool = true, @ViewBuilder content: () -> Content) {
        self.useSurface = useSurface
        self.content = content()
    }

    var body: some View {
        content
            .padding(theme.spacing.inset)
            .background {
                if useSurface {
                    RoundedRectangle(cornerRadius: RadiiTokens.borderlessCard)
                        .fill(theme.colors.surface)
                }
            }
    }
}
