import SwiftUI

struct BorderlessMetric: View {
    @Environment(\.theme) private var theme

    let progress: Double
    let value: Int
    let label: String

    var body: some View {
        VStack(spacing: theme.spacing.sm) {
            MetricRing(progress: progress, value: value)
            Text(label)
                .font(theme.typography.micro)
                .foregroundStyle(theme.colors.textSecondary)
        }
    }
}
