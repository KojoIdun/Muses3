import SwiftUI

struct QuietDivider: View {
    @Environment(\.theme) private var theme

    var body: some View {
        Rectangle()
            .fill(theme.colors.dividerSubtle)
            .frame(height: 0.5)
            .accessibilityHidden(true)
    }
}

#Preview {
    QuietDivider()
        .padding()
}
