import SwiftUI

struct BorderlessStepIndicator: View {
    @Environment(\.theme) private var theme

    let current: Int
    let total: Int

    private var progress: Double {
        guard total > 0 else { return 0 }
        return Double(current) / Double(total)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: theme.spacing.sm) {
            Text("Step \(current) of \(total)")
                .font(theme.typography.micro)
                .foregroundStyle(theme.colors.textSecondary)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(theme.colors.track)
                        .frame(height: 2)

                    Capsule()
                        .fill(theme.colors.accent)
                        .frame(width: geo.size.width * progress, height: 2)
                }
            }
            .frame(height: 2)
        }
    }
}
