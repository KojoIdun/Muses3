import SwiftUI

struct BorderlessListRow<Content: View>: View {
    @Environment(\.theme) private var theme

    let showsDivider: Bool
    private let content: Content

    init(showsDivider: Bool = true, @ViewBuilder content: () -> Content) {
        self.showsDivider = showsDivider
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: theme.spacing.cluster) {
            content
            if showsDivider {
                QuietDivider()
            }
        }
        .padding(.vertical, theme.spacing.sm)
    }
}
