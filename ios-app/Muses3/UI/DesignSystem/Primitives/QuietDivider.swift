import SwiftUI

struct QuietDivider: View {
    var body: some View {
        Rectangle()
            .fill(ColorTokens.borderlessDividerSubtle)
            .frame(height: 0.5)
            .accessibilityHidden(true)
    }
}

#Preview {
    QuietDivider()
        .padding()
}
