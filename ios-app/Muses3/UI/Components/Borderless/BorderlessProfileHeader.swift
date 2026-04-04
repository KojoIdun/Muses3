import SwiftUI

struct BorderlessProfileHeader: View {
    @Environment(\.theme) private var theme

    let name: String
    let subtitle: String
    let metricValue: Int
    let metricProgress: Double

    var body: some View {
        HStack(alignment: .top, spacing: theme.spacing.lg) {
            VStack(alignment: .leading, spacing: theme.spacing.xs) {
                Text(name)
                    .font(theme.typography.display)
                    .foregroundStyle(theme.colors.textPrimary)

                Text(subtitle)
                    .font(theme.typography.subtitle)
                    .foregroundStyle(theme.colors.textSecondary)
            }

            Spacer(minLength: theme.spacing.sm)

            MetricRing(progress: metricProgress, value: metricValue)
        }
    }
}
