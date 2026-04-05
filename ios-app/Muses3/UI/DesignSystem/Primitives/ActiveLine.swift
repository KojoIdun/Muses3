import SwiftUI

struct ActiveLine: View {
    @Environment(\.theme) private var theme

    let isActive: Bool
    var color: Color? = nil

    var body: some View {
        Rectangle()
            .fill(isActive ? (color ?? theme.colors.activeLine) : .clear)
            .frame(height: 1)
            .accessibilityHidden(true)
    }
}

#Preview {
    VStack {
        ActiveLine(isActive: true)
        ActiveLine(isActive: false)
    }
    .padding()
}
