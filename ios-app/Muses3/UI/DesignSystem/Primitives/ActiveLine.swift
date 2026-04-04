import SwiftUI

struct ActiveLine: View {
    let isActive: Bool
    var color: Color = ColorTokens.borderlessActiveLine

    var body: some View {
        Rectangle()
            .fill(isActive ? color : .clear)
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
