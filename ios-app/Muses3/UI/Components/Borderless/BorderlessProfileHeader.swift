import SwiftUI

struct BorderlessProfileHeader: View {
    let name: String
    let subtitle: String
    let metricValue: Int
    let metricProgress: Double

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text(name)
                    .font(TypographyTokens.display)
                    .foregroundStyle(ColorTokens.borderlessTextPrimary)

                Text(subtitle)
                    .font(TypographyTokens.subtitle)
                    .foregroundStyle(ColorTokens.borderlessTextSecondary)
            }

            Spacer(minLength: 12)

            MetricRing(progress: metricProgress, value: metricValue)
        }
    }
}
